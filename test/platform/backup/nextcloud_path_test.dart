// SPDX-FileCopyrightText: 2027 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/platform/backup/nextcloud_path.dart';

void main() {
  test('what is typed becomes a path that ends with the folder of the app', () {
    for (final MapEntry(key: typed, value: path) in {
      '': 'Jolokilo',
      '   ': 'Jolokilo',
      '/': 'Jolokilo',
      'Backups': 'Backups/Jolokilo',
      '  Backups  ': 'Backups/Jolokilo',
      '/Backups/': 'Backups/Jolokilo',
      'Backups//Phone': 'Backups/Phone/Jolokilo',
      'Backups / Phone': 'Backups/Phone/Jolokilo',
      './Backups/.': 'Backups/Jolokilo',
      'My backups': 'My backups/Jolokilo',
      'Jolokilo': 'Jolokilo',
      'jolokilo/': 'Jolokilo',
      'Backups/Jolokilo': 'Backups/Jolokilo',
      'Jolokilo/Jolokilo': 'Jolokilo/Jolokilo',
      'Jolokilo/old': 'Jolokilo/old/Jolokilo',
      'Jolokilo2': 'Jolokilo2/Jolokilo',
      'Größe/50% #1 a+b?/😀': 'Größe/50% #1 a+b?/😀/Jolokilo',
      '\u200bBackups\u200e': 'Backups/Jolokilo',
      '\u00a0Backups\u00a0': 'Backups/Jolokilo',
      '...': '.../Jolokilo',
    }.entries) {
      expect(nextcloudPath(typed), path, reason: '"$typed"');
      expect(isNextcloudPath(path), isTrue, reason: path);
      // What the field shows next time leads to the same folder.
      expect(nextcloudPath(typedFor(path)), path, reason: path);
    }
  });

  test('what Nextcloud would refuse is told before it is asked', () {
    for (final MapEntry(key: typed, value: problem) in {
      '..': PathProblem.signs,
      'https://cloud.example.org/f/12': PathProblem.address,
      ' HTTP:/cloud': PathProblem.address,
      'dav://cloud.example.org': PathProblem.address,
      'Backups/../Private': PathProblem.signs,
      r'Backups\Phone': PathProblem.signs,
      'Back\x00ups': PathProblem.signs,
      '.htaccess': PathProblem.reserved,
      'a.filepart': PathProblem.reserved,
      'a.PART/b': PathProblem.reserved,
      'a' * 251: PathProblem.tooLong,
      'ü' * 126: PathProblem.tooLong,
      List.filled(20, 'a').join('/'): PathProblem.tooLong,
    }.entries) {
      expect(
        () => nextcloudPath(typed),
        throwsA(
          isA<PathException>().having((it) => it.problem, 'problem', problem),
        ),
        reason: typed,
      );
    }
    expect(nextcloudPath('a' * 250), '${'a' * 250}/Jolokilo');
  });

  test('a stored path that leads elsewhere does not count', () {
    for (final path in ['', '/', 'a//b', '../a', 'a/..', '/a', 'a/', r'a\b']) {
      expect(isNextcloudPath(path), isFalse, reason: path);
    }
  });

  test('the address of the own server is no folder, also without https', () {
    for (final server in [
      'cloud.example.org',
      ' https://Cloud.Example.org/nextcloud',
      'cloud.example.org:8443',
    ]) {
      for (final typed in [
        'cloud.example.org/apps/files/?dir=/Backups',
        'CLOUD.example.org',
        'cloud.example.org:8443/f/12',
      ]) {
        expect(
          () => nextcloudPath(typed, server: server),
          throwsA(
            isA<PathException>().having(
              (it) => it.problem,
              'problem',
              PathProblem.address,
            ),
          ),
        );
      }
    }
    // Any other can be a folder.
    expect(
      nextcloudPath('www.example.com/2026', server: 'cloud.example.org'),
      'www.example.com/2026/Jolokilo',
    );
    expect(nextcloudPath('cloud', server: 'cloud'), 'cloud/Jolokilo');
    expect(nextcloudPath('', server: ''), 'Jolokilo');
  });

  test('where backups were found: ours is that one or in it', () {
    expect(ownFolderIn('Jolokilo'), 'Jolokilo');
    expect(ownFolderIn('A/Jolokilo'), 'A/Jolokilo');
    expect(ownFolderIn('Archive'), 'Archive/Jolokilo');
    expect(ownFolderIn('x/jolokilo'), 'x/jolokilo/Jolokilo');
  });
}
