// SPDX-FileCopyrightText: 2027 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/platform/backup/nextcloud_address.dart';

void main() {
  final good = {
    'cloud.example.org': 'https://cloud.example.org',
    '  Cloud.Example.org \n': 'https://cloud.example.org',
    'https://cloud.example.org/': 'https://cloud.example.org',
    'HTTPS://cloud.example.org//': 'https://cloud.example.org',
    'https://cloud.example.org:443': 'https://cloud.example.org',
    'cloud.example.org:8443': 'https://cloud.example.org:8443',
    'example.org/nextcloud/': 'https://example.org/nextcloud',
    'https://example.org/a/b': 'https://example.org/a/b',
    'example.org/nextcloud/index.php': 'https://example.org/nextcloud',
    'https://cloud.example.org/index.php/apps/files/?dir=/&x=1':
        'https://cloud.example.org',
    'https://cloud.example.org/remote.php/dav/files/sam':
        'https://cloud.example.org',
    'https://cloud.example.org/remote.php/webdav/': 'https://cloud.example.org',
    'example.org/login-cloud': 'https://example.org/login-cloud',
    'localhost': 'https://localhost',
    '192.0.2.7/nextcloud': 'https://192.0.2.7/nextcloud',
    '[2001:db8::7]:8443': 'https://[2001:db8::7]:8443',
    'xn--mnchen-3ya.example': 'https://xn--mnchen-3ya.example',
    'https:/cloud.example.org/nc': 'https://cloud.example.org/nc',
    'https:///cloud.example.org': 'https://cloud.example.org',
    // These say the same as Python's punycode.
    'München.example': 'https://xn--mnchen-3ya.example',
    'https://bücher.straße.example:8443/ü':
        'https://xn--bcher-kva.xn--strae-oqa.example:8443/%C3%BC',
    'łódź.example': 'https://xn--d-uga0v4h.example',
    'åäöåäö-x.example': 'https://xn---x-uiaadb2jc.example',
    '${'a' * 63}.example': 'https://${'a' * 63}.example',
  };
  for (final MapEntry(key: typed, :value) in good.entries) {
    test('"${typed.trim()}" is $value', () {
      final address = nextcloudAddress(typed);
      expect('$address', value);
      // What was understood once is understood again.
      expect(nextcloudAddress('$address'), address);
    });
  }

  for (final typed in [
    'http://cloud.example.org',
    ' HTTP://x.example/nc',
    'http:/cloud.example.org',
  ]) {
    test('"$typed" is refused, everybody on the way could read along', () {
      expect(
        () => nextcloudAddress(typed),
        throwsA(
          isA<AddressException>()
              .having((it) => it.problem, 'problem', AddressProblem.notSecure)
              .having((it) => '$it', 'text', isNot(contains('example'))),
        ),
      );
    });
  }

  for (final typed in [
    '',
    '   ',
    'https://',
    'my cloud',
    'example.org/my cloud',
    'ftp://cloud.example.org',
    'file:///etc/passwd',
    'sam@example.org',
    'https://sam:secret@cloud.example.org',
    'cloud..example.org',
    '-cloud.example.org',
    'cloud.example.org:0',
    'cloud.example.org:99999',
    'cloud.example.org:port',
    r'cloud.example.org\nextcloud',
    'cloud.example.org:99999999999999999999',
    'https://[::1]:99999999999999999999/nc',
    '[::1',
    'cloud.example.org\u0000',
    'https://https://cloud.example.org',
    '${'a' * 2000}.example',
    '${'a' * 64}.example',
    // 60 letters, but more in the form of the internet.
    '${'ü' * 60}.example',
    'cloud-.example.org',
    '-ü.example',
    'ü-.example',
  ]) {
    test('"${typed.length > 50 ? 'a long one' : typed}" is no address', () {
      expect(
        () => nextcloudAddress(typed),
        throwsA(
          isA<AddressException>().having(
            (it) => it.problem,
            'problem',
            AddressProblem.notAnAddress,
          ),
        ),
      );
    });
  }

  for (final typed in [
    'мой.example',
    'u\u0308.example',
    '例え.example',
    // Its small letter is an i with a second dot, not the i of "istanbul".
    'İstanbul.example',
  ]) {
    test('"$typed" is told apart from nonsense', () {
      expect(
        () => nextcloudAddress(typed),
        throwsA(
          isA<AddressException>().having(
            (it) => it.problem,
            'problem',
            AddressProblem.otherLetters,
          ),
        ),
      );
    });
  }

  const pages = {
    'example.org/nc': ['/nc'],
    'example.org/nc/apps/files/files?dir=/': ['/nc/apps/files/files', '/nc'],
    'example.org/apps/calendar/': ['/apps/calendar', ''],
    'example.org/settings/user/security': ['/settings/user/security', ''],
    'example.org/nc/s/Ab12': ['/nc/s/Ab12', '/nc'],
    'example.org/nc/f/12': ['/nc/f/12', '/nc'],
    'example.org/login#top': ['/login', ''],
    'example.org/login?redirect_url=https://x.example/apps/a': ['/login', ''],
    'example.org/nc/index.php/s/Ab12': ['/nc'],
    'example.org/apps/nc/apps/files': ['/apps/nc/apps/files', '/apps/nc', ''],
    'example.org/fine/stuff': ['/fine/stuff'],
    'example.org/s/s/s/s/s': ['/s/s/s/s/s', '/s/s', '/s', ''],
  };
  for (final MapEntry(key: typed, value: paths) in pages.entries) {
    test('where "$typed" can lead', () {
      expect(nextcloudAddresses(typed).map((it) => '$it'), [
        for (final path in paths) 'https://example.org$path',
      ]);
    });
  }

  test('the same server is the same name, port and https', () {
    final server = Uri.parse('https://cloud.example.org/nc');
    bool same(String uri) => isSameServer(Uri.parse(uri), server);
    expect(same('https://cloud.example.org/other?x=1'), isTrue);
    expect(same('https://cloud.example.org:443/'), isTrue);
    expect(same('http://cloud.example.org/'), isFalse);
    expect(same('https://cloud.example.org:444/'), isFalse);
    expect(same('https://cloud.example.org.evil.example/'), isFalse);
    expect(same('https://evil.example/cloud.example.org'), isFalse);
    expect(same('https://cloud.example.org@evil.example/'), isFalse);
    expect(same('//cloud.example.org/'), isFalse);
    expect(same('/login/v2/poll'), isFalse);
    const many = 'https://cloud.example.org:99999999999999999999/';
    expect(same(many), isFalse);
    expect(isSameServer(server, Uri.parse(many)), isFalse);
  });

  test('a part of a path stays one part, whatever is in it', () {
    final server = Uri.parse('https://cloud.example.org/nc');
    const user = 'sam ü&%41?#/x';
    final uri = addressOf(server, ['files', user]);
    expect(uri.pathSegments, ['nc', 'files', user]);
    expect(uri.hasQuery || uri.hasFragment, isFalse);
    expect(
      '${addressOf(Uri.parse('https://cloud.example.org'), ['a'])}',
      'https://cloud.example.org/a',
    );
  });
}
