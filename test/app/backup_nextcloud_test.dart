// SPDX-FileCopyrightText: 2027 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

/// The backup into somebody's own Nextcloud: with a real database, real backups
/// and a server on this computer that answers like one.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/app/backup_job.dart';
import 'package:jolokilo/app/services.dart';
import 'package:jolokilo/data/backup/backups.dart';
import 'package:jolokilo/data/tables.dart';
import 'package:jolokilo/domain/model/moment.dart';
import 'package:jolokilo/domain/model/records.dart';
import 'package:jolokilo/platform/backup/backup_folder.dart';
import 'package:jolokilo/platform/backup/nextcloud_access.dart';
import 'package:jolokilo/platform/backup/nextcloud_sign_in.dart';
import 'package:jolokilo/platform/backup/phone_browser.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../data/backup/support.dart' show FolderKeyStore;
import '../platform/backup/fake_nextcloud.dart';
import '../support/backup.dart';
import '../support/services.dart';

/// The user behind it agrees at once, unless [onOpen] is something else.
final class BrowserOfTest implements PhoneBrowser {
  BrowserOfTest(this.onOpen);

  Future<bool> Function(Uri page) onOpen;
  final opened = <Uri>[];

  @override
  Future<bool> open(Uri page) {
    opened.add(page);
    return onOpen(page);
  }
}

void main() {
  late Directory certificates;
  late ThrowawayCertificate certificate;
  late FakeNextcloud cloud;
  late Directory folder;
  late Directory safe;
  late FolderKeyStore secrets;
  late FoldersOfTest folders;
  late BrowserOfTest browser;
  late NextcloudAccess access;
  final apps = <NextcloudAccess>[];
  late AppServices services;
  late BackupJob job;
  late DateTime clock;
  var ids = 0;

  Moment now() => Moment(clock, offsetMinutes: 60);

  /// What the app that runs now uses to reach the server.
  var clients = <HttpClient>[];
  var isGone = <bool>[false];

  /// Nothing of the app that runs now goes on in the background.
  void endsWithItsProcess() {
    isGone[0] = true;
    for (final it in clients) {
      it.close(force: true);
    }
  }

  /// As the app at its start: nothing is left but what is stored.
  Future<void> open({bool isSameApp = false, RestoreNote? after}) async {
    if (!isSameApp) {
      final mine = clients = [];
      final gone = isGone = [false];
      HttpClient client() {
        final it = certificate.client();
        mine.add(it);
        if (gone.single) it.close(force: true);
        return it;
      }

      access = NextcloudAccess(
        store: secrets,
        browser: browser,
        newClient: client,
        signIn: NextcloudSignIn(
          newClient: client,
          askEvery: const Duration(milliseconds: 20),
          tryUserFor: const Duration(seconds: 1),
          now: () => clock,
        ),
      );
    }
    if (!isSameApp) apps.add(access);
    services = await servicesIn(
      folder,
      factory: databaseFactoryFfiNoIsolate,
      now: now,
      backupFolder: folders,
      nextcloud: access,
    );
    job = services.backup;
    await job.start(after: after);
  }

  Future<void> close() async {
    job.stop();
    await services.database.close();
  }

  Future<void> until(bool Function() condition, String what) async {
    for (var i = 0; i < 5000 && !condition(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 2));
    }
    expect(condition(), isTrue, reason: what);
  }

  /// Until nothing goes on any more.
  Future<void> settle() async {
    var quiet = 0;
    for (var i = 0; i < 5000 && quiet < 25; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 2));
      quiet = job.isRunning ? 0 : quiet + 1;
    }
    expect(job.isRunning, isFalse);
  }

  Future<void> workout() => services.database.write(
    (writer) => writer.add(
      Workouts.table,
      Workout(
        id: 'w${ids++}',
        planId: null,
        folderId: null,
        planName: 'Push',
        folderName: null,
        started: now(),
        ended: now(),
      ),
    ),
  );

  List<String> inCloud() => [
    for (final it in cloud.files.keys)
      if (it.startsWith('Jolokilo/')) it.substring('Jolokilo/'.length),
  ];

  Future<void> turnOn() async {
    expect(await job.signInToNextcloud(cloud.address, turnOn: true), isNull);
    await settle();
    expect((job.isOn, job.place), (true, BackupPlaceKind.nextcloud));
    expect(job.failure, isNull);
  }

  Future<bool> away(HttpRequest request) async {
    await cutOff(request);
    return true;
  }

  Future<Object?> stored(String key) => services.database.read.setting(key);

  Future<List<BackupRun>> runs() =>
      services.database.read.all(BackupRuns.table, orderBy: 'rowid');

  setUpAll(() async {
    certificates = await Directory.systemTemp.createTemp('nextcloud-job');
    certificate = await ThrowawayCertificate.make(certificates);
  });
  tearDownAll(() => certificates.delete(recursive: true));

  setUp(() async {
    clock = DateTime.utc(2027, 1, 1, 17);
    cloud = await FakeNextcloud.start(certificate);
    folder = Directory.systemTemp.createTempSync('jolokilo');
    safe = Directory.systemTemp.createTempSync('jolokilo-safe');
    secrets = FolderKeyStore(safe);
    folders = FoldersOfTest();
    browser = BrowserOfTest((_) async => cloud.hasAgreed = true);
    await open();
  });
  tearDown(() async {
    await close();
    for (final it in apps) {
      await it.cancel();
    }
    apps.clear();
    await cloud.close();
    folder.deleteSync(recursive: true);
    safe.deleteSync(recursive: true);
  });

  test('signing in makes the first one, and then one after each workout; '
      'nothing secret is in the database', () async {
    await turnOn();
    expect((job.count, inCloud().length), (1, 1));
    expect(access.server, 'localhost:${cloud.port}');
    expect(access.loginName, FakeNextcloud.loginName);
    expect(browser.opened.single.path, '/login/v2/flow/abc');
    await workout();
    await settle();
    expect((job.count, job.isWaiting), (2, false));
    expect((await runs()).map((it) => (it.place, it.failure)), [
      ('nextcloud', null),
      ('nextcloud', null),
    ]);
    expect(await stored(BackupJob.setting), containsPair('place', 'nextcloud'));
    expect(folders.choices, 0);

    final all = [
      for (final it in folder.listSync(recursive: true).whereType<File>())
        latin1.decode(it.readAsBytesSync()),
      for (final it in cloud.files.values)
        if (!it.isFolder) latin1.decode(it.bytes!),
    ];
    expect(all, hasLength(greaterThan(2)));
    for (final secret in [
      FakeNextcloud.password,
      FakeNextcloud.token,
      FakeNextcloud.loginName,
      'localhost',
    ]) {
      expect(all.where((it) => it.contains(secret)), isEmpty, reason: secret);
    }
    // The next start needs no sign-in.
    await close();
    await open();
    await workout();
    await settle();
    expect((inCloud().length, browser.opened.length), (3, 1));
  });

  test('ten stay, and from then on each costs one file to read', () async {
    await turnOn();
    for (var i = 2; i <= 14; i++) {
      clock = clock.add(const Duration(days: 1));
      await workout();
      cloud.bytesFetched = 0;
      await settle();
      expect(inCloud(), hasLength(i > 10 ? 10 : i));
      final newest = cloud.files['Jolokilo/${inCloud().last}']!;
      expect(cloud.bytesFetched, newest.bytes!.length, reason: 'backup $i');
      // That is also so after a start.
      if (i == 11) {
        await close();
        await open();
      }
    }
    expect(job.failure, isNull);
  });

  test('with several passwords the same ones stay as in a folder', () async {
    Future<List<int>> sizes(int Function() count) async {
      final counts = <int>[];
      Future<void> some(int times) async {
        for (var i = 0; i < times; i++) {
          clock = clock.add(const Duration(days: 1));
          await workout();
          await settle();
          counts.add(count());
        }
      }

      await some(2);
      await job.setPassword('three green lamps');
      await settle();
      await some(3);
      await job.setPassword('two red doors over there');
      await settle();
      await some(13);
      expect(job.failure, isNull);
      return counts;
    }

    expect(await job.choose(turnOn: true), FolderChoice.chosen);
    await settle();
    final inFolder = await sizes(() => folders.first.files.length);
    await close();
    folder.deleteSync(recursive: true);
    folder = Directory.systemTemp.createTempSync('jolokilo');
    folders = FoldersOfTest();
    await open();
    await turnOn();
    expect(await sizes(() => inCloud().length), inFolder);
    expect(inFolder.last, 10);
    expect(inFolder.reduce((a, b) => a > b ? a : b), greaterThan(10));
  });

  test('a file whose size is another one is read again, and a spoiled one is '
      'not one of the ten', () async {
    await turnOn();
    for (var i = 2; i <= 10; i++) {
      clock = clock.add(const Duration(days: 1));
      await workout();
      await settle();
    }
    final names = inCloud();
    final spoiled = 'Jolokilo/${names[5]}';
    cloud.files[spoiled] = CloudFile([1, 2, 3], DateTime.now());
    for (var i = 11; i <= 13; i++) {
      clock = clock.add(const Duration(days: 1));
      await workout();
      cloud.bytesFetched = 0;
      await settle();
      final newest = cloud.files['Jolokilo/${inCloud().last}']!.bytes!.length;
      // Three bytes of the spoiled one, and only once.
      expect(cloud.bytesFetched - newest, i == 11 ? 3 : 0);
    }
    // Ten good ones, and the spoiled one stays.
    expect(inCloud(), hasLength(11));
    expect(cloud.files, contains(spoiled));
    final found = await job.backups!.list(job.files);
    expect(found.where((it) => it.state == BackupState.good), hasLength(10));
  });

  test('without a network it waits quietly, and goes on when the app comes to '
      'the front, after an hour, or at the next start', () async {
    await turnOn();
    cloud.fault = away;
    await workout();
    await settle();
    expect((job.isOffline, job.isWaiting), (true, true));
    expect(job.failure, BackupFailure.placeOffline);
    expect(job.daysWithout, isNull);
    expect((await runs()).last.failure, 'place_offline');

    // Not at once again, and however often it fails, it is stored once.
    var asked = cloud.log.length;
    await job.comeBack();
    await settle();
    expect(cloud.log, hasLength(asked));
    for (var i = 0; i < 3; i++) {
      clock = clock.add(const Duration(minutes: 2));
      await job.comeBack();
      await settle();
      expect(cloud.log.length, greaterThan(asked));
      asked = cloud.log.length;
    }
    expect(await runs(), hasLength(2));
    clock = clock.add(const Duration(minutes: 61));
    await job.look();
    await settle();
    expect(cloud.log.length, greaterThan(asked));

    cloud.fault = null;
    clock = clock.add(const Duration(minutes: 2));
    await job.comeBack();
    await settle();
    expect((job.failure, job.isWaiting, inCloud().length), (null, false, 2));

    cloud.fault = away;
    await workout();
    await settle();
    expect(job.isOffline, isTrue);
    await close();
    cloud.fault = null;
    await open();
    await settle();
    expect((job.failure, inCloud().length), (null, 3));
  });

  test('a week without a network: the same line as always', () async {
    await turnOn();
    cloud.fault = away;
    await workout();
    await settle();
    clock = clock.add(const Duration(days: 8));
    await job.look();
    await settle();
    expect(job.daysWithout, 8);
    cloud.fault = null;
    clock = clock.add(const Duration(minutes: 2));
    await job.comeBack();
    await settle();
    expect(job.daysWithout, isNull);
  });

  test('a password that was taken back is told apart; signing in again goes '
      'on there', () async {
    await turnOn();
    cloud.isPasswordValid = false;
    await workout();
    await settle();
    expect((job.failure, job.isOffline), (BackupFailure.placeGone, false));
    cloud.forgetSignIn();
    expect(await job.signInToNextcloud(cloud.address), isNull);
    await settle();
    expect((job.isOn, job.failure, job.isWaiting), (true, null, false));
    expect(inCloud(), hasLength(2));
  });

  test('"Allow filesystem access" is off: told apart', () async {
    await turnOn();
    cloud.fault = (request) async =>
        request.uri.path.contains('/remote.php/') && await always(403)(request);
    await workout();
    await settle();
    expect(job.failure, BackupFailure.placeRefused);
    await expectLater(
      job.backups!.prepare(job.files, 'x'),
      throwsA(
        isA<RestoreProblem>().having(
          (it) => it.kind,
          'kind',
          RestoreProblemKind.placeRefused,
        ),
      ),
    );
  });

  test('the phone lost what opens the sign-in: sign in again', () async {
    await turnOn();
    await close();
    secrets.lose();
    await open();
    expect((access.isLost, access.isSignedIn, job.isOn), (true, false, true));
    await workout();
    await settle();
    expect(job.failure, BackupFailure.placeGone);
    cloud.forgetSignIn();
    expect(await job.signInToNextcloud(cloud.address), isNull);
    await settle();
    expect((access.isLost, job.failure, inCloud().length), (false, null, 2));
  });

  test('from the folder to the Nextcloud and back: a backup there at once, the '
      'old files stay, and the right goes', () async {
    expect(await job.choose(turnOn: true), FolderChoice.chosen);
    await settle();
    expect(folders.first.files, hasLength(1));

    await turnOn();
    await until(() => folders.picked == null, 'the folder is given back');
    expect((inCloud().length, folders.first.files.length), (1, 1));
    expect(job.folderName, isNull);
    await workout();
    await settle();
    expect((inCloud().length, folders.first.files.length), (2, 1));

    expect(await job.choose(), FolderChoice.chosen);
    await settle();
    await until(() => !cloud.isPasswordValid, 'the password is given back');
    expect((job.place, job.failure), (BackupPlaceKind.folder, null));
    expect((inCloud().length, folders.first.files.length), (2, 2));
    await until(() => secrets.file.existsSync() == false, 'nothing is kept');
    expect((access.isSignedIn, access.passwordMayRemain), (false, false));
    expect(await stored(BackupJob.setting), isNot(contains('place')));
    await close();
    await open();
    await workout();
    await settle();
    expect((inCloud().length, folders.first.files.length), (2, 3));
  });

  test('Android ends the app behind the window for a folder: it moves there '
      'only if one was picked', () async {
    await turnOn();
    for (final picks in [false, true]) {
      folders.whileOpen = () {
        if (picks) folders.picked = 'Gym copies';
        return Completer<void>().future;
      };
      unawaited(job.choose());
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await close();
      folders.whileOpen = null;
      await open();
      await settle();
      expect((job.isOn, job.failure), (true, null));
      expect(
        job.place,
        picks ? BackupPlaceKind.folder : BackupPlaceKind.nextcloud,
      );
    }
    expect(folders.first.files, hasLength(1));
    await until(() => !cloud.isPasswordValid, 'the password is given back');
  });

  test('the network goes right after the yes: it goes on when the app comes '
      'back', () async {
    cloud.fault = (request) async =>
        request.uri.path.contains('/ocs/') && await away(request);
    expect(
      await job.signInToNextcloud(cloud.address, turnOn: true),
      SignInProblem.offline,
    );
    expect((access.isWaiting, job.isOn), (true, false));
    cloud.fault = null;
    await job.comeBack();
    await until(() => job.isOn, 'on');
    await settle();
    expect((job.failure, inCloud().length), (null, 1));
  });

  test('moved while one is on its way: that one may end, and the new place '
      'has the last word', () async {
    await turnOn();
    final go = Completer<void>();
    cloud.fault = (request) async {
      if (request.method == 'PUT') await go.future;
      return false;
    };
    await workout();
    await until(() => cloud.log.last.startsWith('PUT'), 'it is on its way');
    expect(await job.choose(), FolderChoice.chosen);
    expect(cloud.isPasswordValid, isTrue);
    go.complete();
    await settle();
    await until(() => !cloud.isPasswordValid, 'the password is given back');
    expect((inCloud().length, folders.first.files.length), (2, 1));
    expect((job.failure, job.isWaiting), (null, false));
  });

  test('turned off: the files stay, the password goes; without a network it '
      'goes all the same, and that is said', () async {
    await turnOn();
    await job.turnOff();
    expect((job.isOn, cloud.isPasswordValid), (false, false));
    expect(access.passwordMayRemain, isFalse);
    expect(inCloud(), hasLength(1));

    cloud.forgetSignIn();
    await turnOn();
    cloud.fault = away;
    await job.turnOff();
    expect((access.isSignedIn, access.passwordMayRemain), (false, true));
    expect(secrets.file.existsSync(), isFalse);
    expect(await stored(BackupJob.setting), isNull);
  });

  test('the app ends while it gives the password back: the next start does '
      'it', () async {
    await turnOn();
    final never = Completer<void>();
    cloud.fault = (request) async {
      if (request.method == 'DELETE') await never.future;
      return false;
    };
    final off = job.turnOff();
    await until(() => cloud.log.last.startsWith('DELETE'), 'it asks');
    await close();
    cloud.fault = null;
    await open();
    await until(() => !cloud.isPasswordValid, 'given back');
    await until(() => !secrets.file.existsSync(), 'forgotten');
    expect((job.isOn, access.isSignedIn), (false, false));
    never.complete();
    await off;
  });

  group('the app ends behind the browser:', () {
    test('the next start goes on and turns the backup on', () async {
      browser.onOpen = (_) async => true;
      unawaited(job.signInToNextcloud(cloud.address, turnOn: true));
      await until(() => cloud.log.any((it) => it.contains('poll')), 'it asks');
      expect((access.isWaiting, job.isOn), (true, false));
      await close();
      // The process is gone. Here the old object would take the one answer, so
      // it hears nothing from now on.
      endsWithItsProcess();
      await open();
      expect((access.isWaiting, job.isOn), (true, false));
      expect(access.server, 'localhost:${cloud.port}');
      cloud.hasAgreed = true;
      await until(() => job.isOn, 'on');
      await settle();
      expect((job.place, inCloud().length), (BackupPlaceKind.nextcloud, 1));
      expect(access.turnsOn, isFalse);
    });

    test('20 minutes later it is over, and nothing is left', () async {
      browser.onOpen = (_) async => true;
      final pending = await NextcloudSignIn(
        newClient: certificate.client,
        now: () => clock,
      ).start(cloud.address);
      await close();
      secrets.file.writeAsStringSync(
        jsonEncode({'pending': pending.toJson(), 'turns_on': true}),
      );
      clock = clock.add(const Duration(minutes: 21));
      await open();
      await until(() => !access.isWaiting, 'over');
      expect((access.problem, job.isOn), (SignInProblem.expired, false));
      expect(secrets.file.existsSync(), isFalse);
    });

    test('signed in, but the app ended before the backup was on', () async {
      await close();
      cloud.hasAgreed = true;
      secrets.file.writeAsStringSync(
        jsonEncode({
          'account': NextcloudAccount(
            server: Uri.parse(cloud.address),
            loginName: FakeNextcloud.loginName,
            userId: cloud.user,
            appPassword: FakeNextcloud.password,
          ).toJson(),
          'turns_on': true,
        }),
      );
      await open();
      await until(() => job.isOn, 'on');
      await settle();
      expect((inCloud().length, access.turnsOn), (1, false));
    });
  });

  group('signing in fails:', () {
    test('no browser, or the phone keeps nothing', () async {
      browser.onOpen = (_) async => false;
      expect(
        await job.signInToNextcloud(cloud.address, turnOn: true),
        SignInProblem.noBrowser,
      );
      expect((access.isWaiting, job.isOn), (false, false));
      expect(access.problem, SignInProblem.noBrowser);
      secrets.refuses = true;
      expect(
        await job.signInToNextcloud(cloud.address, turnOn: true),
        SignInProblem.notKept,
      );
      expect(browser.opened, hasLength(1));
      secrets.refuses = false;
      // Only the answer can't be kept: then the password is given back.
      browser.onOpen = (_) async {
        secrets.refuses = true;
        return cloud.hasAgreed = true;
      };
      expect(
        await job.signInToNextcloud(cloud.address, turnOn: true),
        SignInProblem.notKept,
      );
      await until(() => !cloud.isPasswordValid, 'given back');
      expect((access.isSignedIn, access.isWaiting), (false, false));
      expect(job.isOn, isFalse);
      secrets.refuses = false;
    });

    test(
      'cancelled, or another one takes over: what was there stays',
      () async {
        await turnOn();
        // A second yes to the same server, while the first password works.
        cloud.fault = (request) async {
          if (!request.uri.path.contains('/login/')) return false;
          if (request.uri.path.endsWith('/poll')) return always(404)(request);
          return always(
            200,
            body: jsonEncode({
              'poll': {
                'token': 'another ${cloud.log.length}',
                'endpoint': '${cloud.address}/login/v2/poll',
              },
              'login': '${cloud.address}/login/v2/flow/abc',
            }),
          )(request);
        };
        browser.onOpen = (_) async => true;
        final first = job.signInToNextcloud(cloud.address);
        await until(() => access.isWaiting, 'the first');
        final second = job.signInToNextcloud(cloud.address);
        expect(await first, SignInProblem.cancelled);
        await until(() => access.isWaiting, 'the second');
        await access.cancel();
        expect(await second, SignInProblem.cancelled);
        expect((access.isSignedIn, access.isWaiting), (true, false));
        expect(access.problem, isNull);
        await workout();
        await settle();
        expect((job.failure, inCloud().length), (null, 2));
      },
    );
  });

  test('locked with a password, and back on an empty phone, without turning '
      'the backup on', () async {
    await workout();
    await turnOn();
    await job.setPassword('three green lamps');
    await settle();
    expect((job.failure, inCloud().length), (null, 2));
    await close();

    // A new phone: nothing is there, and it gets a password of its own.
    final oldFolder = folder;
    final oldSafe = safe;
    folder = Directory.systemTemp.createTempSync('jolokilo');
    safe = Directory.systemTemp.createTempSync('jolokilo-safe');
    secrets = FolderKeyStore(safe);
    oldFolder.deleteSync(recursive: true);
    oldSafe.deleteSync(recursive: true);
    cloud.forgetSignIn();
    await open();
    expect(await job.hasPlace(), isFalse);
    expect(await job.signInToNextcloud(cloud.address), isNull);
    expect((job.isOn, job.place), (false, BackupPlaceKind.nextcloud));
    expect(await job.hasPlace(), isTrue);
    final backups = job.backups!;
    final found = await backups.list(job.files);
    expect(found.map((it) => it.state), [BackupState.locked, BackupState.good]);
    await expectLater(
      backups.prepare(job.files, found.first.name),
      throwsA(
        isA<RestoreProblem>().having(
          (it) => it.kind,
          'kind',
          RestoreProblemKind.passwordNeeded,
        ),
      ),
    );
    final ready = await backups.prepare(
      job.files,
      found.first.name,
      password: await backups.preparePassword('three green lamps'),
    );
    job.stop();
    await backups.restore(ready);
    await open(
      isSameApp: true,
      after: RestoreNote(
        made: ready.made,
        plans: ready.plans,
        workouts: ready.workouts,
        isFromFolder: true,
        place: BackupPlaceKind.nextcloud,
      ),
    );
    await settle();
    expect(await services.database.read.all(Workouts.table), hasLength(1));
    expect((job.isOn, inCloud().length), (false, 2));
    expect(access.isSignedIn, isTrue);

    // "Keep backing up here".
    await job.turnOnHere();
    await settle();
    expect((job.place, job.isOn), (BackupPlaceKind.nextcloud, true));
    expect((job.failure, inCloud().length), (null, 3));
  });

  test('a backup from the Nextcloud while the folder is in use: that stays, '
      'and it does not count as being in the folder', () async {
    await turnOn();
    await job.turnOff();
    cloud.forgetSignIn();
    expect(await job.choose(turnOn: true), FolderChoice.chosen);
    await settle();
    expect(await job.signInToNextcloud(cloud.address), isNull);
    expect((job.place, job.isOn), (BackupPlaceKind.folder, true));
    final backups = job.backups!;
    final name = (await backups.list(access.place)).single.name;
    final ready = await backups.prepare(access.place, name);
    job.stop();
    await backups.restore(ready);
    await open(
      isSameApp: true,
      after: RestoreNote(
        made: ready.made,
        plans: 0,
        workouts: 0,
        isFromFolder: true,
        place: BackupPlaceKind.nextcloud,
      ),
    );
    await settle();
    await until(() => !cloud.isPasswordValid, 'the sign-in is given back');
    expect((job.place, job.failure), (BackupPlaceKind.folder, null));
  });

  test('an older state took the place of a lost one: the app asks, and goes on '
      'there', () async {
    await turnOn();
    await services.database.write((writer) async {
      await writer.setSetting(BackupJob.setting, {'on': false, 'ask': true});
      await writer.setSetting(Backups.seriesSetting, null);
    });
    await close();
    await open();
    await settle();
    expect((job.asks, job.place), (true, BackupPlaceKind.nextcloud));
    await job.turnOnHere();
    await settle();
    expect((job.isOn, job.failure, inCloud().length), (true, null, 2));
  });

  test('what is stored about the sign-in can be anything', () async {
    await turnOn();
    for (final text in ['', 'x', '[]', '{"account":1}', '{"leaving":[1]}']) {
      await close();
      secrets.file.writeAsStringSync(text);
      await open();
      await settle();
      expect((access.isSignedIn, access.isLost), (false, true), reason: text);
      expect((job.isOn, job.isRead), (true, true));
    }
    await close();
    secrets.file.writeAsStringSync('{"pending":{"login":"https://x.example"}}');
    await open();
    expect((access.isWaiting, access.isLost), (false, false));
  });
}
