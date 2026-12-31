import 'messages.dart';

/// What a player shares to invite somebody or to move to another device.
///
/// The interesting part comes after a `#`, so browsers never send it to the
/// server and it does not end up in any log.
class GameLink {
  const GameLink.join(this.server, String this.code) : ticket = null;
  const GameLink.ticket(this.server, String this.ticket) : code = null;

  /// Null if only a code was given.
  final Uri? server;
  final String? code;
  final String? ticket;

  /// Opens in every browser, provided that the server delivers the web app.
  @override
  String toString() =>
      '${server ?? ''}#/${code != null ? 'join/$code' : 'ticket/$ticket'}';

  /// Understands codes and shared links. [here] is the address of the running
  /// web app, if any.
  static GameLink? parse(String text, {Uri? here}) {
    final trimmed = text.trim();
    if (_code(trimmed) case final code?) return GameLink.join(here, code);
    final uri = Uri.tryParse(trimmed);
    if (uri == null) return null;
    final inside = uri.hasFragment ? Uri.tryParse(uri.fragment) : uri;
    if (inside == null) return null;
    final server = uri.isScheme('http') || uri.isScheme('https')
        ? serverAddress(uri.removeFragment().toString())
        : here;
    final parts = inside.pathSegments.where((s) => s.isNotEmpty).toList();
    if (parts.length != 2) return null;
    switch (parts.first) {
      case 'join':
        final code = _code(parts.last);
        return code == null ? null : GameLink.join(server, code);
      case 'ticket' when RegExp(r'^[\w-]{20,100}$').hasMatch(parts.last):
        return GameLink.ticket(server, parts.last);
    }
    return null;
  }

  static String? _code(String text) {
    final code = text.replaceAll(RegExp(r'[\s-]'), '').toUpperCase();
    return code.length == codeLength &&
            code.split('').every(codeAlphabet.contains)
        ? code
        : null;
  }
}

/// The address of a server as typed by a player, always ending in a slash.
/// Without a scheme, names in the internet are expected to use encryption and
/// devices in the local network are not.
Uri? serverAddress(String text) {
  var address = text.trim();
  if (address.isEmpty) return null;
  if (!address.contains('://')) {
    final host = Uri.tryParse('http://$address')?.host ?? '';
    final local =
        !host.contains('.') ||
        host.contains(':') ||
        host.endsWith('.local') ||
        host.endsWith('.lan') ||
        host.endsWith('.box') ||
        RegExp(r'^\d+\.\d+\.\d+\.\d+$').hasMatch(host);
    address = '${local ? 'http' : 'https'}://$address';
  }
  final uri = Uri.tryParse(address);
  if (uri == null ||
      uri.host.isEmpty ||
      !(uri.isScheme('http') || uri.isScheme('https'))) {
    return null;
  }
  final path = uri.path.endsWith('/') ? uri.path : '${uri.path}/';
  return Uri(
    scheme: uri.scheme,
    host: uri.host,
    port: uri.hasPort ? uri.port : null,
    path: path,
  );
}
