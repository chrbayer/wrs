import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:turn_frame_server/turn_frame_server.dart';
import 'package:wrs_protocol/wrs_protocol.dart';
import 'package:shelf/shelf.dart' show Handler;
import 'package:shelf/shelf_io.dart' as shelf;
import 'package:shelf_static/shelf_static.dart';

import 'config.dart';
import 'legal.dart';
import 'room.dart';
import 'seat.dart';
import 'store.dart';

class _Refused implements Exception {
  const _Refused(this.error);
  final ServerError error;
}

class WrsServer {
  WrsServer._(this._config, this._http, this._store)
    : _web = _config.web == null
          ? null
          : createStaticHandler(_config.web!, defaultDocument: 'index.html');

  static Future<WrsServer> start(ServerConfig config) async {
    final HttpServer http;
    if (config.certificate == null) {
      http = await HttpServer.bind(InternetAddress.anyIPv4, config.port);
    } else {
      final context = SecurityContext()
        ..useCertificateChain(config.certificate!)
        ..usePrivateKey(config.key!);
      http = await HttpServer.bindSecure(
        InternetAddress.anyIPv4,
        config.port,
        context,
      );
    }
    final server = WrsServer._(config, http, Store(config.database));
    for (final id in [...server._store.waiting, ...server._store.running]) {
      try {
        await server._withRoom(id, (r) => r.resume(config.graceAfterStart));
      } on Object catch (e) {
        // One damaged game must not keep the others from going on.
        stderr.writeln('Game $id cannot be continued: $e');
      }
    }
    server._serve();
    return server;
  }

  static const _maxBody = 64 * 1024;

  final ServerConfig _config;
  final HttpServer _http;
  final Store _store;
  final Handler? _web;
  final Map<int, Room> _rooms = {};
  final Set<_Connection> _connections = {};
  final _failures = Limiter(10, const Duration(minutes: 10));
  final _created = Limiter(20, const Duration(hours: 1));

  /// Nobody shall be able to take all places on a server open to everyone.
  final _createdToday = Limiter(50, Limiter.longest);

  /// Nor take a seat in every game in the list.
  final _joinedOpen = Limiter(20, const Duration(hours: 1));

  /// Connections at the same time from one address, behind which there may be
  /// a whole household or school.
  static const _maxConnections = 100;
  final _random = Random.secure();
  late final _waker = Waker(
    _store,
    allowLocal: _config.localPush,
    onError: (e) => stderr.writeln('Push: $e'),
  );
  final List<Timer> _timers = [];

  int get port => _http.port;

  void _serve() {
    _http.listen((request) => unawaited(_handle(request)));
    _timers
      ..add(Timer.periodic(const Duration(seconds: 1), (_) => _checkTime()))
      ..add(Timer.periodic(const Duration(hours: 1), (_) => _cleanUp()));
    _waker.start();
    _cleanUp();
  }

  Future<void> stop() async {
    for (final t in _timers) {
      t.cancel();
    }
    await _http.close();
    await Future.wait([for (final c in _connections.toList()) c.close()]);
    // Lets running commands finish before the file is closed.
    final patience = Stopwatch()..start();
    while (_rooms.values.any((r) => !r.isIdle) &&
        patience.elapsed < const Duration(seconds: 5)) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    _waker.stop();
    _store.close();
  }

  // ------------------------------------------------------------------- Rooms

  /// Runs [action] with the game in memory; null if there is no such game.
  Future<T?> _withRoom<T>(
    int id,
    FutureOr<T> Function(Room room) action,
  ) async {
    var room = _rooms[id];
    if (room == null) {
      final game = _store.load(id);
      if (game == null) return null;
      room = _rooms[id] = Room(
        _store,
        game,
        onWake: (seat) => unawaited(_waker.wake(id, seat)),
      );
    }
    try {
      return await action(room);
    } finally {
      if (room.isIdle && _rooms[id] == room) _rooms.remove(id);
    }
  }

  void _checkTime() {
    for (final id in _store.overdue) {
      unawaited(
        _guard('Game $id', () => _withRoom(id, (r) => r.checkDeadline())),
      );
    }
  }

  void _cleanUp() {
    for (final limiter in [_failures, _created, _createdToday, _joinedOpen]) {
      limiter.tidy();
    }
    for (final id in _store.abandoned) {
      unawaited(
        _guard('Game $id', () async {
          try {
            await _withRoom(id, (r) => r.delete());
          } on Object {
            // Games of an older version cannot be read any more.
            _store.delete(id);
          }
        }),
      );
    }
  }

  Future<void> _guard(String what, Future<void> Function() action) async {
    try {
      await action();
    } on Object catch (e, stack) {
      stderr.writeln('$what: $e\n$stack');
    }
  }

  // ---------------------------------------------------------------- Requests

  String _clientOf(HttpRequest request) {
    if (_config.behindProxy) {
      // The last entry comes from our own proxy, the others can be made up.
      final forwarded = request.headers['x-forwarded-for']?.lastOrNull;
      if (forwarded != null) {
        return clientKey(forwarded.split(',').last.trim());
      }
    }
    return clientKey(request.connectionInfo?.remoteAddress.address ?? '');
  }

  Future<void> _handle(HttpRequest request) async {
    final path = request.uri.path;
    try {
      if (path == '/api/play') return await _play(request);
      if (path == '/api/health') return await _reply(request, {'ok': true});
      if (path.startsWith('/api/')) {
        // Tickets are never sent by the browser on its own, so other sites
        // gain nothing from this.
        request.response.headers
          ..set('access-control-allow-origin', '*')
          ..set('access-control-allow-headers', 'content-type');
        if (request.method == 'OPTIONS') {
          return await request.response.close();
        }
        return await _reply(request, await _api(request, path.substring(5)));
      }
      if (_legalPage(path) case final page?) {
        request.response.headers
          ..contentType = ContentType.html
          ..set(
            'content-security-policy',
            "default-src 'none'; style-src 'unsafe-inline'",
          );
        request.response.write(page);
        return await request.response.close();
      }
      final web = _web;
      if (web != null) {
        // Browsers keep the files, but ask each time whether they have
        // changed. Otherwise they would go on with an old version for hours.
        request.response.headers.set('cache-control', 'no-cache');
        return await shelf.handleRequest(request, web);
      }
      request.response.statusCode = HttpStatus.notFound;
      await request.response.close();
    } on Object catch (e, stack) {
      stderr.writeln('$path: $e\n$stack');
      try {
        await request.response.close();
      } on Object {
        // The client is gone already.
      }
    }
  }

  /// Null for all other paths, and if nobody is named as operator.
  String? _legalPage(String path) {
    final operator = _config.operator;
    if (operator == null) return null;
    final page = switch (path) {
      '/impressum' => imprint,
      '/datenschutz' => privacy,
      _ => null,
    };
    return page == null
        ? null
        : legalHtml(
            page(operator, german: true),
            page(operator, german: false),
          );
  }

  Map<String, dynamic> _legal(Map<String, dynamic> body) {
    final german = body['language'] == 'de';
    final operator = _config.operator;
    return {
      'pages': [
        if (operator != null)
          for (final page in [imprint, privacy])
            page(operator, german: german).toJson(),
      ],
    };
  }

  Future<void> _reply(HttpRequest request, Map<String, dynamic> body) async {
    request.response.headers
      ..contentType = ContentType.json
      ..set('cache-control', 'no-store');
    if (body.containsKey('error')) {
      request.response.statusCode = HttpStatus.badRequest;
    }
    request.response.write(jsonEncode(body));
    await request.response.close();
  }

  Future<Map<String, dynamic>> _api(HttpRequest request, String action) async {
    final client = _clientOf(request);
    try {
      if (request.method != 'POST') {
        throw const _Refused(ServerError.badRequest);
      }
      final body = await _body(request);
      if (body['version'] != protocolVersion) {
        throw const _Refused(ServerError.version);
      }
      return switch (action) {
        'info' => {'password': _config.password.isNotEmpty},
        'legal' => _legal(body),
        'create' => _create(client, body),
        'join' => await _join(client, body),
        'open' => {
          'games': [for (final g in _store.listed) g.toJson()],
        },
        'joinOpen' => await _joinOpen(client, body),
        'status' => await _status(body, (info) => info.toJson()),
        'news' => await _status(body, (info) => info.news.toJson()),
        'notify' => _notify(body),
        'start' => await _change(
          client,
          body,
          (room, seat) => room.start(seat),
        ),
        'leave' => await _change(
          client,
          body,
          (room, seat) => room.leave(seat),
        ),
        'replace' => await _replace(client, body),
        _ => throw const _Refused(ServerError.badRequest),
      };
    } on _Refused catch (e) {
      return {'error': e.error.name};
    } on FormatException {
      return {'error': ServerError.badRequest.name};
    } on TypeError {
      // A field is missing or has the wrong type.
      return {'error': ServerError.badRequest.name};
    } on ArgumentError {
      return {'error': ServerError.badRequest.name};
    } on Object catch (e, stack) {
      stderr.writeln('$action: $e\n$stack');
      return {'error': ServerError.internal.name};
    }
  }

  Future<Map<String, dynamic>> _body(HttpRequest request) async {
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in request.timeout(const Duration(seconds: 15))) {
      bytes.add(chunk);
      if (bytes.length > _maxBody) {
        throw const _Refused(ServerError.badRequest);
      }
    }
    return jsonDecode(utf8.decode(bytes.takeBytes())) as Map<String, dynamic>;
  }

  void _checkAttempts(String client) {
    if (_failures.isBlocked(client)) {
      throw const _Refused(ServerError.tooManyAttempts);
    }
  }

  Never _failed(String client, ServerError error) {
    _failures.add(client);
    throw _Refused(error);
  }

  /// The ticket the app has made up, which is long and random like all of
  /// them. Whoever sends one that is taken already just asks once more.
  ({String ticket, bool known}) _ticketFrom(Map<String, dynamic> body) {
    final ticket = body['ticket'] as String;
    if (!RegExp(r'^[\w-]{32,100}$').hasMatch(ticket)) {
      throw const _Refused(ServerError.badRequest);
    }
    return (ticket: ticket, known: _store.findTicket(ticket) != null);
  }

  Map<String, dynamic> _create(String client, Map<String, dynamic> body) {
    _checkAttempts(client);
    final (:ticket, :known) = _ticketFrom(body);
    if (known) return {'ticket': ticket};
    final request = GameRequest.fromJson(body);
    if (_config.password.isNotEmpty && request.password != _config.password) {
      _failed(client, ServerError.wrongPassword);
    }
    if (_created.isBlocked(client) || _createdToday.isBlocked(client)) {
      throw const _Refused(ServerError.tooManyAttempts);
    }
    if (_store.openGames >= _config.maxGames) {
      throw const _Refused(ServerError.serverFull);
    }
    _created.add(client);
    _createdToday.add(client);
    final seats = [
      Seat(request.name, SeatKind.human),
      for (final kind in request.others) Seat('', kind),
    ];
    _store.create(
      request,
      _newCode(),
      request.others.contains(SeatKind.forAll) ? _newTicket() : null,
      seats,
      ticket,
    );
    return {'ticket': ticket};
  }

  Future<Map<String, dynamic>> _join(
    String client,
    Map<String, dynamic> body,
  ) async {
    _checkAttempts(client);
    final name = cleanName(body['name']);
    final (:ticket, :known) = _ticketFrom(body);
    if (known) return {'ticket': ticket};
    final id = _store.gameByCode((body['code'] as String).toUpperCase());
    if (id == null) _failed(client, ServerError.unknownCode);
    _check(await _withRoom<ServerError?>(id, (r) => r.join(name, ticket)));
    return {'ticket': ticket};
  }

  Future<Map<String, dynamic>> _joinOpen(
    String client,
    Map<String, dynamic> body,
  ) async {
    _checkAttempts(client);
    final name = cleanName(body['name']);
    final (:ticket, :known) = _ticketFrom(body);
    if (known) return {'ticket': ticket};
    if (_joinedOpen.isBlocked(client)) {
      throw const _Refused(ServerError.tooManyAttempts);
    }
    // Others may have been faster, which is no reason to be suspicious.
    final id = _store.gameByListing(body['id'] as String);
    if (id == null) throw const _Refused(ServerError.tooLate);
    _check(
      await _withRoom<ServerError?>(
        id,
        (r) => r.join(name, ticket, fromList: true),
      ),
    );
    _joinedOpen.add(client);
    return {'ticket': ticket};
  }

  Future<Map<String, dynamic>> _status(
    Map<String, dynamic> body,
    Map<String, dynamic> Function(GameInfo info) tell,
  ) async {
    final tickets = (body['tickets'] as List).cast<String>();
    if (tickets.length > 100) throw const _Refused(ServerError.badRequest);
    return {
      'games': [
        for (final ticket in tickets)
          switch (await _infoFor(ticket)) {
            null => null,
            final info => tell(info),
          },
      ],
    };
  }

  /// Where to wake the app when there is news; null to stop that.
  Map<String, dynamic> _notify(Map<String, dynamic> body) {
    final tickets = (body['tickets'] as List).cast<String>();
    final address = body['address'] as String?;
    if (tickets.length > 100 || address != null && !_waker.accepts(address)) {
      throw const _Refused(ServerError.badRequest);
    }
    for (final ticket in tickets) {
      _store.setPush(ticket, address);
    }
    return {'ok': true};
  }

  Future<GameInfo?> _infoFor(String ticket) async {
    final found = _store.findTicket(ticket);
    if (found == null) return null;
    try {
      return await _withRoom(found.game, (r) => r.infoFor(found.seat));
    } on Object catch (e) {
      // The other games of the player are fine.
      stderr.writeln('Game ${found.game} cannot be read: $e');
      return null;
    }
  }

  Future<Map<String, dynamic>> _change(
    String client,
    Map<String, dynamic> body,
    Future<ServerError?> Function(Room room, int seat) action,
  ) async {
    _checkAttempts(client);
    final found = _store.findTicket(body['ticket'] as String);
    if (found == null) _failed(client, ServerError.unknownTicket);
    _check(
      await _withRoom<ServerError?>(found.game, (r) => action(r, found.seat)),
    );
    return {'ok': true};
  }

  Future<Map<String, dynamic>> _replace(
    String client,
    Map<String, dynamic> body,
  ) async {
    final seat = body['seat'] as int;
    final ticket = _newTicket();
    await _change(client, body, (r, by) => r.replaceTicket(by, seat, ticket));
    return {'ticket': ticket};
  }

  void _check(ServerError? error) {
    if (error != null) throw _Refused(error);
  }

  String _newCode() {
    while (true) {
      final code = [
        for (var i = 0; i < codeLength; i++)
          codeAlphabet[_random.nextInt(codeAlphabet.length)],
      ].join();
      if (_store.gameByCode(code) == null) return code;
    }
  }

  String _newTicket() =>
      base64Url.encode([for (var i = 0; i < 24; i++) _random.nextInt(256)]);

  // ------------------------------------------------------------- Connections

  Future<void> _play(HttpRequest request) async {
    if (!WebSocketTransformer.isUpgradeRequest(request)) {
      request.response.statusCode = HttpStatus.badRequest;
      return request.response.close();
    }
    final client = _clientOf(request);
    if (_connections.where((c) => c._address == client).length >=
        _maxConnections) {
      request.response.statusCode = HttpStatus.tooManyRequests;
      return request.response.close();
    }
    final socket = await WebSocketTransformer.upgrade(request);
    socket.pingInterval = const Duration(seconds: 30);
    final connection = _Connection(this, socket, client);
    _connections.add(connection);
    await connection.run();
    _connections.remove(connection);
  }
}

class _Connection implements Client {
  _Connection(this._server, this._socket, this._address);

  final WrsServer _server;
  final WebSocket _socket;
  final String _address;
  ({int game, int seat})? _place;
  bool _closed = false;

  Future<void> run() async {
    // Whoever connects has to say at once what they want.
    final silence = Timer(const Duration(seconds: 15), () {
      if (_place == null) {
        refuse(ServerError.badRequest);
      }
    });
    try {
      await for (final data in _socket) {
        if (data is! String || data.length > WrsServer._maxBody) {
          refuse(ServerError.badRequest);
          break;
        }
        final ClientMessage message;
        try {
          message = ClientMessage.fromJson(
            jsonDecode(data) as Map<String, dynamic>,
          );
        } on Object {
          refuse(ServerError.badRequest);
          break;
        }
        await _receive(message);
      }
    } on Object catch (e, stack) {
      stderr.writeln('Connection: $e\n$stack');
      refuse(ServerError.internal);
    } finally {
      silence.cancel();
      if (_place case (:final game, :final seat)) {
        await _server._guard(
          'Game $game',
          () => _server._withRoom(game, (r) => r.exit(seat, this)),
        );
      }
    }
  }

  Future<void> _receive(ClientMessage message) async {
    if (message is PingMessage) return send(const PongMessage());
    final place = _place;
    if (message case Hello(:final ticket, :final version)) {
      if (place != null) return refuse(ServerError.badRequest);
      if (version != protocolVersion) return refuse(ServerError.version);
      if (_server._failures.isBlocked(_address)) {
        return refuse(ServerError.tooManyAttempts);
      }
      final found = _server._store.findTicket(ticket);
      if (found == null) {
        _server._failures.add(_address);
        return refuse(ServerError.unknownTicket);
      }
      _place = found;
      await _server._withRoom(found.game, (r) => r.enter(found.seat, this));
      return;
    }
    if (place == null) return refuse(ServerError.badRequest);
    await _server._withRoom(
      place.game,
      (r) => switch (message) {
        OrdersMessage() => r.orders(place.seat, this, message),
        LeaveMessage() => r.away(place.seat, this),
        BackMessage() => r.back(place.seat, this),
        Hello() || PingMessage() => Future<void>.value(),
      },
    );
  }

  @override
  void send(ServerMessage message) {
    if (_closed || _socket.readyState != WebSocket.open) return;
    try {
      _socket.add(jsonEncode(message.toJson()));
    } on StateError {
      // The network was faster: the connection has just ended.
      _closed = true;
    }
  }

  @override
  void refuse(ServerError error) {
    send(ErrorMessage(error));
    unawaited(close());
  }

  Future<void> close() async {
    _closed = true;
    try {
      await _socket
          .close(WebSocketStatus.goingAway)
          .timeout(const Duration(seconds: 2));
    } on Object {
      // Gone already, or no answer from the other side.
    }
  }
}
