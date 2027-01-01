// SPDX-FileCopyrightText: 2027 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// Why an address can't be used.
enum AddressProblem {
  /// Nothing that could be the address of a server.
  notAnAddress,

  /// It begins with http://, so everything would be readable on the way.
  notSecure,
}

final class AddressException implements Exception {
  const AddressException(this.problem);

  final AddressProblem problem;

  /// Without the address: it says where somebody keeps their files.
  @override
  String toString() => 'AddressException: ${problem.name}';
}

/// Only letters without accents: Dart can't turn others into the form that the
/// internet uses.
final _host = RegExp(
  r'^(?:[a-z0-9](?:[a-z0-9_-]*[a-z0-9])?\.)*[a-z0-9](?:[a-z0-9_-]*[a-z0-9])?'
  r'\.?$|^[0-9a-f:.]*:[0-9a-f:.]*$',
);

/// What the browser shows after the address of the server.
final _pages = RegExp(
  r'/(?:(?:index|remote|status|public)\.php|ocs|apps/(?:files|dashboard)|login)'
  r'(?:/.*)?$',
  caseSensitive: false,
);

/// Makes the address of a Nextcloud out of what somebody typed or copied from
/// their browser, such as `cloud.example.org` or
/// `https://example.org/nextcloud/index.php/apps/files`. It always begins with
/// https:// and never ends in a slash. Throws an [AddressException].
Uri nextcloudAddress(String typed) {
  const wrong = AddressException(AddressProblem.notAnAddress);
  var text = typed.trim();
  final scheme = RegExp(
    r'^([a-z][a-z0-9+.-]*)://',
    caseSensitive: false,
  ).firstMatch(text);
  switch (scheme?[1]!.toLowerCase()) {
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
  final uri = Uri.tryParse('https://$text');
  if (uri == null ||
      // Never a password that somebody typed into the address.
      uri.userInfo.isNotEmpty ||
      !_host.hasMatch(uri.host) ||
      uri.port < 1 ||
      uri.port > 65535) {
    throw wrong;
  }
  final path = uri.path
      .replaceFirst(_pages, '')
      .replaceFirst(RegExp(r'/+$'), '');
  // As from https://https://cloud.example.org.
  if (path.startsWith('//')) throw wrong;
  return Uri(
    scheme: 'https',
    host: uri.host,
    port: uri.hasPort ? uri.port : null,
    path: path,
  );
}

/// Whether [uri] is on the same server as [server], over https. Nothing secret
/// goes anywhere else.
bool isSameServer(Uri uri, Uri server) =>
    uri.isScheme('https') &&
    server.isScheme('https') &&
    uri.userInfo.isEmpty &&
    uri.host.isNotEmpty &&
    uri.host == server.host &&
    uri.port == server.port;

/// [server] with [path], whose parts may hold any signs.
Uri addressOf(Uri server, List<String> path) => server.replace(
  path: [server.path, ...path.map(Uri.encodeComponent)].join('/'),
);
