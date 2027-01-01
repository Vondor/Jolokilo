// SPDX-FileCopyrightText: 2027 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/platform/backup/nextcloud_xml.dart';

void main() {
  XmlElement read(String xml) => readXml(utf8.encode(xml));
  final refuses = throwsA(isA<FormatException>());

  test('elements, prefixes and text', () {
    final root = read(
      '\ufeff<?xml version="1.0" encoding="UTF-8"?>\n<!-- hello -->\n'
      '<a xmlns="one" xmlns:p="two" p:x=\'1\' x="2">\n'
      ' <b>1 &lt; 2 &amp;&#x26;&#65;<![CDATA[<&amp;>]]></b >'
      '<p:b/><p:c xmlns:p="three" xmlns=""><d/><p:e /></p:c></a>\n ',
    );
    expect((root.space, root.name), ('one', 'a'));
    expect(root.one('one', 'b')!.text, '1 < 2 &&A<&amp;>');
    expect(root.one('two', 'b')!.text, '');
    final c = root.one('three', 'c')!;
    expect(c.children.map((it) => (it.space, it.name)), [
      ('', 'd'),
      ('three', 'e'),
    ]);
    expect(root.one('two', 'c'), isNull);
  });

  const hostile = {
    'nothing': '',
    'only space': ' \n',
    'no XML': 'Please sign in',
    'a web page': '<!DOCTYPE html><html><body></body></html>',
    'a page without an end': '<html><br></html>',
    'a bomb':
        '<!DOCTYPE a [<!ENTITY x "xxxxxxxxxx"><!ENTITY y "&x;&x;&x;">]>'
        '<a>&y;</a>',
    'a file of the phone':
        '<!DOCTYPE a [<!ENTITY x SYSTEM "file:///etc/hosts">]><a>&x;</a>',
    'a DOCTYPE inside': '<a><!DOCTYPE b></a>',
    'an instruction': '<a><?php x ?></a>',
    'a second declaration': '<a/><?xml version="1.0"?>',
    'a late declaration': ' <?xml version="1.0"?><a/>',
    'another encoding': '<?xml version="1.0" encoding="UTF-16"?><a/>',
    'cut off in an element': '<a><b>1</b',
    'cut off between': '<a><b>1</b>',
    'cut off in an attribute': '<a x="1',
    'a wrong end': '<a><b></a></b>',
    'an end too many': '<a/></a>',
    'two roots': '<a/><b/>',
    'text outside': '<a/>x',
    'CDATA outside': '<![CDATA[x]]><a/>',
    'an unknown prefix': '<x:a/>',
    'a prefix from a sister': '<a><b xmlns:x="1"/><x:c/></a>',
    'an attribute twice': '<a x="1" x="2"/>',
    'no space between attributes': '<a x="1"y="2"/>',
    'no quotes': '<a x=1/>',
    'a < in an attribute': '<a x="<"/>',
    'an unknown name for a sign': '<a>&nbsp;</a>',
    'a lone &': '<a>1 & 2</a>',
    'an & at the end': '<a>1 &</a>',
    'sign 0': '<a>&#0;</a>',
    'half a sign': '<a>&#xD800;</a>',
    'a sign that is too big': '<a>&#x110000;</a>',
    'a number that is no number': '<a>&#x;</a>',
    'a comment without an end': '<a><!-- </a>',
  };
  for (final MapEntry(key: name, value: xml) in hostile.entries) {
    test('refuses $name', () => expect(() => read(xml), refuses));
  }

  test('refuses bytes that are no text', () {
    expect(() => readXml([0x3c, 0x61, 0xff, 0x2f, 0x3e]), refuses);
  });

  test('refuses endless depth and endless lists, and soon', () {
    final watch = Stopwatch()..start();
    expect(() => read('<a>' * 100000), refuses);
    expect(() => read('<a>${'<b/>' * 300000}</a>'), refuses);
    expect(() => read('<a ${' ' * 1000000}'), refuses);
    expect(() => read('<a>${'&' * 1000000}</a>'), refuses);
    expect(() => read('<${'a' * 1000000}'), refuses);
    expect(watch.elapsed, lessThan(const Duration(seconds: 20)));
  });

  test('many prefixes for many elements do not hold up the app', () {
    final spaces = [for (var i = 0; i < 20000; i++) 'xmlns:p$i="$i"'].join(' ');
    final watch = Stopwatch()..start();
    expect(
      () => read('<a $spaces>${'<b xmlns:q="1"/>' * 100000}</a>'),
      refuses,
    );
    // One at a time, in elements within each other.
    final nested = [
      for (var i = 0; i < 31; i++)
        '<a xmlns:p$i="1" '
            'xmlns:q$i="1">',
    ].join();
    expect(() => read('$nested${'<b xmlns:q="1"/>' * 100000}'), refuses);
    // As many as are allowed.
    final most = [for (var i = 0; i < 30; i++) 'xmlns:p$i="$i"'].join(' ');
    read('<a $most>${'<b xmlns:p1="1"/>' * 50000}</a>');
    expect(watch.elapsed, lessThan(const Duration(seconds: 10)));
  });

  group('a list of files', () {
    final asked = Uri.parse(
      'https://cloud.example.org/nc/remote.php/dav/files/sam/Jolokilo',
    );
    const there = '/nc/remote.php/dav/files/sam/Jolokilo';
    String entry(String href, [String prop = '', String status = '200 OK']) =>
        '<D:response><D:href>$href</D:href><D:propstat><D:prop>$prop</D:prop>'
        '<D:status>HTTP/1.1 $status</D:status></D:propstat></D:response>';
    List<DavEntry> entries(String inside) => readDavEntries(
      utf8.encode('<D:multistatus xmlns:D="DAV:">$inside</D:multistatus>'),
      asked,
    );

    test('with its names, sizes and days', () {
      final [folder, file] = entries(
        entry('$there/', '<D:resourcetype><D:collection/></D:resourcetype>') +
            entry(
              '$there/a%20%C3%BC%2525.jolokilo',
              '<D:getcontentlength>12</D:getcontentlength><D:resourcetype/>'
                  '<D:getlastmodified>Wed, 20 Jul 2022 05:12:23 GMT'
                  '</D:getlastmodified>',
            ),
      );
      expect(folder.isFolder, isTrue);
      expect(folder.path, asked.pathSegments);
      expect(file.isFolder, isFalse);
      expect(file.path, [...asked.pathSegments, 'a ü%25.jolokilo']);
      expect(file.bytes, 12);
      expect(file.changed, DateTime.utc(2022, 7, 20, 5, 12, 23));
    });

    test('a whole address and a way around lead where they lead', () {
      final [one, two] = entries(
        entry('https://cloud.example.org$there/a') +
            entry('$there/../../other/b'),
      );
      expect(one.path.last, 'a');
      expect(two.path, ['nc', 'remote.php', 'dav', 'files', 'other', 'b']);
    });

    test('only what the server has counts', () {
      final [file] = entries(
        entry(
          '$there/a',
          '<D:getcontentlength>12</D:getcontentlength>',
          '404 Not Found',
        ),
      );
      expect(file.bytes, isNull);
    });

    test('a size that is no size', () {
      for (final size in ['-1', '1e9', '0x10', '', '9' * 30, '1 2']) {
        final [file] = entries(
          entry('$there/a', '<D:getcontentlength>$size</D:getcontentlength>'),
        );
        expect(file.bytes, isNull, reason: size);
      }
    });

    test('refuses what makes no sense', () {
      expect(() => entries('<D:response/>'), refuses);
      expect(() => entries(entry('https://evil.example$there/a')), refuses);
      expect(() => entries(entry('$there/%FF')), refuses);
      expect(
        () => entries(
          '<D:response><D:href>a</D:href><D:href>b</D:href>'
          '</D:response>',
        ),
        refuses,
      );
      expect(
        () => readDavEntries(utf8.encode('<multistatus/>'), asked),
        refuses,
      );
    });
  });
}
