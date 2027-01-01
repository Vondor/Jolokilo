// SPDX-FileCopyrightText: 2027 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// Why an address can't be used.
enum AddressProblem {
  /// Nothing that could be the address of a server.
  notAnAddress,

  /// It begins with http://, so everything would be readable on the way.
  notSecure,

  /// The name of the server has letters that we can't turn into the form the
  /// internet uses. It works if it is typed in that form (`xn--…`).
  otherLetters,
}

final class AddressException implements Exception {
  const AddressException(this.problem);

  final AddressProblem problem;

  /// Without the address: it says where somebody keeps their files.
  @override
  String toString() => 'AddressException: ${problem.name}';
}

final _host = RegExp(
  r'^(?:[a-z0-9](?:[a-z0-9_-]*[a-z0-9])?\.)*[a-z0-9](?:[a-z0-9_-]*[a-z0-9])?'
  r'\.?$|^\[[0-9a-f:.]*:[0-9a-f:.]*\]$',
);

/// A server's name or number and its port.
final _authority = RegExp(r'^(\[[^\]]*\]|[^:\[\]]+)(?::(\d{0,5}))?$');

/// Files of Nextcloud itself, which no folder is called like.
final _files = RegExp(
  r'/(?:index|remote|status|public)\.php(?:/.*)?$',
  caseSensitive: false,
);

/// What the address of a page of Nextcloud can go on with after that of the
/// server.
final _pages = RegExp(
  r'/(?:apps|settings|s|f|u|login|logout|call|core|ocs)(?=/|$)',
  caseSensitive: false,
);

/// Makes the address of a Nextcloud out of what somebody typed or copied from
/// their browser, such as `cloud.example.org` or
/// `https://example.org/nextcloud/index.php/apps/files`. It always begins with
/// https:// and never ends in a slash. Throws an [AddressException].
Uri nextcloudAddress(String typed) {
  const wrong = AddressException(AddressProblem.notAnAddress);
  var text = typed.trim();
  // One slash too few or too many is common, and http has to be noticed.
  final scheme = RegExp(
    r'^(?:(https?):/+|([a-z][a-z0-9+.-]*)://)',
    caseSensitive: false,
  ).firstMatch(text);
  switch ((scheme?[1] ?? scheme?[2])?.toLowerCase()) {
    case null || 'https':
      text = text.substring(scheme?.end ?? 0);
    case 'http':
      throw const AddressException(AddressProblem.notSecure);
    default:
      throw wrong;
  }
  if (text.length > 1000 || text.contains(RegExp(r'[\s\\\x00-\x1f]'))) {
    throw wrong;
  }
  final end = text.indexOf(RegExp('[/?#]'));
  final server = _authority.firstMatch(end < 0 ? text : text.substring(0, end));
  // Also never a password that somebody typed into the address.
  if (server == null || server[1]!.contains('@')) throw wrong;
  // Its small letter would be an ordinary i, and that is another name.
  if (server[1]!.contains('\u0130')) {
    throw const AddressException(AddressProblem.otherLetters);
  }
  final small = server[1]!.toLowerCase();
  // Looked at before its other form, which hides them.
  if (small.split('.').any((it) => it.startsWith('-') || it.endsWith('-'))) {
    throw wrong;
  }
  final host = _asciiHost(small);
  if (!host.startsWith('[') && host.split('.').any((it) => it.length > 63)) {
    throw wrong;
  }
  final port = int.tryParse(server[2] ?? '');
  if (!_host.hasMatch(host) || port != null && (port < 1 || port > 65535)) {
    throw wrong;
  }
  final uri = Uri.tryParse(
    'https://$host${port == null ? '' : ':$port'}'
    '${end < 0 ? '' : text.substring(end)}',
  );
  if (uri == null) throw wrong;
  final path = uri.path
      .replaceFirst(_files, '')
      .replaceFirst(RegExp(r'/+$'), '');
  // As from https://https://cloud.example.org.
  if (path.startsWith('//')) throw wrong;
  return uri.hasPort
      ? Uri(scheme: 'https', host: uri.host, port: uri.port, path: path)
      : Uri(scheme: 'https', host: uri.host, path: path);
}

/// Where the Nextcloud can be if somebody [typed] this, the likeliest first.
/// `https://example.org/nc/apps/files` is most often a page of the Nextcloud at
/// `https://example.org/nc`, but a folder can have that name, too. So the
/// address is tried as it is, and then without what looks like a page.
List<Uri> nextcloudAddresses(String typed) {
  final whole = nextcloudAddress(typed);
  final shorter = [
    for (final page in _pages.allMatches(whole.path).toList().reversed)
      whole.replace(path: whole.path.substring(0, page.start)),
  ];
  // No address of a page has more of them; the shortest are the likeliest.
  return [whole, ...shorter.skip(shorter.length > 3 ? shorter.length - 3 : 0)];
}

/// The small letters of European languages for which the form for the internet
/// needs nothing but [_punycode]. Others would need tables that Dart lacks.
final _knownLetters = RegExp(
  r'^[\x00-\x7f\u00df-\u00f6\u00f8-\u0131\u0135-\u013e\u0142-\u0148'
  r'\u014b-\u017e]*$',
);

String _asciiHost(String host) {
  if (!host.contains(RegExp(r'[^\x00-\x7f]'))) return host;
  if (!_knownLetters.hasMatch(host)) {
    throw const AddressException(AddressProblem.otherLetters);
  }
  return host
      .split('.')
      .map((it) => it.contains(RegExp(r'[^\x00-\x7f]')) ? _punycode(it) : it)
      .join('.');
}

/// `münchen` becomes `xn--mnchen-3ya` (RFC 3492).
String _punycode(String label) {
  const base = 36, lowest = 1, highest = 26;
  final signs = label.codeUnits;
  final out = StringBuffer('xn--');
  final plain = signs.where((it) => it < 0x80).toList();
  out.write(String.fromCharCodes(plain));
  if (plain.isNotEmpty) out.write('-');
  void digit(int value) =>
      out.writeCharCode(value < 26 ? 0x61 + value : 0x30 + value - 26);
  var done = plain.length;
  var next = 0x80;
  var delta = 0;
  var bias = 72;
  while (done < signs.length) {
    final smallest = signs
        .where((it) => it >= next)
        .reduce((a, b) => a < b ? a : b);
    delta += (smallest - next) * (done + 1);
    next = smallest;
    for (final sign in signs) {
      if (sign < next) delta++;
      if (sign != next) continue;
      var rest = delta;
      for (var k = base; ; k += base) {
        final limit = (k - bias).clamp(lowest, highest);
        if (rest < limit) break;
        digit(limit + (rest - limit) % (base - limit));
        rest = (rest - limit) ~/ (base - limit);
      }
      digit(rest);
      delta = done == plain.length ? delta ~/ 700 : delta ~/ 2;
      done++;
      delta += delta ~/ done;
      var k = 0;
      while (delta > (base - lowest) * highest ~/ 2) {
        delta ~/= base - lowest;
        k += base;
      }
      bias = k + (base - lowest + 1) * delta ~/ (delta + 38);
      delta = 0;
    }
    delta++;
    next++;
  }
  return '$out';
}

/// Whether [uri] is on the same server as [server], over https. Nothing secret
/// goes anywhere else.
bool isSameServer(Uri uri, Uri server) =>
    uri.isScheme('https') &&
    server.isScheme('https') &&
    uri.userInfo.isEmpty &&
    uri.host.isNotEmpty &&
    uri.host == server.host &&
    _portOf(uri) != null &&
    _portOf(uri) == _portOf(server);

/// Null if it is no number that Dart can hold.
int? _portOf(Uri uri) {
  try {
    return uri.port;
  } on FormatException {
    return null;
  }
}

/// [server] with [path], whose parts may hold any signs.
Uri addressOf(Uri server, List<String> path) => server.replace(
  path: [server.path, ...path.map(Uri.encodeComponent)].join('/'),
);
