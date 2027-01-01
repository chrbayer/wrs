import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:wrs_core/wrs_core.dart';
import 'package:wrs_protocol/wrs_protocol.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:turn_frame_server/turn_frame_server.dart';

import 'seat.dart';

/// One game as it is stored.
class GameRecord {
  GameRecord({
    required this.id,
    required this.status,
    required this.code,
    required this.listing,
    required this.request,
    required this.seats,
    this.state,
    this.deadline,
  });

  final int id;
  GameStatus status;

  /// Null once nobody can join any more.
  String? code;

  /// For joining from the list of open games. Says nothing about [code]. Null
  /// if the game was never meant for everybody, or has started.
  String? listing;

  /// Without the password.
  final GameRequest request;
  final List<Seat> seats;
  GameState? state;
  DateTime? deadline;
}

/// All games in one SQLite file.
class Store implements WakeStore {
  Store(String path) : _db = sqlite3.open(path) {
    _db.execute('PRAGMA journal_mode = WAL');
    _db.execute('PRAGMA foreign_keys = ON');
    final version = _db.userVersion;
    if (version > 2) {
      throw StateError('$path was written by a newer version of the server');
    }
    if (version == 0) {
      _db.execute('''
        CREATE TABLE games (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          status TEXT NOT NULL,
          code TEXT UNIQUE,
          listing TEXT UNIQUE,
          request TEXT NOT NULL,
          seats TEXT NOT NULL,
          state TEXT,
          deadline INTEGER,
          updated INTEGER NOT NULL
        );
        CREATE INDEX games_deadline ON games (deadline);
        CREATE TABLE tickets (
          hash TEXT PRIMARY KEY,
          game INTEGER NOT NULL REFERENCES games (id) ON DELETE CASCADE,
          seat INTEGER NOT NULL,
          UNIQUE (game, seat)
        ) WITHOUT ROWID;
      ''');
    }
    if (version < 2) {
      // Where to wake the app, and how often that was tried for the last news.
      _db.execute('''
        BEGIN;
        ALTER TABLE tickets ADD COLUMN push TEXT;
        ALTER TABLE tickets ADD COLUMN wake INTEGER NOT NULL DEFAULT 0;
        PRAGMA user_version = 2;
        COMMIT;
      ''');
    }
  }

  final Database _db;

  void close() => _db.close();

  /// Stores a new game together with the [ticket] of its creator.
  void create(
    GameRequest request,
    String code,
    String? listing,
    List<Seat> seats,
    String ticket,
  ) => _atOnce(() {
    _db.execute(
      'INSERT INTO games (status, code, listing, request, seats, updated) '
      'VALUES (?, ?, ?, ?, ?, ?)',
      [
        GameStatus.lobby.name,
        code,
        listing,
        jsonEncode({...request.toJson(), 'password': ''}),
        _seats(seats),
        _now,
      ],
    );
    setTicket(_db.lastInsertRowId, 0, ticket);
  });

  /// Whatever happens to the server, either all of [action] is stored or
  /// nothing.
  void _atOnce(void Function() action) {
    _db.execute('BEGIN');
    try {
      action();
      _db.execute('COMMIT');
    } on Object {
      _db.execute('ROLLBACK');
      rethrow;
    }
  }

  GameRecord? load(int id) {
    final rows = _db.select('SELECT * FROM games WHERE id = ?', [id]);
    if (rows.isEmpty) return null;
    final row = rows.first;
    Map<String, dynamic> map(Object? text) =>
        jsonDecode(text as String) as Map<String, dynamic>;
    return GameRecord(
      id: id,
      status: GameStatus.values.byName(row['status'] as String),
      code: row['code'] as String?,
      listing: row['listing'] as String?,
      request: GameRequest.fromJson(map(row['request'])),
      seats: [
        for (final s in jsonDecode(row['seats'] as String) as List)
          Seat.fromJson(s as Map<String, dynamic>),
      ],
      state: row['state'] == null
          ? null
          : GameState.fromJson(map(row['state'])),
      deadline: switch (row['deadline']) {
        null => null,
        final ms => DateTime.fromMillisecondsSinceEpoch(ms as int),
      },
    );
  }

  /// Stores the game, together with [tickets] that were given out and the
  /// seats in [wake] whose players have to be told.
  void save(
    GameRecord game, {
    Map<int, String> tickets = const {},
    Set<int> wake = const {},
  }) => _atOnce(() {
    _db.execute(
      'UPDATE games SET status = ?, code = ?, listing = ?, seats = ?, '
      'state = ?, deadline = ?, updated = ? WHERE id = ?',
      [
        game.status.name,
        game.code,
        game.listing,
        _seats(game.seats),
        switch (game.state) {
          null => null,
          final state => jsonEncode(state.toJson()),
        },
        game.deadline?.millisecondsSinceEpoch,
        _now,
        game.id,
      ],
    );
    tickets.forEach((seat, ticket) => setTicket(game.id, seat, ticket));
    for (final seat in wake) {
      _db.execute(
        'UPDATE tickets SET wake = 1 '
        'WHERE game = ? AND seat = ? AND push IS NOT NULL',
        [game.id, seat],
      );
    }
  });

  void delete(int id) => _db.execute('DELETE FROM games WHERE id = ?', [id]);

  int? gameByCode(String code) =>
      _firstInt('SELECT id FROM games WHERE code = ?', [code]);

  int? gameByListing(String listing) =>
      _firstInt('SELECT id FROM games WHERE listing = ?', [listing]);

  /// Waiting games with a seat for everybody, the newest first.
  List<OpenGame> get listed {
    final games = <OpenGame>[];
    for (final row in _db.select(
      "SELECT listing, request, seats FROM games WHERE status = 'lobby' "
      'AND listing IS NOT NULL ORDER BY id DESC',
    )) {
      final request = GameRequest.fromJson(
        jsonDecode(row['request'] as String) as Map<String, dynamic>,
      );
      final game = OpenGame(
        id: row['listing'] as String,
        seats: [
          for (final s in jsonDecode(row['seats'] as String) as List)
            SeatKind.values.byName((s as Map)['kind'] as String).shown,
        ],
        config: request.config,
        limitSeconds: request.limitSeconds,
      );
      if (game.freeSeats > 0) games.add(game);
      if (games.length == maxListed) break;
    }
    return games;
  }

  /// Nobody reads more than this.
  static const maxListed = 100;

  /// Waiting and running games.
  int get openGames =>
      _firstInt("SELECT count(*) FROM games WHERE status != 'finished'")!;

  List<int> get running =>
      _ints("SELECT id FROM games WHERE status = 'running'");

  List<int> get waiting => _ints("SELECT id FROM games WHERE status = 'lobby'");

  List<int> get overdue =>
      _ints('SELECT id FROM games WHERE deadline <= ?', [_now]);

  /// Days after which games nobody touches are deleted, by their status. The
  /// privacy policy names them.
  static const keepLobby = 7, keepFinished = 30, keepRunning = 90;

  /// Games nobody has touched for a long time.
  List<int> get abandoned {
    int before(int days) => _now - Duration(days: days).inMilliseconds;
    return _ints(
      "SELECT id FROM games WHERE status = 'lobby' AND updated < ? "
      "OR status = 'finished' AND updated < ? "
      "OR status = 'running' AND updated < ?",
      [before(keepLobby), before(keepFinished), before(keepRunning)],
    );
  }

  // Only hashes are stored: whoever reads the file cannot play for others.
  // Tickets are long random texts, so a fast hash is enough.
  static String _hash(String ticket) =>
      sha256.convert(utf8.encode(ticket)).toString();

  /// Replaces the ticket the seat had before.
  void setTicket(int game, int seat, String ticket) => _db.execute(
    'INSERT OR REPLACE INTO tickets (hash, game, seat) VALUES (?, ?, ?)',
    [_hash(ticket), game, seat],
  );

  void removeTicket(int game, int seat) => _db.execute(
    'DELETE FROM tickets WHERE game = ? AND seat = ?',
    [game, seat],
  );

  ({int game, int seat})? findTicket(String ticket) {
    final rows = _db.select('SELECT game, seat FROM tickets WHERE hash = ?', [
      _hash(ticket),
    ]);
    return rows.isEmpty
        ? null
        : (game: rows.first['game'] as int, seat: rows.first['seat'] as int);
  }

  /// Where to wake the app that has [ticket], or null for nowhere.
  void setPush(String ticket, String? address) => _db.execute(
    'UPDATE tickets SET push = ?, wake = 0 WHERE hash = ?',
    [address, _hash(ticket)],
  );

  @override
  String? pushAddress(int game, int seat) =>
      _db.select('SELECT push FROM tickets WHERE game = ? AND seat = ?', [
            game,
            seat,
          ]).firstOrNull?['push']
          as String?;

  @override
  List<({int game, int seat})> get toWake => [
    for (final row in _db.select(
      'SELECT game, seat FROM tickets WHERE wake > 0',
    ))
      (game: row['game'] as int, seat: row['seat'] as int),
  ];

  @override
  void woken(int game, int seat) => _db.execute(
    'UPDATE tickets SET wake = 0 WHERE game = ? AND seat = ?',
    [game, seat],
  );

  @override
  void notWoken(int game, int seat) => _db.execute(
    'UPDATE tickets SET wake = CASE WHEN wake < ${WakeStore.maxTries} '
    'THEN wake + 1 ELSE 0 END WHERE game = ? AND seat = ? AND wake > 0',
    [game, seat],
  );

  @override
  void removePush(String address) => _db.execute(
    'UPDATE tickets SET push = NULL, wake = 0 WHERE push = ?',
    [address],
  );

  static String _seats(List<Seat> seats) =>
      jsonEncode([for (final s in seats) s.toJson()]);

  static int get _now => DateTime.now().millisecondsSinceEpoch;

  int? _firstInt(String sql, [List<Object?> args = const []]) =>
      _ints(sql, args).firstOrNull;

  List<int> _ints(String sql, [List<Object?> args = const []]) => [
    for (final row in _db.select(sql, args)) row.values.first as int,
  ];
}
