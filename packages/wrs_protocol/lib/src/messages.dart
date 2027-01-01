import 'package:turn_frame/turn_frame.dart';
import 'package:wrs_core/wrs_core.dart';

/// Increased whenever app and server of different versions would no longer
/// understand each other. This includes changes to the rules.
const protocolVersion = 3;

/// Missed rounds in a row after which the computer takes over.
const maxMissed = 3;

/// Reasons a server gives for refusing something.
enum ServerError {
  badRequest,

  /// App and server do not speak the same version.
  version,
  wrongPassword,

  /// No waiting game has this code.
  unknownCode,

  /// The ticket is not valid, or the game has been deleted.
  unknownTicket,

  /// The game no longer accepts this, for example because it has started.
  tooLate,

  /// Only the creator of the game may do this.
  notAllowed,
  serverFull,
  tooManyAttempts,

  /// The game was opened with the same ticket elsewhere.
  replaced,
  internal,
}

ServerError errorByName(Object? name) =>
    ServerError.values.asNameMap()[name] ?? ServerError.internal;

enum SeatKind {
  /// Waits for somebody who was given the code.
  open,

  /// Waits for anybody. Games with such a seat are in the list of open games.
  forAll,
  human,

  /// A computer player of any kind. The others never learn more than this.
  computer,

  // The same names as in `Character`.
  balanced,
  rush,
  fortress,
  economy;

  bool get isComputer => index >= computer.index;

  /// Whether somebody can still join on this seat.
  bool get isFree => this == open || this == forAll;

  /// What everybody may know.
  SeatKind get shown => isComputer ? computer : this;
}

/// What everyone in a game may know about one player.
class SeatInfo {
  const SeatInfo({
    required this.name,
    required this.kind,
    this.connected = false,
    this.away = false,
    this.ready = false,
    this.missed = 0,
  });

  SeatInfo.fromJson(Map<String, dynamic> j)
    : name = j['name'] as String,
      kind = SeatKind.values.byName(j['kind'] as String),
      connected = j['connected'] as bool,
      away = j['away'] as bool,
      ready = j['ready'] as bool,
      missed = j['missed'] as int;

  /// Empty unless a human has the seat.
  final String name;
  final SeatKind kind;
  final bool connected;

  /// The computer plays until this human returns.
  final bool away;

  /// Whether the round does not have to wait for this player any longer.
  final bool ready;

  /// Rounds in a row that ran out of time.
  final int missed;

  Map<String, dynamic> toJson() => {
    'name': name,
    'kind': kind.name,
    'connected': connected,
    'away': away,
    'ready': ready,
    'missed': missed,
  };
}

enum GameStatus { lobby, running, finished }

/// A waiting game that anybody may join. Neither names nor the code are in it:
/// those are only for people who take part.
class OpenGame {
  const OpenGame({
    required this.id,
    required this.seats,
    required this.config,
    required this.limitSeconds,
  });

  OpenGame.fromJson(Map<String, dynamic> j)
    : id = j['id'] as String,
      seats = [
        for (final k in j['seats'] as List) SeatKind.values.byName(k as String),
      ],
      config = ViewConfig.fromJson(j['config'] as Map<String, dynamic>),
      limitSeconds = j['limit'] as int?;

  /// Only good for joining from the list.
  final String id;
  final List<SeatKind> seats;
  final ViewConfig config;
  final int? limitSeconds;

  int get freeSeats => seats.where((k) => k == SeatKind.forAll).length;

  Map<String, dynamic> toJson() => {
    'id': id,
    'seats': [for (final k in seats) k.name],
    'config': config.toJson(),
    'limit': limitSeconds,
  };
}

/// What a game looks like from one seat, without anything from the map.
class GameInfo {
  const GameInfo({
    required this.status,
    required this.seat,
    required this.seats,
    required this.code,
    required this.config,
    required this.limitSeconds,
    this.round = 0,
    this.winner,
    this.isOut = false,
    this.remainingSeconds,
  });

  GameInfo.fromJson(Map<String, dynamic> j)
    : status = GameStatus.values.byName(j['status'] as String),
      seat = j['seat'] as int,
      seats = [
        for (final s in j['seats'] as List)
          SeatInfo.fromJson(s as Map<String, dynamic>),
      ],
      code = j['code'] as String?,
      config = ViewConfig.fromJson(j['config'] as Map<String, dynamic>),
      limitSeconds = j['limit'] as int?,
      round = j['round'] as int,
      winner = j['winner'] as int?,
      isOut = j['out'] as bool,
      remainingSeconds = j['remaining'] as int?;

  final GameStatus status;

  /// The seat of the player who receives this.
  final int seat;
  final List<SeatInfo> seats;

  /// For joining. Null once the game has started.
  final String? code;
  final ViewConfig config;

  /// Time for a round, or null for no limit.
  final int? limitSeconds;
  final int round;
  final int? winner;

  /// Whether the player has lost while others go on.
  final bool isOut;

  /// Until the round is played in any case. Relative, as clocks may differ.
  final int? remainingSeconds;

  bool get isCreator => seat == 0;
  SeatInfo get me => seats[seat];

  /// Whether the others wait for this player, or will soon.
  bool get needsMe => status == GameStatus.running && !me.ready && !isOut;

  /// For notifications.
  GameNews get news => GameNews(
    phase: NewsPhase.values.byName(status.name),
    round: round,
    needsMe: needsMe,
    isCreator: isCreator,
    people: [
      for (final s in seats)
        if (s.kind == SeatKind.human) s.name,
    ],
    freeSeats: seats.where((s) => s.kind.isFree).length,
  );

  Map<String, dynamic> toJson() => {
    'status': status.name,
    'seat': seat,
    'seats': [for (final s in seats) s.toJson()],
    'code': code,
    'config': config.toJson(),
    'limit': limitSeconds,
    'round': round,
    'winner': winner,
    'out': isOut,
    'remaining': remainingSeconds,
  };
}

enum NoticeKind {
  /// The creator handed out a new ticket for the seat.
  newTicket,

  /// The seat ran out of time.
  missedRound,

  /// The computer took over.
  away,
  returned,
}

/// Something about a player, not about the game itself.
class Notice {
  const Notice(this.kind, this.seat);

  Notice.fromJson(Map<String, dynamic> j)
    : kind = NoticeKind.values.byName(j['kind'] as String),
      seat = j['seat'] as int;

  final NoticeKind kind;
  final int seat;

  Map<String, dynamic> toJson() => {'kind': kind.name, 'seat': seat};
}

/// The wish for a new game. The creator takes the first seat.
class GameRequest {
  const GameRequest({
    required this.name,
    required this.others,
    required this.config,
    required this.limitSeconds,
    this.password = '',
  });

  factory GameRequest.fromJson(Map<String, dynamic> j) {
    final request = GameRequest(
      name: cleanName(j['name']),
      others: [
        for (final k in j['others'] as List)
          SeatKind.values.byName(k as String),
      ],
      config: ViewConfig.fromJson(j['config'] as Map<String, dynamic>),
      limitSeconds: j['limit'] as int?,
      password: j['password'] as String? ?? '',
    );
    final players = request.others.length + 1;
    final limit = request.limitSeconds;
    if (players < Rules.minPlayers ||
        players > Rules.maxPlayers ||
        players != request.config.players ||
        request.others.contains(SeatKind.human) ||
        limit != null && (limit < 10 || limit > 30 * 24 * 3600)) {
      throw const FormatException('Invalid game');
    }
    return request;
  }

  final String name;
  final List<SeatKind> others;
  final ViewConfig config;
  final int? limitSeconds;

  /// Some servers let only those create games who know a password.
  final String password;

  Map<String, dynamic> toJson() => {
    'name': name,
    'others': [for (final k in others) k.name],
    'config': config.toJson(),
    'limit': limitSeconds,
    'password': password,
  };
}

/// A name that fits into one line. Throws if nothing is left of it.
String cleanName(Object? name) {
  final text = (name as String)
      .replaceAll(RegExp(r'[\p{C}\p{Z}]+', unicode: true), ' ')
      .trim();
  if (text.isEmpty) throw const FormatException('Missing name');
  final runes = text.runes;
  return runes.length <= 20
      ? text
      : String.fromCharCodes(runes.take(20)).trim();
}

/// Sent by the app over the connection of a game.
sealed class ClientMessage {
  const ClientMessage();

  static ClientMessage fromJson(Map<String, dynamic> j) => switch (j['t']) {
    'hello' => Hello(j['ticket'] as String, version: j['version'] as int),
    'orders' => OrdersMessage(
      j['nr'] as int,
      j['round'] as int,
      commandsFromJson(j['commands']),
      done: j['done'] as bool,
    ),
    'leave' => const LeaveMessage(),
    'back' => const BackMessage(),
    'ping' => const PingMessage(),
    final other => throw FormatException('Unknown message "$other"'),
  };

  Map<String, dynamic> toJson();
}

/// Always the first message.
class Hello extends ClientMessage {
  const Hello(this.ticket, {this.version = protocolVersion});
  final String ticket;
  final int version;
  @override
  Map<String, dynamic> toJson() => {
    't': 'hello',
    'ticket': ticket,
    'version': version,
  };
}

/// Everything the player wants to do in [round] so far. Replaces what they
/// sent before, so repeating it after a lost connection does no harm.
class OrdersMessage extends ClientMessage {
  const OrdersMessage(this.nr, this.round, this.commands, {required this.done});

  /// Comes back in the answer.
  final int nr;
  final int round;
  final List<Command> commands;

  /// Whether the round may be played. Can be taken back until then.
  final bool done;

  @override
  Map<String, dynamic> toJson() => {
    't': 'orders',
    'nr': nr,
    'round': round,
    'commands': [for (final c in commands) c.toJson()],
    'done': done,
  };
}

/// The computer shall play until the player comes back.
class LeaveMessage extends ClientMessage {
  const LeaveMessage();
  @override
  Map<String, dynamic> toJson() => {'t': 'leave'};
}

/// The player takes over from the computer again.
class BackMessage extends ClientMessage {
  const BackMessage();
  @override
  Map<String, dynamic> toJson() => {'t': 'back'};
}

/// Answered at once, to notice dead connections.
class PingMessage extends ClientMessage {
  const PingMessage();
  @override
  Map<String, dynamic> toJson() => {'t': 'ping'};
}

sealed class ServerMessage {
  const ServerMessage();

  static ServerMessage fromJson(Map<String, dynamic> j) {
    Map<String, dynamic> map(String key) => j[key] as Map<String, dynamic>;
    return switch (j['t']) {
      'info' => InfoMessage(GameInfo.fromJson(map('info'))),
      'state' => StateMessage(
        info: GameInfo.fromJson(map('info')),
        view: PlayerView.fromJson(map('view')),
        report: eventsFromJson(j['report']),
        notices: [
          for (final n in j['notices'] as List)
            Notice.fromJson(n as Map<String, dynamic>),
        ],
        commands: commandsFromJson(j['commands']),
      ),
      'received' => ReceivedMessage(j['nr'] as int),
      'error' => ErrorMessage(errorByName(j['error'])),
      'pong' => const PongMessage(),
      final other => throw FormatException('Unknown message "$other"'),
    };
  }

  Map<String, dynamic> toJson();
}

List<GameEvent> eventsFromJson(Object? list) => [
  for (final e in list! as List) GameEvent.fromJson(e as Map<String, dynamic>),
];

List<Command> commandsFromJson(Object? list) => [
  for (final c in list! as List) Command.fromJson(c as Map<String, dynamic>),
];

/// Something about the players changed. The only message before the start.
class InfoMessage extends ServerMessage {
  const InfoMessage(this.info);
  final GameInfo info;
  @override
  Map<String, dynamic> toJson() => {'t': 'info', 'info': info.toJson()};
}

/// Everything the player may know at the beginning of the round.
class StateMessage extends ServerMessage {
  const StateMessage({
    required this.info,
    required this.view,
    required this.report,
    required this.notices,
    required this.commands,
  });
  final GameInfo info;
  final PlayerView view;

  /// Since the last round the player has finished.
  final List<GameEvent> report;
  final List<Notice> notices;

  /// What the player has ordered in this round, maybe on another device.
  final List<Command> commands;

  @override
  Map<String, dynamic> toJson() => {
    't': 'state',
    'info': info.toJson(),
    'view': view.toJson(),
    'report': [for (final e in report) e.toJson()],
    'notices': [for (final n in notices) n.toJson()],
    'commands': [for (final c in commands) c.toJson()],
  };
}

/// The server has stored the orders with this number.
class ReceivedMessage extends ServerMessage {
  const ReceivedMessage(this.nr);
  final int nr;
  @override
  Map<String, dynamic> toJson() => {'t': 'received', 'nr': nr};
}

/// The server closes the connection after this.
class ErrorMessage extends ServerMessage {
  const ErrorMessage(this.error);
  final ServerError error;
  @override
  Map<String, dynamic> toJson() => {'t': 'error', 'error': error.name};
}

class PongMessage extends ServerMessage {
  const PongMessage();
  @override
  Map<String, dynamic> toJson() => {'t': 'pong'};
}
