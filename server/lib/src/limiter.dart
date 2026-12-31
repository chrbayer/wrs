import 'dart:io';

/// Slows down guessing: after [max] entries within [window] a client has to
/// wait.
class Limiter {
  Limiter(this.max, this.window);

  /// The longest window in use, which the privacy policy names.
  static const longest = Duration(days: 1);

  final int max;
  final Duration window;
  final Map<String, List<DateTime>> _entries = {};

  bool isBlocked(String client) {
    _forget(client);
    return (_entries[client]?.length ?? 0) >= max;
  }

  void add(String client) {
    if (_entries.length > 10000) {
      tidy();
    }
    (_entries[client] ??= []).add(DateTime.now());
  }

  int get size => _entries.length;

  /// Drops everything that is too old, so no address is kept for longer.
  void tidy() => _entries.keys.toList().forEach(_forget);

  void _forget(String client) {
    final list = _entries[client];
    if (list == null) return;
    final limit = DateTime.now().subtract(window);
    list.removeWhere((t) => t.isBefore(limit));
    if (list.isEmpty) _entries.remove(client);
  }
}

/// What limits are counted by. With IPv6, everybody has countless addresses
/// that only share the first half.
String clientKey(String address) {
  final parsed = InternetAddress.tryParse(address);
  if (parsed == null || parsed.type != InternetAddressType.IPv6) return address;
  final raw = parsed.rawAddress;
  if (raw.take(10).every((b) => b == 0) && raw[10] == 255 && raw[11] == 255) {
    return raw.skip(12).join('.');
  }
  return '${[for (var i = 0; i < 8; i += 2) (raw[i] << 8 | raw[i + 1]).toRadixString(16)].join(':')}::/64';
}
