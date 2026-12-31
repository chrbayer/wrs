/// One player would like a pact with another one.
class Offer {
  const Offer(this.from, this.to, {required this.vision, required this.until});

  Offer.fromJson(Map<String, dynamic> j)
    : from = j['from'] as int,
      to = j['to'] as int,
      vision = j['vision'] as bool,
      until = j['until'] as int;

  final int from, to;

  /// Whether they would share what they see.
  final bool vision;

  /// The first round in which it no longer counts.
  final int until;

  Map<String, dynamic> toJson() => {
    'from': from,
    'to': to,
    'vision': vision,
    'until': until,
  };
}

/// Two players who do not attack each other. Nobody has more than one.
class Pact {
  const Pact(this.a, this.b, {required this.vision, this.ends, this.endedBy});

  Pact.fromJson(Map<String, dynamic> j)
    : a = j['a'] as int,
      b = j['b'] as int,
      vision = j['vision'] as bool,
      ends = j['ends'] as int?,
      endedBy = j['endedBy'] as int?;

  final int a, b;
  final bool vision;

  /// The first round without it, once somebody has given notice. Null as the
  /// one who did so means that there is nobody else left.
  final int? ends, endedBy;

  int? partnerOf(int player) => player == a
      ? b
      : player == b
      ? a
      : null;

  /// Whether [player] sees what the partner sees. Whoever gives notice loses
  /// this at once, or they could spy before they attack.
  bool shows(int player) =>
      vision && partnerOf(player) != null && endedBy != player;

  Pact ending(int round, int? by) =>
      Pact(a, b, vision: vision, ends: round, endedBy: by);

  Map<String, dynamic> toJson() => {
    'a': a,
    'b': b,
    'vision': vision,
    'ends': ends,
    'endedBy': endedBy,
  };
}
