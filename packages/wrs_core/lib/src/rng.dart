/// Deterministic random number generator (sfc32).
///
/// Uses only 32-bit additions, shifts and xor, so the sequence is identical on
/// native platforms and in JavaScript, where integers are exact up to 53 bits.
class Rng {
  Rng(int seed)
    : _a = 0,
      _b = seed & _mask,
      _c = (seed ~/ _two32) & _mask,
      _d = 1 {
    for (var i = 0; i < 12; i++) {
      nextUint32();
    }
  }

  Rng.fromJson(List<dynamic> s)
    : _a = s[0] as int,
      _b = s[1] as int,
      _c = s[2] as int,
      _d = s[3] as int;

  static const _mask = 0xFFFFFFFF;
  static const _two32 = 0x100000000;

  int _a, _b, _c, _d;

  List<int> toJson() => [_a, _b, _c, _d];

  Rng clone() => Rng.fromJson(toJson());

  int nextUint32() {
    final t = (_a + _b + _d) & _mask;
    _d = (_d + 1) & _mask;
    _a = _b ^ (_b >> 9);
    _b = (_c + ((_c << 3) & _mask)) & _mask;
    _c = ((_c << 21) & _mask) | (_c >> 11);
    _c = (_c + t) & _mask;
    return t;
  }

  /// Uniform value in `0 <= value < max`.
  int nextInt(int max) {
    if (max <= 0 || max > _two32) throw RangeError.range(max, 1, _two32);
    final limit = _two32 - _two32 % max;
    int value;
    do {
      value = nextUint32();
    } while (value >= limit);
    return value % max;
  }

  /// True in [percent] out of 100 cases.
  bool chance(int percent) => nextInt(100) < percent;

  void shuffle<T>(List<T> list) {
    for (var i = list.length - 1; i > 0; i--) {
      final j = nextInt(i + 1);
      final tmp = list[i];
      list[i] = list[j];
      list[j] = tmp;
    }
  }
}
