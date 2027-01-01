// SPDX-FileCopyrightText: 2027 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

/// One element of an XML text. [space] is the address its prefix stands for,
/// so it does not matter which prefix a server uses.
final class XmlElement {
  XmlElement(this.space, this.name);

  final String space;
  final String name;
  final children = <XmlElement>[];
  final _text = StringBuffer();

  /// What is directly in it, without that of its children.
  String get text => _text.toString().trim();

  Iterable<XmlElement> all(String space, String name) =>
      children.where((it) => it.space == space && it.name == name);

  /// Null if there is none. More than one is a [FormatException].
  XmlElement? one(String space, String name) {
    final found = all(space, name).toList();
    if (found.length > 1) throw const FormatException('XML: more than one');
    return found.firstOrNull;
  }
}

const _wrong = FormatException('XML: not as expected');

const _deepest = 32;
const _mostElements = 200000;

/// For one element. Each that says what a prefix means costs time for every
/// element after it, so there is a limit for those, too.
const _mostAttributes = 32;
const _mostPrefixes = 32;

const _nameSigns = r'[A-Za-z_\u0080-\uffff][\w.\-\u0080-\uffff]*';
final _name = RegExp('($_nameSigns)(?::($_nameSigns))?');
final _space = RegExp(r'[ \t\r\n]*');
final _declaration = RegExp(
  r'''<\?xml[ \t\r\n]+version=["']1\.\d["']'''
  r'''(?:[ \t\r\n]+encoding=["']([\w.\-]+)["'])?'''
  r'''(?:[ \t\r\n]+standalone=["'](?:yes|no)["'])?[ \t\r\n]*\?>''',
);
final _reference = RegExp('&([^;&]{0,10};?)');

/// Takes the XML [bytes] of a server apart. They are not trusted: this reads
/// only what a WebDAV server needs (elements, prefixes, text, comments) and
/// refuses everything else with a [FormatException], above all a DOCTYPE, with
/// which a few bytes can become gigabytes or name other files.
XmlElement readXml(List<int> bytes) => _XmlReader(utf8.decode(bytes)).read();

final class _XmlReader {
  _XmlReader(this._text);

  final String _text;
  int _at = 0;

  XmlElement read() {
    if (_declaration.matchAsPrefix(_text) case final match?) {
      if (match[1] case final encoding?
          when !const {'utf-8', 'us-ascii'}.contains(encoding.toLowerCase())) {
        throw _wrong;
      }
      _at = match.end;
    }
    XmlElement? root;
    final open =
        <({XmlElement element, String tag, Map<String, String> uses})>[];
    var count = 0;
    while (_at < _text.length) {
      final next = _text.indexOf('<', _at);
      final between = _text.substring(_at, next < 0 ? _text.length : next);
      if (open.isNotEmpty) {
        open.last.element._text.write(_plain(between));
      } else if (between.trim().isNotEmpty) {
        throw _wrong;
      }
      if (next < 0) break;
      _at = next;
      if (_take('<!--')) {
        _upTo('-->');
      } else if (_take('<![CDATA[')) {
        if (open.isEmpty) throw _wrong;
        open.last.element._text.write(_upTo(']]>'));
      } else if (_take('</')) {
        final tag = _readName().$3;
        _skipSpace();
        if (!_take('>') || open.isEmpty || open.removeLast().tag != tag) {
          throw _wrong;
        }
      } else if (_take('<')) {
        // `<!` and `<?` have no name after them, so they end here.
        final (prefix, name, tag) = _readName();
        final (:spaces, :isEmpty) = _readAttributes(
          open.isEmpty ? const {'': ''} : open.last.uses,
        );
        final element = XmlElement(spaces[prefix] ?? (throw _wrong), name);
        if (++count > _mostElements || open.length >= _deepest) throw _wrong;
        if (open.isNotEmpty) {
          open.last.element.children.add(element);
        } else if (root == null) {
          root = element;
        } else {
          throw _wrong;
        }
        if (!isEmpty) open.add((element: element, tag: tag, uses: spaces));
      }
    }
    if (root == null || open.isNotEmpty) throw _wrong;
    return root;
  }

  /// Of the attributes only those count that say what a prefix means.
  ({Map<String, String> spaces, bool isEmpty}) _readAttributes(
    Map<String, String> outside,
  ) {
    final own = <String, String>{};
    final seen = <String>{};
    while (true) {
      if (seen.length > _mostAttributes) throw _wrong;
      final before = _at;
      _skipSpace();
      if (_take('/>') || _take('>')) {
        final isEmpty = _text[_at - 2] == '/';
        if (own.isEmpty) return (spaces: outside, isEmpty: isEmpty);
        final spaces = {...outside, ...own};
        if (spaces.length > _mostPrefixes) throw _wrong;
        return (spaces: spaces, isEmpty: isEmpty);
      }
      if (_at == before) throw _wrong;
      final (prefix, name, tag) = _readName();
      _skipSpace();
      if (!_take('=')) throw _wrong;
      _skipSpace();
      final quote = _take('"') ? '"' : (_take("'") ? "'" : throw _wrong);
      final raw = _upTo(quote);
      if (raw.contains('<') || !seen.add(tag)) throw _wrong;
      final value = _plain(raw);
      if (tag == 'xmlns') {
        own[''] = value;
      } else if (prefix == 'xmlns') {
        if (value.isEmpty) throw _wrong;
        own[name] = value;
      }
    }
  }

  (String prefix, String name, String tag) _readName() {
    final match = _name.matchAsPrefix(_text, _at) ?? (throw _wrong);
    _at = match.end;
    return match[2] == null
        ? ('', match[1]!, match[0]!)
        : (match[1]!, match[2]!, match[0]!);
  }

  void _skipSpace() => _at = _space.matchAsPrefix(_text, _at)!.end;

  bool _take(String sign) {
    if (!_text.startsWith(sign, _at)) return false;
    _at += sign.length;
    return true;
  }

  String _upTo(String end) {
    final there = _text.indexOf(end, _at);
    if (there < 0) throw _wrong;
    final before = _text.substring(_at, there);
    _at = there + end.length;
    return before;
  }

  static String _plain(String raw) => !raw.contains('&')
      ? raw
      : raw.replaceAllMapped(_reference, (match) {
          final name = match[1]!;
          return switch (name) {
            'amp;' => '&',
            'lt;' => '<',
            'gt;' => '>',
            'quot;' => '"',
            'apos;' => "'",
            _ => String.fromCharCode(_code(name)),
          };
        });

  static int _code(String reference) {
    final match = RegExp(r'^#(?:x([0-9A-Fa-f]{1,6})|(\d{1,7}));$')
        .firstMatch(reference);
    final code = match == null
        ? 0
        : match[1] != null
        ? int.parse(match[1]!, radix: 16)
        : int.parse(match[2]!);
    if (code == 0 || code > 0x10ffff || code >= 0xd800 && code < 0xe000) {
      throw _wrong;
    }
    return code;
  }
}

/// A file or folder on the server. [path] has no `%20` or the like any more.
/// [may] says with letters what the user may do with it, if that was asked for
/// and the server says it: C to make something in it, D and V to delete and
/// rename. D only if that is so for what is in it, too.
typedef DavEntry = ({
  List<String> path,
  bool isFolder,
  int? bytes,
  DateTime? changed,
  String? may,
});

const _dav = 'DAV:';

/// What Nextcloud took over with the code it came from.
const _ownCloud = 'http://owncloud.org/ns';
const _shares = 'http://open-collaboration-services.org/ns';

/// What a PROPFIND or SEARCH at [asked] says. Throws a [FormatException].
List<DavEntry> readDavEntries(List<int> bytes, Uri asked) {
  final root = readXml(bytes);
  if (root.space != _dav || root.name != 'multistatus') throw _wrong;
  return [
    for (final response in root.all(_dav, 'response'))
      _readEntry(response, asked),
  ];
}

DavEntry _readEntry(XmlElement response, Uri asked) {
  final href = response.one(_dav, 'href')?.text ?? (throw _wrong);
  final List<String> path;
  try {
    final uri = asked.resolve(href);
    if (uri.host != asked.host) throw _wrong;
    path = [...uri.pathSegments];
  } on ArgumentError {
    // A wrong percent sign.
    throw _wrong;
  }
  if (path.isNotEmpty && path.last.isEmpty) path.removeLast();
  final found = [
    for (final it in response.all(_dav, 'propstat'))
      if (it.one(_dav, 'status')?.text.split(' ') case [_, '200', ...])
        ...it.all(_dav, 'prop'),
  ];
  String? text(String name, [String space = _dav]) =>
      [for (final it in found) ?it.one(space, name)?.text].firstOrNull;
  final length = text('getcontentlength');
  final bytes = length != null && RegExp(r'^\d{1,15}$').hasMatch(length)
      ? int.parse(length)
      : null;
  DateTime? changed;
  try {
    changed = HttpDate.parse(text('getlastmodified') ?? '');
  } on Exception {
    // It only helps to clean up.
  }
  var may = text('permissions', _ownCloud);
  // Everybody may delete a share itself, which only means to leave it. This sum
  // says with its 8 whether they may delete in it.
  if (int.tryParse(text('share-permissions', _shares) ?? '') case final sum?
      when sum & 8 == 0) {
    may = may?.replaceAll('D', '');
  }
  return (
    path: path,
    isFolder: found.any(
      (it) => it.one(_dav, 'resourcetype')?.one(_dav, 'collection') != null,
    ),
    bytes: bytes,
    changed: changed,
    may: may,
  );
}
