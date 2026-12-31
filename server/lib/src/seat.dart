import 'package:wrs_ai/wrs_ai.dart';
import 'package:wrs_core/wrs_core.dart';
import 'package:wrs_protocol/wrs_protocol.dart';

/// Everything the server remembers about one player besides the game itself.
class Seat {
  Seat(this.name, this.kind);

  Seat.fromJson(Map<String, dynamic> j)
    : name = j['name'] as String,
      kind = SeatKind.values.byName(j['kind'] as String),
      away = j['away'] as bool,
      missed = j['missed'] as int,
      done = j['done'] as bool,
      orders = commandsFromJson(j['orders']),
      report = eventsFromJson(j['report']),
      notices = [
        for (final n in j['notices'] as List)
          Notice.fromJson(n as Map<String, dynamic>),
      ],
      _readEvents = j['readEvents'] as int,
      _readNotices = j['readNotices'] as int;

  /// Empty unless a human has the seat.
  String name;
  SeatKind kind;

  /// The computer plays until this human returns.
  bool away = false;

  /// Rounds in a row that ran out of time.
  int missed = 0;

  /// What the player has ordered in this round, and whether that is all.
  List<Command> orders = [];
  bool done = false;

  /// What the player may not have read yet.
  List<GameEvent> report = [];
  List<Notice> notices = [];

  /// How much of it was there when the player finished the round.
  int _readEvents = 0, _readNotices = 0;

  /// Enough for many missed rounds, but not without end.
  static const maxReport = 200;

  bool get isHuman => kind == SeatKind.human;

  /// How a computer plays here. A human who is away is replaced by the most
  /// careful choice.
  Character get character =>
      Character.values.asNameMap()[kind.name] ?? Character.balanced;

  void order(List<Command> commands, {required bool done}) {
    orders = commands;
    this.done = done;
    missed = 0;
    _readEvents = done ? report.length : 0;
    _readNotices = done ? notices.length : 0;
  }

  /// Everything there is has been read or is of no use any more.
  void skipReport() {
    _readEvents = report.length;
    _readNotices = notices.length;
  }

  /// A new round begins, in which [events] are to be told.
  void next(List<GameEvent> events) {
    orders = [];
    done = false;
    report = [...report.skip(_readEvents), ...events];
    notices = notices.sublist(_readNotices);
    if (report.length > maxReport) {
      report = report.sublist(report.length - maxReport);
    }
    if (notices.length > maxReport) {
      notices = notices.sublist(notices.length - maxReport);
    }
    _readEvents = _readNotices = 0;
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'kind': kind.name,
    'away': away,
    'missed': missed,
    'done': done,
    'orders': [for (final c in orders) c.toJson()],
    'report': [for (final e in report) e.toJson()],
    'notices': [for (final n in notices) n.toJson()],
    'readEvents': _readEvents,
    'readNotices': _readNotices,
  };
}
