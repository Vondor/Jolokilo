// SPDX-FileCopyrightText: 2027 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/platform/backup/backup_place.dart';
import 'package:jolokilo/platform/backup/nextcloud_connection.dart';
import 'package:jolokilo/platform/backup/nextcloud_folder.dart';
import 'package:jolokilo/platform/backup/nextcloud_sign_in.dart';

import 'fake_nextcloud.dart';

void main() {
  late Directory folder;
  late ThrowawayCertificate certificate;
  late FakeNextcloud cloud;
  late NextcloudFolder place;
  late File from;
  late File to;

  final content = Uint8List.fromList([
    for (var i = 0; i < 300000; i++) (i * 7 + i ~/ 256) % 256,
  ]);
  const name = 'jolokilo-2026-12-29-18.05-1a2b3c4d-12.jolokilo';
  const path = 'Jolokilo/$name';

  setUpAll(() async {
    folder = await Directory.systemTemp.createTemp('nextcloud-folder');
    certificate = await ThrowawayCertificate.make(folder);
    from = File('${folder.path}/from')..writeAsBytesSync(content);
    to = File('${folder.path}/to');
  });
  tearDownAll(() => folder.delete(recursive: true));

  NextcloudAccount account() => NextcloudAccount(
    server: Uri.parse(cloud.address),
    loginName: FakeNextcloud.loginName,
    userId: cloud.user,
    appPassword: FakeNextcloud.password,
  );

  NextcloudFolder make({NetLimits limits = const NetLimits()}) =>
      NextcloudFolder(account(), newClient: certificate.client, limits: limits);

  /// Gives up soon. Only for tests that wait for it: a busy computer needs
  /// longer now and then.
  NextcloudFolder makeHasty() => make(
    limits: const NetLimits(
      silence: Duration(seconds: 1),
      answer: Duration(seconds: 10),
      perMegabyte: Duration(milliseconds: 100),
    ),
  );

  setUp(() async {
    cloud = await FakeNextcloud.start(certificate, root: '/nextcloud');
    place = make();
    if (to.existsSync()) to.deleteSync();
  });
  tearDown(() => cloud.close());

  Matcher fails(PlaceProblem problem) => throwsA(
    isA<PlaceException>()
        .having((it) => it.problem, 'problem', problem)
        .having(
          (it) => '$it',
          'text',
          allOf(
            isNot(contains('localhost')),
            isNot(contains('127.0.0.1')),
            isNot(contains('sam')),
            isNot(contains(FakeNextcloud.password)),
          ),
        ),
  );

  void put(String path, [List<int> bytes = const [1, 2, 3], DateTime? when]) {
    cloud.files['Jolokilo'] ??= CloudFile.folder(DateTime.now());
    cloud.files[path] = CloudFile(bytes, when ?? DateTime.now());
  }

  /// Misbehaves only when [method] is asked for, and only [times] often.
  void fault(
    String method,
    Future<bool> Function(HttpRequest request) act, {
    int times = 1000,
  }) {
    var left = times;
    cloud.fault = (request) async =>
        request.method == method && left-- > 0 && await act(request);
  }

  Future<bool> hangUp(HttpRequest request) async {
    await cutOff(request);
    return true;
  }

  List<String> leftOver() => [
    for (final it in cloud.files.keys)
      if (it != 'Jolokilo') it,
  ];

  test('makes its folder, writes, lists, reads and deletes', () async {
    cloud.files['Private.txt'] = CloudFile([1], DateTime.now());
    // To look makes nothing.
    expect(await place.list(), isEmpty);
    expect(cloud.files.keys, ['Private.txt']);
    await place.write(name, from);
    expect(cloud.files['Jolokilo']!.isFolder, isTrue);
    expect(cloud.files[path]!.bytes, content);
    expect(await place.list(), [(name: name, bytes: content.length)]);
    await place.read(name, to);
    expect(to.readAsBytesSync(), content);
    await place.delete(name);
    expect(await place.list(), isEmpty);
    expect(cloud.files.keys, unorderedEquals(['Private.txt', 'Jolokilo']));
    // Everything stayed in the folder. Above it, the app only asks what it may.
    final files = '/nextcloud/remote.php/dav/files/${cloud.user}/';
    expect(cloud.log.toSet().where((it) => !it.contains(' ${files}Jolokilo')), [
      'PROPFIND ${files.substring(0, files.length - 1)}',
    ]);
  });

  test('writes under another name first, and it is none of a backup', () async {
    String? during;
    fault('MOVE', (request) async {
      during = leftOver().single;
      return false;
    });
    await place.write(name, from);
    // The backups look for ".jolokilo", and Nextcloud refuses ".part".
    expect(during, startsWith('Jolokilo/jolokilo-unfinished-'));
    expect(during, isNot(contains('.jolokilo')));
    expect(during, isNot(endsWith('.part')));
    expect(leftOver(), [path]);
  });

  test('makes its folder again if the user deleted it', () async {
    await place.list();
    cloud.files.clear();
    await place.write(name, from);
    expect(leftOver(), [path]);
  });

  test('copes with an empty file and with other signs in names', () async {
    final empty = File('${folder.path}/empty')..writeAsBytesSync([]);
    const odd = 'a b%41 ü?#&+;.jolokilo';
    await place.write(odd, empty);
    expect(await place.list(), [(name: odd, bytes: 0)]);
    await place.read(odd, to);
    expect(to.lengthSync(), 0);
    await place.delete(odd);
    expect(leftOver(), isEmpty);
  });

  test('lists other files, but no folders and nothing in them', () async {
    put('Jolokilo/holiday.jpg');
    cloud.files['Jolokilo/more'] = CloudFile.folder(DateTime.now());
    for (final prefix in ['d', 'D', 'x1', '']) {
      cloud.prefix = prefix;
      expect(await place.list(), [(name: 'holiday.jpg', bytes: 3)]);
    }
  });

  test('a folder is never deleted or read as a file', () async {
    put('Jolokilo/more/inside');
    cloud.files['Jolokilo/more'] = CloudFile.folder(DateTime.now());
    await expectLater(place.delete('more'), fails(PlaceProblem.noSuchFile));
    await expectLater(place.read('more', to), fails(PlaceProblem.failed));
    expect(cloud.files, contains('Jolokilo/more/inside'));
  });

  test('a file that is not there', () async {
    await place.list();
    await expectLater(place.read(name, to), fails(PlaceProblem.noSuchFile));
    await expectLater(place.delete(name), fails(PlaceProblem.noSuchFile));
    expect(to.existsSync(), isFalse);
  });

  test('a name that leads out of the folder is refused', () async {
    cloud.files['Private.txt'] = CloudFile([1], DateTime.now());
    for (final bad in ['../Private.txt', '..', '.', '', 'a/b', r'a\b', 'a\n']) {
      await expectLater(place.write(bad, from), fails(PlaceProblem.failed));
      await expectLater(place.read(bad, to), fails(PlaceProblem.failed));
      await expectLater(place.delete(bad), fails(PlaceProblem.failed));
    }
    expect(cloud.log, isEmpty);
  });

  group('a name that is taken', () {
    test('is refused, also with other capital letters', () async {
      for (final taken in [path, path.toUpperCase()]) {
        put(taken.replaceFirst('JOLOKILO/', 'Jolokilo/'));
        await expectLater(place.write(name, from), fails(PlaceProblem.failed));
        expect(cloud.files.values.last.bytes, [1, 2, 3]);
        cloud.files.clear();
      }
      expect(cloud.log.where((it) => it.startsWith('PUT')), isEmpty);
    });

    test('is not touched if it was taken in the meantime', () async {
      fault('MOVE', (request) async {
        put(path);
        return false;
      });
      await expectLater(place.write(name, from), fails(PlaceProblem.failed));
      expect(cloud.files[path]!.bytes, [1, 2, 3]);
      expect(leftOver(), [path]);
    });
  });

  group('writing fails', () {
    tearDown(() => expect(leftOver(), isEmpty));

    test('without room', () async {
      fault('PUT', always(507));
      await expectLater(place.write(name, from), fails(PlaceProblem.full));
    });

    test('without room, if the server says so before it read all', () async {
      final big = File('${folder.path}/big')
        ..writeAsBytesSync(Uint8List(30000000));
      fault('PUT', (request) async {
        final socket = await request.response.detachSocket(writeHeaders: false);
        socket.write(
          'HTTP/1.1 507 Insufficient Storage\r\nContent-Length: 0\r\n'
          'Connection: close\r\n\r\n',
        );
        await socket.flush();
        await Future<void>.delayed(const Duration(milliseconds: 300));
        socket.destroy();
        return true;
      });
      await expectLater(
        place.write(name, big),
        throwsA(
          isA<PlaceException>().having(
            (it) => it.problem,
            'problem',
            // If the connection breaks first, the answer can be lost.
            anyOf(PlaceProblem.full, PlaceProblem.offline),
          ),
        ),
      );
    });

    test('if not all of it arrived', () async {
      fault('PUT', (request) async {
        await request.drain<void>();
        final part = request.uri.pathSegments.last;
        put('Jolokilo/$part', content.sublist(1));
        request.response.statusCode = 201;
        await request.response.close();
        return true;
      });
      await expectLater(place.write(name, from), fails(PlaceProblem.failed));
    });

    test('if the connection ends in the middle', () async {
      fault('PUT', hangUp);
      await expectLater(place.write(name, from), fails(PlaceProblem.offline));
    });

    test('if the answer to the file is lost', () async {
      fault('PUT', (request) async {
        await request.drain<void>();
        put('Jolokilo/${request.uri.pathSegments.last}', content);
        return hangUp(request);
      });
      await expectLater(place.write(name, from), fails(PlaceProblem.offline));
    });

    test('if the server takes nothing any more', () async {
      final big = File('${folder.path}/big')
        ..writeAsBytesSync(Uint8List(30000000));
      fault('PUT', (_) => Completer<bool>().future);
      place = makeHasty();
      final watch = Stopwatch()..start();
      await expectLater(place.write(name, big), fails(PlaceProblem.offline));
      expect(watch.elapsed, lessThan(const Duration(seconds: 20)));
    });

    test('if the server can not rename', () async {
      for (final status in [423, 500]) {
        fault('MOVE', always(status));
        await expectLater(place.write(name, from), fails(PlaceProblem.failed));
      }
      fault('MOVE', always(403));
      await expectLater(place.write(name, from), fails(PlaceProblem.readOnly));
      fault('MOVE', always(507));
      await expectLater(place.write(name, from), fails(PlaceProblem.full));
      fault('MOVE', hangUp);
      await expectLater(place.write(name, from), fails(PlaceProblem.offline));
    });

    test('if the file on the phone is gone', () async {
      await expectLater(
        place.write(name, File('${folder.path}/nowhere')),
        fails(PlaceProblem.failed),
      );
    });

    test('if the folder goes away in the middle', () async {
      fault('PUT', (_) async {
        cloud.files.clear();
        return false;
      });
      await expectLater(place.write(name, from), fails(PlaceProblem.failed));
      fault('MOVE', (_) async {
        cloud.files.clear();
        return false;
      });
      place = make();
      await expectLater(place.write(name, from), fails(PlaceProblem.failed));
    });
  });

  test('a file that got its name counts, even if the answer is lost', () async {
    for (final end in [hangUp, always(504)]) {
      fault('MOVE', (request) async {
        cloud.files[path] = cloud.files.remove(leftOver().single)!;
        return end(request);
      });
      await place.write(name, from);
      expect(cloud.files[path]!.bytes, content);
      cloud.files.remove(path);
    }
  });

  test('cleans up what was left a day ago, and only that', () async {
    final old = DateTime.now().subtract(const Duration(hours: 25));
    final recent = DateTime.now().subtract(const Duration(hours: 23));
    const unfinished = 'Jolokilo/jolokilo-unfinished-';
    put('${unfinished}aaaaaaaaaaaaaaaaaa-_.tmp', [1], old);
    put('${unfinished}bbbbbbbbbbbbbbbbbbbb.tmp', [1], recent);
    put('${unfinished}workout.tmp', [1], old);
    put('Jolokilo/holiday.jpg', [1], old);
    await place.write(name, from);
    expect(leftOver(), [
      '${unfinished}bbbbbbbbbbbbbbbbbbbb.tmp',
      '${unfinished}workout.tmp',
      'Jolokilo/holiday.jpg',
      path,
    ]);
  });

  test('nothing that goes wrong while cleaning up stops the backup', () async {
    final old = DateTime.now().subtract(const Duration(days: 2));
    for (final answer in [
      hangUp,
      always(500),
      always(200, body: 'x' * 1000000),
      always(302, headers: {'location': 'https://evil.example'}),
    ]) {
      put('Jolokilo/jolokilo-unfinished-aaaaaaaaaaaaaaaaaaaa.tmp', [1], old);
      fault('DELETE', answer);
      await place.write(name, from);
      expect(cloud.files[path]!.bytes, content);
      cloud.files.clear();
    }
  });

  test('whoever waits for it waits longer than it tries', () {
    const limits = NetLimits();
    const mb = 1 << 20;
    for (final bytes in [0, mb, 200 * mb]) {
      // The file itself and the eight short questions around it.
      final itself = limits.answer * 9 + limits.perMegabyte * (bytes / mb);
      expect(place.longest(bytes), greaterThan(itself));
    }
  });

  test('a slow way out is no silence', () async {
    final big = File('${folder.path}/slow')
      ..writeAsBytesSync(Uint8List(3000000));
    place = make(
      limits: const NetLimits(
        silence: Duration(seconds: 1),
        answer: Duration(seconds: 2),
        perMegabyte: Duration(seconds: 20),
      ),
    );
    // The bytes wait in the phone meanwhile.
    fault('PUT', (_) async {
      await Future<void>.delayed(const Duration(seconds: 4));
      return false;
    });
    await place.write(name, big);
    expect(cloud.files[path]!.bytes, hasLength(3000000));
  });

  group('reading fails', () {
    setUp(() => put(path, content));
    tearDown(() {
      expect(to.existsSync(), isFalse);
      expect(File('${to.path}.part').existsSync(), isFalse);
      expect(cloud.files[path]!.bytes, content);
    });

    test('if it is cut off', () async {
      fault('GET', (request) async {
        await cutOff(
          request,
          'HTTP/1.1 200 OK\r\nContent-Length: 1000\r\n\r\nhalf',
        );
        return true;
      });
      await expectLater(place.read(name, to), fails(PlaceProblem.offline));
    });

    test('if it is cut off and the server had told no length', () async {
      fault('GET', (request) async {
        await cutOff(request, 'HTTP/1.1 200 OK\r\n\r\nhalf');
        return true;
      });
      await expectLater(place.read(name, to), fails(PlaceProblem.offline));
    });

    test('if more comes than there is', () async {
      fault('GET', (request) async {
        await cutOff(
          request,
          'HTTP/1.1 200 OK\r\nConnection: close\r\n\r\n${'x' * 300001}',
        );
        return true;
      });
      await expectLater(place.read(name, to), fails(PlaceProblem.failed));
    });

    test('if the server says it is bigger than any backup', () async {
      fault('GET', (request) async {
        await cutOff(
          request,
          'HTTP/1.1 200 OK\r\nContent-Length: 99999999999999\r\n\r\nx',
        );
        return true;
      });
      await expectLater(place.read(name, to), fails(PlaceProblem.failed));
    });

    test('if it stops in the middle', () async {
      fault('GET', (request) async {
        request.response
          ..contentLength = 1000
          ..write('half');
        await request.response.flush();
        return Completer<bool>().future;
      });
      place = makeHasty();
      await expectLater(place.read(name, to), fails(PlaceProblem.offline));
    });

    test('if the phone has no place for it', () async {
      await expectLater(
        place.read(name, File('${folder.path}/nowhere/to')),
        fails(PlaceProblem.failed),
      );
    });

    test('if the phone is full', () async {
      // Linux has a file that is always full.
      final full = Link('${to.path}.part');
      await full.create('/dev/full');
      addTearDown(() async {
        if (full.existsSync()) await full.delete();
      });
      await expectLater(place.read(name, to), fails(PlaceProblem.full));
    }, skip: File('/dev/full').existsSync() ? false : 'only on Linux');
  });

  group('everything fails', () {
    Future<void> allFail(PlaceProblem problem) async {
      await expectLater(place.list(), fails(problem));
      await expectLater(place.write(name, from), fails(problem));
      await expectLater(place.read(name, to), fails(problem));
      await expectLater(place.delete(name), fails(problem));
    }

    test('once the password was taken back', () async {
      put(path);
      cloud.isPasswordValid = false;
      await allFail(PlaceProblem.gone);
      expect(cloud.files[path]!.bytes, [1, 2, 3]);
    });

    test('without the server', () async {
      await cloud.close();
      await allFail(PlaceProblem.offline);
    });

    test('with errors and answers that make no sense', () async {
      for (final answer in [
        always(500),
        always(503),
        always(429),
        always(200, body: '<html>Please sign in</html>'),
        always(207, body: '<html>Please sign in</html>'),
        always(207, body: '<d:multistatus xmlns:d="DAV:"/>'),
        always(207, body: '<!DOCTYPE a [<!ENTITY x "y">]><a>&x;</a>'),
      ]) {
        cloud.fault = answer;
        await expectLater(place.list(), fails(PlaceProblem.failed));
        await expectLater(place.write(name, from), fails(PlaceProblem.failed));
        await expectLater(place.delete(name), fails(PlaceProblem.failed));
      }
      expect(cloud.log.where((it) => !it.startsWith('PROPFIND')), isEmpty);
    });

    test('if the password is not allowed at the files', () async {
      cloud.fault = always(403);
      await expectLater(place.list(), fails(PlaceProblem.refused));
      await expectLater(place.write(name, from), fails(PlaceProblem.refused));
      // Also if only the folder can't be made.
      cloud.fault = (request) async =>
          request.method == 'MKCOL' && await always(403)(request);
      await expectLater(place.write(name, from), fails(PlaceProblem.refused));
      // As a real one does it: it shows no files, and allows none.
      cloud
        ..fault = null
        ..allowsFiles = false;
      put(path);
      await expectLater(place.list(), fails(PlaceProblem.refused));
      await expectLater(place.write(name, from), fails(PlaceProblem.refused));
    });

    test('with a redirect, and the password goes nowhere else', () async {
      final other = await FakeNextcloud.start(certificate, root: '/nextcloud');
      addTearDown(other.close);
      final plain = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => plain.close(force: true));
      var asked = 0;
      plain.listen((_) => asked++);
      for (final to in [
        other.address,
        'http://localhost:${plain.port}/',
        'http://${Uri.parse(cloud.address).authority}/',
      ]) {
        for (final status in [301, 302, 307, 308]) {
          cloud.fault = always(status, headers: {'location': to});
          await allFail(PlaceProblem.failed);
        }
      }
      expect(other.log, isEmpty);
      expect(asked, 0);
    });

    test('with a certificate that nobody signed, as the app is made', () async {
      // Most likely a Wi-Fi with a page of its own: the sign-in was trusted.
      place = NextcloudFolder(account());
      await allFail(PlaceProblem.offline);
      expect(cloud.log, isEmpty);
    });

    test('with an endless list', () async {
      final much = 'x' * (1 << 20);
      cloud.fault = (request) async {
        request.response.statusCode = 207;
        for (var i = 0; i < 40; i++) {
          request.response.write(much);
          await request.response.flush();
        }
        await request.response.close();
        return true;
      };
      await expectLater(place.list(), fails(PlaceProblem.failed));
    });
  });

  test('a packed list is read, and one that never ends is not', () async {
    put(path);
    cloud.packsAlways = true;
    expect(await place.list(), [(name: name, bytes: 3)]);
    cloud.fault = bomb(207);
    await expectLater(place.list(), fails(PlaceProblem.failed));
  });

  test('the limit counts what is unpacked', () async {
    cloud.fault = bomb(200);
    final connection = NextcloudConnection(
      Uri.parse(cloud.address),
      newClient: certificate.client,
    );
    addTearDown(connection.close);
    await expectLater(
      connection.ask('GET', Uri.parse(cloud.address), most: 1 << 20),
      throwsA(
        isA<NetProblem>().having(
          (it) => it.trouble,
          'trouble',
          NetTrouble.strange,
        ),
      ),
    );
  });

  test('a list that names a file twice shows it once', () async {
    put(path);
    cloud.fault = always(
      207,
      body: cloud.multistatus(['Jolokilo', path, path]),
    );
    expect(await place.list(), [(name: name, bytes: 3)]);
  });

  test('a foreign file without a size is left out, ours is not', () async {
    put(path, [1, 2, 3, 4]);
    put('Jolokilo/holiday.jpg');
    String without(String size) => cloud
        .multistatus(['Jolokilo', 'Jolokilo/holiday.jpg', path])
        .replaceFirst('<d:getcontentlength>$size</d:getcontentlength>', '');
    cloud.fault = always(207, body: without('3'));
    expect(await place.list(), [(name: name, bytes: 4)]);
    cloud.fault = always(207, body: without('4'));
    await expectLater(place.list(), fails(PlaceProblem.failed));
    // Its name is taken all the same.
    await expectLater(
      place.write('Holiday.jpg', from),
      fails(PlaceProblem.failed),
    );
    expect(cloud.log.where((it) => it.startsWith('PUT')), isEmpty);
  });

  test('a list that shows something from elsewhere is refused', () async {
    put(path);
    cloud.files['Private.txt'] = CloudFile([1], DateTime.now());
    cloud.files['Jolokilo/more'] = CloudFile.folder(DateTime.now());
    put('Jolokilo/more/inside');
    for (final shown in [
      ['Jolokilo', 'Private.txt'],
      ['Jolokilo', 'Jolokilo/more/inside'],
      [path],
      <String>[],
    ]) {
      cloud.fault = always(207, body: cloud.multistatus(shown));
      await expectLater(place.list(), fails(PlaceProblem.failed));
    }
  });

  test('a file called like the folder is not touched', () async {
    cloud.files['Jolokilo'] = CloudFile([1], DateTime.now());
    await expectLater(place.write(name, from), fails(PlaceProblem.noFolder));
    expect(cloud.files['Jolokilo']!.bytes, [1]);
  });

  group('in a folder of the user', () {
    NextcloudFolder at(
      String path, {
      bool isKnown = false,
      Future<void> Function(String path)? onKnown,
    }) => NextcloudFolder(
      account(),
      path: path,
      isKnown: isKnown,
      onKnown: onKnown,
      newClient: certificate.client,
    );

    test('makes what is missing on the way, with any name', () async {
      for (final way in [
        'Backups/Jolokilo',
        'Backups/Jolokilo/Phone/Jolokilo',
        'Sicherungen für zu Hause/#1 100% a+b?/😀/Jolokilo',
      ]) {
        cloud.files.clear();
        cloud.log.clear();
        final place = at(way);
        await place.write(name, from);
        await place.write('x$name', from);
        expect(cloud.files['$way/$name']!.bytes, content);
        expect((await place.list()).map((it) => it.name), [name, 'x$name']);
        await place.read(name, to);
        expect(to.readAsBytesSync(), content);
        await place.delete(name);
        expect(cloud.files.keys.where((it) => !way.startsWith(it)), [
          '$way/x$name',
        ]);
        // Made once, and only what is on the way.
        expect(
          cloud.log.where((it) => it.startsWith('MKCOL')).toSet().length,
          cloud.log.where((it) => it.startsWith('MKCOL')).length,
        );
      }
    });

    test('leaves alone what is there already', () async {
      cloud.makeFolder('Backups/Other app');
      cloud.files['Backups/Other app/file'] = CloudFile([1], DateTime.now());
      await at('Backups/Jolokilo').write(name, from);
      expect(cloud.files['Backups/Other app/file']!.bytes, [1]);
      // Nothing was asked about the folder of another app.
      expect(cloud.log.where((it) => it.contains('Other')), isEmpty);
    });

    test('says that it was there, once', () async {
      var known = 0;
      final place = at('Backups/Jolokilo', onKnown: (_) async => known++);
      await place.list();
      expect(known, 0);
      await place.write(name, from);
      await place.list();
      expect(known, 1);
    });

    test('a folder that is gone is not made again', () async {
      for (final way in ['Jolokilo', 'Backups/Jolokilo']) {
        cloud.files.clear();
        await at(way).write(name, from);
        final place = at(way, isKnown: true);
        expect(await place.list(), hasLength(1));
        cloud.rename(way.split('/').first, 'Renamed');
        final before = {...cloud.files};
        await expectLater(place.list(), fails(PlaceProblem.missing));
        await expectLater(
          place.write('x$name', from),
          fails(PlaceProblem.missing),
        );
        expect(cloud.files, before);
      }
    });

    test('a file on the way is not touched', () async {
      cloud.files['Backups'] = CloudFile([1], DateTime.now());
      for (final way in ['Backups/Jolokilo', 'Backups/a/Jolokilo']) {
        await expectLater(
          at(way).write(name, from),
          fails(PlaceProblem.noFolder),
        );
      }
      expect(cloud.files.keys, ['Backups']);
    });

    test('a share without the right to write is told, and stays', () async {
      cloud.makeFolder('Family');
      cloud.rights['Family'] = FakeNextcloud.onlyReading;
      await expectLater(
        at('Family/Jolokilo').write(name, from),
        fails(PlaceProblem.readOnly),
      );
      expect(cloud.files.keys, ['Family']);
      // Also if the app could write there, but never rename or clean up: no
      // half a file is left behind each time.
      for (final rights in [
        FakeNextcloud.onlyReading,
        FakeNextcloud.onlyAdding,
      ]) {
        cloud.makeFolder('Family/Jolokilo');
        cloud.rights['Family'] = rights;
        await expectLater(
          at('Family/Jolokilo').write(name, from),
          fails(PlaceProblem.readOnly),
        );
        expect(cloud.files.keys, ['Family', 'Family/Jolokilo']);
        // To look is allowed: backups can be fetched from there.
        expect(await at('Family/Jolokilo').list(), isEmpty);
      }
      expect(cloud.log.where((it) => it.startsWith('PUT')), isEmpty);
    });

    test('a share without the right to write gets no empty folder', () async {
      cloud
        ..makeFolder('Family')
        ..makeFolder('Jolokilo');
      for (final rights in [
        FakeNextcloud.onlyReading,
        FakeNextcloud.onlyAdding,
        FakeNextcloud.withoutDeleting,
      ]) {
        cloud
          ..rights['Family'] = rights
          ..log.clear();
        for (final way in ['Family/Jolokilo', 'Family/a/Jolokilo']) {
          await expectLater(
            at(way).write(name, from),
            fails(PlaceProblem.readOnly),
          );
        }
        expect(cloud.files.keys, ['Family', 'Jolokilo']);
        expect(cloud.log.where((it) => it.startsWith('MKCOL')), isEmpty);
      }
      // A share with every right is as good as a folder of one's own.
      cloud.rights.clear();
      await at('Family/Jolokilo').write(name, from);
      expect(cloud.files, contains('Family/Jolokilo/$name'));
    });

    test('with other capitals it is the folder that is there', () async {
      cloud.makeFolder('Backups/Größe');
      String? used;
      final place = at(
        'backups/gRÖSSE/Jolokilo'.replaceFirst('SS', 'ß'),
        onKnown: (it) async => used = it,
      );
      expect(await place.list(), isEmpty);
      await place.write(name, from);
      expect(used, 'Backups/Größe/Jolokilo');
      expect(place.path, used);
      expect(cloud.files, contains('Backups/Größe/Jolokilo/$name'));
      expect(cloud.files, isNot(contains('backups')));
      expect(await place.list(), hasLength(1));
    });

    test('with other capitals in a folder with any name', () async {
      cloud.makeFolder('Über & 50% #1/%41/Backups');
      final place = at('Über & 50% #1/%41/backups/Jolokilo');
      await place.write(name, from);
      expect(place.path, 'Über & 50% #1/%41/Backups/Jolokilo');
    });

    test('with other capitals: of two it takes neither, and an exact name '
        'wins', () async {
      cloud
        ..makeFolder('Backups')
        ..makeFolder('BACKUPS');
      await at('backups/Jolokilo').write(name, from);
      expect(cloud.files, contains('backups/Jolokilo/$name'));
      await at('BACKUPS/Jolokilo').write(name, from);
      expect(cloud.files, contains('BACKUPS/Jolokilo/$name'));
      expect(cloud.files, isNot(contains('Backups/Jolokilo')));
    });

    test('a file with other capitals is not taken for a folder', () async {
      cloud.files['Backups'] = CloudFile([1], DateTime.now());
      await at('backups/Jolokilo').write(name, from);
      expect(cloud.files, contains('backups/Jolokilo/$name'));
      expect(cloud.files['Backups']!.bytes, [1]);
    });

    test('with other capitals: signs of a pattern are only themselves, and '
        'what lies deeper does not count', () async {
      cloud
        ..makeFolder('Back_ups 50% of <all> & more')
        ..makeFolder('BackXups 50 cheap of <all> & more')
        ..makeFolder('Deep/back_ups 50% of <all> & more');
      final place = at('back_ups 50% of <all> & more/Jolokilo');
      await place.write(name, from);
      expect(place.path, 'Back_ups 50% of <all> & more/Jolokilo');
      // The server told of no other name on this level.
      expect(cloud.searched, [
        'Deep/back_ups 50% of <all> & more',
        'Back_ups 50% of <all> & more',
      ]);
      expect(cloud.questions, hasLength(1));
      // Only deeper down there is one.
      await at('deep/BACK_UPS 50% OF <ALL> & MORE/Jolokilo').list();
      final typed = at('Cheap/Jolokilo');
      cloud.makeFolder('Deep/cheap');
      await typed.write(name, from);
      expect(typed.path, 'Cheap/Jolokilo');
    });

    test('what is asked: only the typed name, only for folders, and only where '
        'it is missing', () async {
      cloud.makeFolder('Family/Backups');
      await at('Family/backups/Jolokilo').write(name, from);
      final forName = cloud.questions.single;
      expect(forName, contains('<d:literal>backups</d:literal>'));
      expect(forName, contains('<d:is-collection/>'));
      expect(forName, contains('/Family</d:href>'));
      // Once it is there nothing is asked any more.
      cloud.questions.clear();
      await at('Family/Backups/Jolokilo').write('x$name', from);
      expect(cloud.questions, isEmpty);
    });

    test('for the usual folder nothing is asked', () async {
      cloud.makeFolder('jolokilo');
      await at('Jolokilo').list();
      await at('Jolokilo').write(name, from);
      expect(cloud.questions, isEmpty);
      expect(cloud.files, contains('Jolokilo/$name'));
    });

    test(
      'a server that can not search: the folder is as it was typed',
      () async {
        for (final fault in <Future<bool> Function(HttpRequest)>[
          always(501),
          always(403),
          always(207, body: '<html>Please sign in</html>'),
          (request) async {
            await cutOff(request);
            return true;
          },
        ]) {
          cloud.files.clear();
          cloud
            ..makeFolder('Backups')
            ..fault = (request) async =>
                request.method == 'SEARCH' && await fault(request);
          await at('backups/Jolokilo').write(name, from);
          expect(cloud.files, contains('backups/Jolokilo/$name'));
          expect(cloud.files, isNot(contains('Backups/Jolokilo')));
        }
      },
    );

    test('the folder around it has a new name: typing that finds it', () async {
      await at('Backups/Jolokilo').write(name, from);
      cloud.rename('Backups', 'Old');
      final place = at('Old/Jolokilo');
      expect((await place.list()).map((it) => it.name), [name]);
      expect(place.path, 'Old/Jolokilo');
    });

    test(
      'a typed folder that holds backups is only the one around ours',
      () async {
        // Collected by hand, also one of another phone.
        final mine = {
          for (var i = 1; i <= 21; i++)
            'Archive/jolokilo-2026-11-${'$i'.padLeft(2, '0')}-18.05-1a2b3c4d-$i'
                '.jolokilo': CloudFile([
              i,
            ], DateTime.utc(2026, 11, i)),
        };
        cloud
          ..makeFolder('Archive')
          ..files.addAll(mine);
        final place = at('Archive/Jolokilo');
        expect(await place.list(), isEmpty);
        await place.write(name, from);
        expect(place.path, 'Archive/Jolokilo');
        expect(cloud.files, contains('Archive/Jolokilo/$name'));
        for (final MapEntry(:key, :value) in mine.entries) {
          expect(cloud.files[key], same(value));
        }
        expect(cloud.questions, isEmpty);
      },
    );

    test('in a folder of another name nothing is written or deleted', () async {
      cloud
        ..makeFolder('Archive')
        ..files['Archive/$name'] = CloudFile([1], DateTime.now());
      final place = at('Archive');
      expect(await place.list(), hasLength(1));
      await place.read(name, to);
      await expectLater(
        place.write('x$name', from),
        fails(PlaceProblem.noFolder),
      );
      await expectLater(place.delete(name), fails(PlaceProblem.noFolder));
      expect(cloud.files.keys, ['Archive', 'Archive/$name']);
    });

    test('a file with the typed name is told as one', () async {
      cloud.files['Notes'] = CloudFile([1], DateTime.now());
      for (final way in ['Notes/Jolokilo', 'Notes/a/Jolokilo']) {
        await expectLater(at(way).list(), fails(PlaceProblem.noFolder));
        await expectLater(
          at(way).write(name, from),
          fails(PlaceProblem.noFolder),
        );
      }
      expect(cloud.files.keys, ['Notes']);
    });

    test('a server that names a folder that is gone', () async {
      cloud.makeFolder('Backups');
      // Its search still knows it, and the rest does not.
      final answer = cloud
          .multistatus(['Backups'])
          .replaceAll('/Backups/', '/BACKUPS/');
      cloud.fault = (request) async =>
          request.method == 'SEARCH' &&
          await always(207, body: answer)(request);
      await at('backups/Jolokilo').write(name, from);
      expect(cloud.files, contains('backups/Jolokilo/$name'));
    });

    test('a name that the server refuses is told', () async {
      await expectLater(
        at('.htaccess/Jolokilo').write(name, from),
        fails(PlaceProblem.noFolder),
      );
    });
  });
}
