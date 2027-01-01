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

  /// Another server.
  late FakeNextcloud other;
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

  List<String> at(FakeNextcloud server) => [
    for (final it in server.files.keys)
      if (it.startsWith('Jolokilo/')) it.substring('Jolokilo/'.length),
  ];
  List<String> inCloud() => at(cloud);

  /// One workout on each.
  Future<void> days(int count) async {
    for (var i = 0; i < count; i++) {
      clock = clock.add(const Duration(days: 1));
      await workout();
      await settle();
    }
  }

  void agreesAt(FakeNextcloud server) =>
      browser.onOpen = (_) async => server.hasAgreed = true;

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
    other = await FakeNextcloud.start(certificate)
      ..forgetSignIn();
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
    await other.close();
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

  test('the folder is gone: a look at the page finds out, and stays quiet '
      'without a network', () async {
    await turnOn();
    cloud.fault = away;
    await job.countThem();
    await settle();
    expect((job.failure, job.count), (null, null));
    cloud
      ..fault = null
      ..rename('Jolokilo', 'Old');
    await job.countThem();
    await settle();
    expect(job.failure, BackupFailure.placeMissing);
    // It is stored: also the next start says it.
    expect((await runs()).last.failure, isNotNull);
    await close();
    await open();
    expect(job.failure, BackupFailure.placeMissing);
    // Looked at again, nothing new happens.
    await settle();
    final before = (await runs()).length;
    await job.countThem();
    await settle();
    expect((await runs()).length, before);
    expect(cloud.files, isNot(contains('Jolokilo')));
    // It is back.
    cloud.rename('Old', 'Jolokilo');
    await job.countThem();
    await settle();
    expect(job.failure, isNull);
    expect(inCloud(), hasLength(2));
  });

  group('uploads that arrived, but the app never heard of it:', () {
    /// One backup whose file is there. Then [isKilled], or else the connection
    /// is lost.
    Future<void> arrives({required bool isKilled}) async {
      final hasArrived = Completer<void>();
      final goOn = Completer<void>();
      // The app reads it back.
      cloud.fault = (request) async {
        if (request.method != 'GET' || hasArrived.isCompleted) return false;
        hasArrived.complete();
        if (isKilled) await goOn.future;
        await cutOff(request);
        return true;
      };
      clock = clock.add(const Duration(days: 1));
      final before = inCloud().toSet();
      await workout();
      await until(() => hasArrived.isCompleted, 'the upload');
      expect(inCloud().toSet().difference(before), hasLength(1));
      if (isKilled) {
        await close();
        endsWithItsProcess();
        goOn.complete();
        cloud.fault = null;
        await open();
      } else {
        await settle();
        expect(job.failure, isNotNull);
        cloud.fault = null;
      }
      await settle();
    }

    for (final isKilled in [true, false]) {
      test(
        '${isKilled ? 'the app was ended' : 'the connection was lost'}: '
        'they go as the others do, and what was copied by hand stays',
        () async {
          await turnOn();
          // Of this app, but from before this sign-in.
          await days(3);
          final copies = {
            for (final it in cloud.files.entries)
              if (!it.value.isFolder) it.key: it.value,
          };
          await job.turnOff();
          cloud.forgetSignIn();
          await turnOn();
          for (var i = 0; i < 14; i++) {
            await arrives(isKilled: isKilled);
            if (!isKilled) await days(1);
          }
          await days(2);
          expect(job.failure, isNull);
          for (final MapEntry(:key, :value) in copies.entries) {
            expect(cloud.files[key], same(value), reason: key);
          }
          expect(inCloud(), hasLength(copies.length + 10));
        },
      );
    }

    for (final isElsewhere in [true, false]) {
      test(
        'not any more after ${isElsewhere ? 'another folder' : 'a new '
                  'sign-in'}',
        () async {
          await turnOn();
          // Only this one is not noted, and it is the last there.
          await arrives(isKilled: false);
          final first = inCloud();
          expect(first, hasLength(2));
          if (isElsewhere) {
            await job.useFolderThere('Other/Jolokilo');
            await settle();
            await days(1);
            // The user copies all of them there, and comes back later.
            for (final it in first) {
              cloud.files['Other/Jolokilo/$it'] = cloud.files['Jolokilo/$it']!;
            }
            await days(12);
            expect(cloud.files, contains('Other/Jolokilo/${first.last}'));
            await job.useFolderThere('Jolokilo');
          } else {
            await job.turnOff();
            cloud.forgetSignIn();
            await turnOn();
          }
          await settle();
          await days(13);
          expect(job.failure, isNull);
          expect(inCloud(), containsAll(first));
          expect(inCloud(), hasLength(12));
        },
      );
    }
  });

  group('backups that the user has collected by hand:', () {
    late Map<String, CloudFile> collection;

    /// Backups of this very app, each copied before the app deleted it.
    Future<void> collect(String folder) async {
      await turnOn();
      collection = {};
      if (!cloud.files.containsKey(folder)) cloud.makeFolder(folder);
      for (var i = 0; i < 21; i++) {
        for (final it in inCloud()) {
          collection['$folder/$it'] ??= cloud.files['Jolokilo/$it']!;
        }
        if (collection.length < 21) await days(1);
      }
      expect(collection, hasLength(21));
      cloud.files.addAll(collection);
    }

    void allStay() {
      for (final MapEntry(:key, :value) in collection.entries) {
        expect(cloud.files[key], same(value), reason: key);
      }
    }

    List<String> others(String folder) => [
      for (final it in cloud.files.keys)
        if (it.startsWith('$folder/') &&
            !cloud.files[it]!.isFolder &&
            !collection.containsKey(it))
          it,
    ];

    test(
      'their folder typed: ours is a new one in it, also after a start',
      () async {
        await collect('Archive');
        await job.useFolderThere('Archive/Jolokilo');
        await settle();
        expect((job.failure, job.folderThere), (null, 'Archive/Jolokilo'));
        await days(6);
        await close();
        await open();
        await days(6);
        expect((job.failure, job.folderThere), (null, 'Archive/Jolokilo'));
        allStay();
        expect(others('Archive'), hasLength(10));
        expect(
          others('Archive').every((it) => it.startsWith('Archive/Jolokilo/')),
          isTrue,
        );
      },
    );

    for (final restores in [true, false]) {
      test('found there and ${restores ? 'got back' : 'only looked at'}, then '
          'the backup is turned on: also in a new one in it', () async {
        await collect('Archive');
        await job.turnOff();
        cloud.forgetSignIn();
        expect(await job.signInToNextcloud(cloud.address), isNull);
        await access.lookInto('Archive');
        // The page says it before.
        expect(access.placeFolder, 'Archive');
        expect(job.folderThere, 'Archive/Jolokilo');
        final backups = job.backups!;
        final found = await backups.list(job.files);
        expect(found, hasLength(21));
        if (restores) {
          final ready = await backups.prepare(job.files, found.first.name);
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
          expect(job.folderThere, 'Archive/Jolokilo');
        }
        await job.turnOnHere();
        await settle();
        expect((job.failure, job.folderThere), (null, 'Archive/Jolokilo'));
        await days(13);
        expect(job.failure, isNull);
        allStay();
        expect(others('Archive'), hasLength(10));
        expect(
          others('Archive').every((it) => it.startsWith('Archive/Jolokilo/')),
          isTrue,
        );
      });
    }

    test('one got back from there while the backup goes on in our folder: it '
        'stays in ours', () async {
      await collect('Archive');
      cloud.forgetSignIn();
      expect(await job.signInToNextcloud(cloud.address), isNull);
      await access.lookInto('Archive');
      final backups = job.backups!;
      final name = (await backups.list(access.place)).last.name;
      final ready = await backups.prepare(access.place, name);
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
      if (!job.isOn) await job.turnOnHere();
      await days(13);
      expect((job.failure, job.folderThere), (null, 'Jolokilo'));
      allStay();
      expect(others('Archive'), isEmpty);
    });

    for (final isNewSignIn in [false, true]) {
      test(
        'copied into our own folder${isNewSignIn ? ', and signed in again' : ''}: '
        'they stay, and of ours ten',
        () async {
          await collect('Jolokilo');
          final mine = {...collection};
          if (isNewSignIn) {
            await job.turnOff();
            cloud.forgetSignIn();
            await turnOn();
          }
          await days(13);
          expect(job.failure, isNull);
          final now = inCloud();
          final gone = mine.keys.where((it) => !cloud.files.containsKey(it));
          if (isNewSignIn) {
            expect(gone, isEmpty);
            expect(now, hasLength(31));
          } else {
            // Ten of them were really still the app's own files.
            expect(gone, hasLength(10));
            expect(now, hasLength(21));
          }
        },
      );
    }
  });

  test('a file is where the folder should be: told apart, and it goes on when '
      'the file is gone', () async {
    await turnOn();
    cloud.files['Notes'] = CloudFile([1], DateTime.now());
    await job.useFolderThere('Notes/Jolokilo');
    await settle();
    expect(job.failure, BackupFailure.placeNoFolder);
    final before = (await runs()).length;
    // Each visit of the page looks, and nothing has changed.
    for (var i = 0; i < 3; i++) {
      await job.countThem();
      await settle();
    }
    expect(job.failure, BackupFailure.placeNoFolder);
    expect((await runs()).length, before);
    cloud.files.remove('Notes');
    cloud.makeFolder('Notes');
    await job.countThem();
    await settle();
    expect(job.failure, isNull);
    expect(
      cloud.files.keys.where((it) => it.startsWith('Notes/Jolokilo/')),
      hasLength(1),
    );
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
    // Nobody knows whether this is the same one, so only to get a backup back
    // it is a visit.
    cloud.forgetSignIn();
    expect(await job.signInToNextcloud(cloud.address), isNull);
    await settle();
    expect((access.isVisiting, inCloud().length), (true, 1));
    // The old password is still valid somewhere, and nobody can read it.
    expect(access.remains, ['']);
    cloud.forgetSignIn();
    expect(await job.signInToNextcloud(cloud.address, turnOn: true), isNull);
    await settle();
    expect(access.remains, ['']);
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

    expect(await job.choose(turnOn: true), FolderChoice.chosen);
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
      unawaited(job.choose(turnOn: true));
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

  group('the network goes right after the yes, and the app ends: the password '
      'is kept,', () {
    int polls() => cloud.log.where((it) => it.endsWith('/poll')).length;

    Future<void> agreedAndEnded() async {
      cloud.fault = (request) async =>
          request.uri.path.contains('/ocs/') && await away(request);
      expect(
        await job.signInToNextcloud(cloud.address, turnOn: true),
        SignInProblem.offline,
      );
      expect(
        secrets.file.readAsStringSync(),
        contains('"app_password":"${FakeNextcloud.password}"'),
      );
      for (final file in folder.listSync(recursive: true).whereType<File>()) {
        expect(
          latin1.decode(file.readAsBytesSync()),
          isNot(contains(FakeNextcloud.password)),
        );
      }
      endsWithItsProcess();
      await close();
    }

    test('and the next start goes on with it, also days later', () async {
      await agreedAndEnded();
      final asked = polls();
      // Still no network.
      await open();
      await until(() => access.problem == SignInProblem.offline, 'offline');
      expect((access.isWaiting, job.isOn), (true, false));
      endsWithItsProcess();
      await close();
      cloud.fault = null;
      clock = clock.add(const Duration(days: 2));
      await open();
      await until(() => job.isOn, 'on');
      await settle();
      expect((job.failure, inCloud().length), (null, 1));
      expect((polls(), cloud.isPasswordValid), (asked, true));
      expect((access.isWaiting, access.remains.length), (false, 0));
      expect(secrets.file.readAsStringSync(), isNot(contains('"answer"')));
    });

    test('and given back if the user does not want it any more', () async {
      await agreedAndEnded();
      await open();
      cloud.fault = null;
      await access.cancel();
      await until(() => !cloud.isPasswordValid, 'given back');
      await until(() => !secrets.file.existsSync(), 'forgotten');
      expect((job.isOn, access.isSignedIn), (false, false));
      expect(access.remains, isEmpty);
    });

    test('and the server is named if it can not be given back', () async {
      await agreedAndEnded();
      await open();
      await access.cancel();
      await until(() => access.passwordMayRemain, 'it may remain');
      expect(access.remains, ['localhost:${cloud.port}']);
      expect(
        secrets.file.readAsStringSync(),
        isNot(contains(FakeNextcloud.password)),
      );
    });

    test('and given back if the server does not say who it is', () async {
      await agreedAndEnded();
      cloud.fault = (request) async =>
          request.uri.path.endsWith('/user') && await always(403)(request);
      await open();
      await until(() => access.problem == SignInProblem.failed, 'failed');
      await until(() => !cloud.isPasswordValid, 'given back');
      await until(() => !secrets.file.existsSync(), 'forgotten');
      expect((access.isWaiting, access.remains.length), (false, 0));
    });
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
    expect(await job.choose(turnOn: true), FolderChoice.chosen);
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
    expect(access.remains, ['localhost:${cloud.port}']);
    expect(secrets.file.readAsStringSync(), isNot(contains('password')));
    expect(await stored(BackupJob.setting), isNull);
    await access.dismissRemains(access.remains.single);
    expect(access.passwordMayRemain, isFalse);
    expect(secrets.file.existsSync(), isFalse);
  });

  test('revoked at the server, and signed in again: nothing says that a '
      'password may still work there', () async {
    await turnOn();
    cloud.isPasswordValid = false;
    await workout();
    await settle();
    expect(job.failure, BackupFailure.placeGone);
    // The old one is refused from now on, and the new one works.
    final gaveBack = Completer<void>();
    cloud.fault = (request) async {
      if (request.method != 'DELETE') return false;
      gaveBack.complete();
      return always(
        401,
        body: '{"ocs":{"meta":{"status":"failure","statuscode":997}}}',
      )(request);
    };
    cloud.forgetSignIn();
    await turnOn();
    await gaveBack.future;
    await settle();
    expect((access.passwordMayRemain, job.failure), (false, null));
  });

  for (final isInFolder in [false, true]) {
    test('the app ends right after "off" is stored: the next start gives up '
        'the ${isInFolder ? 'folder' : 'password'}', () async {
      if (isInFolder) {
        await job.choose(turnOn: true);
        await settle();
      } else {
        await turnOn();
      }
      final kept = secrets.file.existsSync()
          ? secrets.file.readAsStringSync()
          : null;
      await close();
      // Just as it is then: nothing has been asked to go yet.
      await open();
      await services.database.write(
        (writer) =>
            writer.setSetting(BackupJob.setting, {'on': false, 'leaves': true}),
      );
      await close();
      if (kept != null) expect(secrets.file.readAsStringSync(), kept);
      await open();
      await until(
        () => isInFolder ? folders.picked == null : !cloud.isPasswordValid,
        'given back',
      );
      await until(() => !access.isSignedIn, 'signed out');
      await settle();
      expect((job.isOn, job.asks), (false, false));
      expect(access.remains, isEmpty);
      for (var i = 0; await stored(BackupJob.setting) != null; i++) {
        expect(i, lessThan(1000));
        await Future<void>.delayed(const Duration(milliseconds: 2));
      }

      // Somebody who turns it on again meanwhile is not turned off by that.
      cloud.forgetSignIn();
      await turnOn();
      await close();
      await open();
      await settle();
      expect((job.isOn, access.isSignedIn), (true, true));
    });
  }

  test('the phone can not store that the password has to go: the next start '
      'tries again', () async {
    await turnOn();
    secrets.refuses = true;
    cloud.fault = away;
    await job.turnOff();
    expect(await stored(BackupJob.setting), containsPair('leaves', true));
    secrets.refuses = false;
    cloud.fault = null;
    await close();
    await open();
    await until(() => !cloud.isPasswordValid, 'given back');
    await until(() => !secrets.file.existsSync(), 'forgotten');
  });

  for (final isInFolder in [false, true]) {
    test('the phone could not store that the password has to go, and then the '
        'user ${isInFolder ? 'picks a folder' : 'begins a new sign-in'}: the '
        'next start does not undo that', () async {
      await turnOn();
      secrets.refuses = true;
      cloud.fault = away;
      await job.turnOff();
      expect(await stored(BackupJob.setting), containsPair('leaves', true));
      secrets.refuses = false;
      cloud
        ..fault = null
        ..forgetSignIn();
      if (isInFolder) {
        expect(await job.choose(), FolderChoice.chosen);
      } else {
        browser.onOpen = (_) async => true;
        job.signInToNextcloud(cloud.address, turnOn: true).ignore();
        await until(() => browser.opened.length == 2, 'the browser');
      }
      for (var i = 0; await stored(BackupJob.setting) != null; i++) {
        expect(i, lessThan(1000), reason: 'nothing is left to leave');
        await Future<void>.delayed(const Duration(milliseconds: 2));
      }
      endsWithItsProcess();
      await close();
      await open();
      await settle();
      if (isInFolder) {
        expect(folders.picked, isNotNull);
        expect(access.isSignedIn, isFalse);
      } else {
        expect(access.isWaiting, isTrue);
        cloud.hasAgreed = true;
        await until(() => job.isOn, 'on');
        await settle();
        expect((job.failure, cloud.isPasswordValid), (null, true));
      }
      // The old one could not be given back then.
      expect(access.remains, ['localhost:${cloud.port}']);
    });
  }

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
      expect((access.server, access.turnsOn), (null, true));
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
        jsonEncode({
          'pending': {...pending.toJson(), 'turns_on': true},
        }),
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
          'visit': {
            ...NextcloudAccount(
              server: Uri.parse(cloud.address),
              loginName: FakeNextcloud.loginName,
              userId: cloud.user,
              appPassword: FakeNextcloud.password,
            ).toJson(),
            'turns_on': true,
          },
        }),
      );
      await open();
      await until(() => job.isOn, 'on');
      await settle();
      expect((inCloud().length, access.wantsBackup), (1, false));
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

  group('a sign-in only to get a backup back:', () {
    test('the backup at another Nextcloud does not notice', () async {
      await turnOn();
      other.files['Jolokilo'] = CloudFile.folder(DateTime.now());
      other.files['Jolokilo/hello.txt'] = CloudFile([1], DateTime.now());
      final before = at(other);
      agreesAt(other);
      expect(await job.signInToNextcloud(other.address), isNull);
      await settle();
      expect((job.isOn, job.place), (true, BackupPlaceKind.nextcloud));
      expect((access.isVisiting, access.wantsBackup), (true, false));
      expect(access.server, 'localhost:${cloud.port}');
      expect(access.placeServer, 'localhost:${other.port}');
      expect((await access.place.list()).single.name, 'hello.txt');
      expect(await job.files.list(), hasLength(1));

      await workout();
      await settle();
      expect((inCloud().length, job.failure), (2, null));
      expect(at(other), before);

      await job.endVisit();
      await until(() => !other.isPasswordValid, 'the visit is over');
      expect((access.isVisiting, cloud.isPasswordValid), (false, true));
      expect(access.placeServer, access.server);
      await workout();
      await settle();
      expect((inCloud().length, job.failure), (3, null));
    });

    test('left over when the app ended: the next start gives it back, and what '
        'came from there does not count as being in the backup', () async {
      await turnOn();
      agreesAt(other);
      expect(await job.signInToNextcloud(other.address), isNull);
      await settle();
      job.stop();
      await services.database.close();
      await open(
        after: RestoreNote(
          made: now(),
          plans: 0,
          workouts: 0,
          isFromFolder: true,
          place: BackupPlaceKind.nextcloud,
        ),
      );
      await until(() => !other.isPasswordValid, 'given back');
      await settle();
      expect((access.isVisiting, cloud.isPasswordValid), (false, true));
      expect((job.failure, at(other).length), (null, 0));
      // A workout that only the other one has would be missing here otherwise.
      await services.database.write((writer) async {
        final stored = await writer.setting(BackupJob.setting);
        await writer.setSetting(BackupJob.setting, {
          ...stored! as Map<String, Object?>,
          'covers': 'something else',
        });
      });
      await close();
      final had = inCloud().length;
      await open(
        after: RestoreNote(
          made: now(),
          plans: 0,
          workouts: 0,
          isFromFolder: true,
          place: BackupPlaceKind.nextcloud,
        ),
      );
      await settle();
      expect(inCloud(), hasLength(had + 1));
    });

    test('a folder picked for that does not move the backup', () async {
      await turnOn();
      expect(await job.choose(), FolderChoice.chosen);
      await settle();
      expect((job.isOn, job.place), (true, BackupPlaceKind.nextcloud));
      expect(folders.picked, isNull);
      expect((folders.visit.picked, job.count), ('Gym copies', 1));
      expect(job.folderToLook, folders.visit);
      await workout();
      await settle();
      expect((inCloud().length, folders.first.files.length), (2, 0));
      expect((access.isSignedIn, cloud.isPasswordValid), (true, true));
      await job.endVisit();
      expect((folders.visit.picked, job.folderName), (null, null));

      // If the app ends before that, the next start does it.
      expect(await job.choose(), FolderChoice.chosen);
      await close();
      await open();
      await until(() => folders.visit.picked == null, 'given back');
      expect((job.isOn, job.place), (true, BackupPlaceKind.nextcloud));

      // Nor do two of them stay: nobody could tell where a backup is from.
      expect(await job.choose(), FolderChoice.chosen);
      agreesAt(other);
      expect(await job.signInToNextcloud(other.address), isNull);
      expect((folders.visit.picked, access.isVisiting), (null, true));
      expect(await job.choose(), FolderChoice.chosen);
      await until(() => !other.isPasswordValid, 'the visit is over');
      expect(folders.visit.picked, isNotNull);
      await access.finishLeaving();
    });

    test('the sign-in of the backup is lost meanwhile: the other server is not '
        'taken for its place', () async {
      await turnOn();
      expect(job.serverName, 'localhost:${cloud.port}');
      await close();
      secrets.file.deleteSync();
      await open();
      agreesAt(other);
      expect(await job.signInToNextcloud(other.address), isNull);
      await settle();
      expect((job.isOn, job.place), (true, BackupPlaceKind.nextcloud));
      expect(
        (access.server, access.loginName, job.serverName),
        (null, null, null),
      );
      expect(access.placeServer, 'localhost:${other.port}');
      // While it is off, that is the only place there is.
      await job.turnOff();
      other.forgetSignIn();
      expect(await job.signInToNextcloud(other.address), isNull);
      expect(job.serverName, 'localhost:${other.port}');
    });

    test('while the backup is off the place stays known', () async {
      agreesAt(other);
      expect(await job.signInToNextcloud(other.address), isNull);
      await job.endVisit();
      expect(access.isVisiting, isTrue);
      await job.turnOnHere();
      await settle();
      expect((job.failure, at(other).length), (null, 1));
      expect((access.isVisiting, access.wantsBackup), (false, false));
    });
  });

  for (final isInFolder in [false, true]) {
    test('a sign-in that waits wants the backup at its own server, not at one '
        'that was there before, ${isInFolder ? 'on' : 'off'}', () async {
      if (isInFolder) {
        await job.choose(turnOn: true);
        await settle();
      }
      expect(await job.signInToNextcloud(cloud.address), isNull);
      browser.onOpen = (_) async => true;
      unawaited(job.signInToNextcloud(other.address, turnOn: true));
      await until(() => other.log.any((it) => it.contains('poll')), 'it asks');
      await close();
      endsWithItsProcess();
      await open();
      await settle();
      expect((access.isWaiting, access.turnsOn), (true, true));
      expect((job.isOn, access.wantsBackup), (isInFolder, false));
      expect(inCloud(), isEmpty);
      other.hasAgreed = true;
      await until(() => at(other).isNotEmpty, 'the backup goes there');
      await settle();
      expect((job.isOn, job.place), (true, BackupPlaceKind.nextcloud));
      expect(access.server, 'localhost:${other.port}');
      expect(inCloud(), isEmpty);
      await until(() => !cloud.isPasswordValid, 'the first is given back');
    });
  }

  test('the app ends while the backup moves to another Nextcloud: the next '
      'start makes one there', () async {
    await turnOn();
    // The old one is forgotten, and the database still believes that all is in
    // the last backup.
    agreesAt(other);
    expect(await access.signIn(other.address, turnOn: true), isNull);
    await access.takeOver();
    await close();
    await open();
    await until(() => at(other).isNotEmpty, 'the first one there');
    await settle();
    expect((job.failure, access.wantsBackup), (null, false));
    expect((access.server, inCloud().length), ('localhost:${other.port}', 1));
  });

  test('at another server nothing is believed: copies that were spoiled on the '
      'way do not push out the last good one', () async {
    await turnOn();
    await days(11);
    final names = inCloud();
    expect(names, hasLength(10));
    final marks = [(await stored(Backups.seriesSetting))! as Map];
    expect(marks.single['seen'], hasLength(10));
    // Somebody takes their files along. Only the oldest arrives whole, and the
    // others have the same names and sizes.
    other.files['Jolokilo'] = CloudFile.folder(DateTime.now());
    for (final name in names) {
      final bytes = cloud.files['Jolokilo/$name']!.bytes!;
      other.files['Jolokilo/$name'] = CloudFile(
        name == names.first ? bytes : List.filled(bytes.length, 0),
        DateTime.now(),
      );
    }
    agreesAt(other);
    expect(await job.signInToNextcloud(other.address, turnOn: true), isNull);
    await settle();
    // The newest has the name of the last good one, and is not taken for it.
    expect((job.failure, at(other).length), (null, 11));
    await days(3);
    expect(at(other), contains(names.first));
    final found = await job.backups!.list(job.files);
    expect(found.where((it) => it.state == BackupState.good), hasLength(5));
    // Nor does what is remembered name the server.
    marks.add((await stored(Backups.seriesSetting))! as Map);
    expect(marks.last['seen_at'], isNot(marks.first['seen_at']));
    expect('${marks.last}', isNot(contains('localhost')));

    // What was read there once is not read again.
    await workout();
    other.bytesFetched = 0;
    await settle();
    final newest = other.files['Jolokilo/${at(other).last}']!;
    expect(other.bytesFetched, newest.bytes!.length);
  });

  test('moved to another Nextcloud while one is read back: that one ends where '
      'it began, and deletes nothing at the new place', () async {
    agreesAt(other);
    expect(await job.signInToNextcloud(other.address, turnOn: true), isNull);
    await settle();
    await days(10);
    final before = at(other);
    expect(before, hasLength(10));
    agreesAt(cloud);
    await turnOn();
    await until(() => !other.isPasswordValid, 'given back');
    other
      ..forgetSignIn()
      ..forgetSignIn();

    final go = Completer<void>();
    var isReading = false;
    cloud.fault = (request) async {
      if (request.method == 'GET' && request.uri.path.endsWith('.jolokilo')) {
        isReading = true;
        await go.future;
      }
      return false;
    };
    await workout();
    await until(() => isReading, 'it is read back');
    agreesAt(other);
    // Nothing new gets in there, so whatever goes was deleted by the old one.
    other.fault = (request) async =>
        request.method == 'PUT' && await always(507)(request);
    expect(await job.signInToNextcloud(other.address, turnOn: true), isNull);
    expect(cloud.isPasswordValid, isTrue);
    go.complete();
    await settle();
    await until(() => !cloud.isPasswordValid, 'given back after that');
    expect(at(other), before);
    expect(inCloud(), hasLength(2));
    expect((await runs()).reversed.take(2).map((it) => it.failure), [
      'place_full',
      null,
    ]);
  });

  test('turned off while one is on its way: that one ends well, and only then '
      'the password goes', () async {
    await turnOn();
    final go = Completer<void>();
    var isNamed = false;
    cloud.fault = (request) async {
      if (request.method == 'MOVE') {
        isNamed = true;
        await go.future;
      }
      return false;
    };
    await workout();
    await until(() => isNamed, 'it is uploaded');
    final off = job.turnOff();
    await until(() => !job.isOn && !access.isSignedIn, 'off at once');
    expect(cloud.isPasswordValid, isTrue);
    go.complete();
    await off;
    await settle();
    expect((cloud.isPasswordValid, access.passwordMayRemain), (false, false));
    expect(inCloud(), hasLength(2));
    expect((await runs()).map((it) => it.failure), [null, null]);
    expect(job.isOn, isFalse);
  });

  test('a password that could not be given back is said: after signing in '
      'elsewhere, and after the next start', () async {
    await turnOn();
    cloud.fault = away;
    agreesAt(other);
    expect(await job.signInToNextcloud(other.address, turnOn: true), isNull);
    final [first, second] = [
      for (final it in [cloud, other]) 'localhost:${it.port}',
    ];
    await until(() => access.passwordMayRemain, 'the old one may remain');
    await settle();
    expect((job.failure, at(other).length), (null, 1));
    expect(access.remains, [first]);

    // It stays until the user has read it: after a restart, and after signing
    // in again, also there.
    await close();
    await open();
    await settle();
    expect(access.remains, [first]);
    expect(access.server, second);
    cloud
      ..fault = null
      ..forgetSignIn();
    other.fault = away;
    agreesAt(cloud);
    await turnOn();
    await until(() => access.remains.length == 2, 'the other one, too');
    expect(access.remains, [first, second]);
    expect(access.server, first);
    await close();
    await open();
    await settle();
    expect(access.remains, [first, second]);

    await access.dismissRemains(first);
    expect(access.remains, [second]);
    await close();
    await open();
    await settle();
    expect(access.remains, [second]);
    await access.dismissRemains(second);
    await access.dismissRemains(second);
    expect((access.passwordMayRemain, access.isSignedIn), (false, true));
    expect(secrets.file.readAsStringSync(), isNot(contains('remains')));
  });

  test('cancelled right after the yes, and the password can not be given back: '
      'that is said', () async {
    cloud.fault = (request) async {
      final path = request.uri.path;
      return (path.endsWith('/user') || path.endsWith('/apppassword')) &&
          await always(503)(request);
    };
    final signIn = job.signInToNextcloud(cloud.address, turnOn: true);
    await until(() => cloud.log.any((it) => it.endsWith('/user')), 'it asks');
    await access.cancel();
    expect(await signIn, SignInProblem.cancelled);
    await until(() => access.passwordMayRemain, 'it may remain');
    expect(access.remains, ['localhost:${cloud.port}']);
    await close();
    await open();
    expect(job.isOn, isFalse);
    expect(access.remains, hasLength(1));
  });

  test('a Wi-Fi that wants its own sign-in first, and can not prove that it is '
      'the server: as without a network', () async {
    await turnOn();
    final port = cloud.port;
    final elsewhere = await Directory.systemTemp.createTemp('portal');
    addTearDown(() => elsewhere.delete(recursive: true));
    final wrong = await ThrowawayCertificate.make(elsewhere);
    await cloud.close();
    final portal = await HttpServer.bindSecure(
      InternetAddress.loopbackIPv4,
      port,
      wrong.forServer,
    );
    var asked = 0;
    final listening = portal.listen((request) {
      asked++;
      unawaited(request.response.close());
    }, onError: (_) {});
    await workout();
    await settle();
    expect((job.failure, asked), (BackupFailure.placeOffline, 0));
    expect((job.isOffline, job.isWaiting), (true, true));
    await listening.cancel();
    await portal.close(force: true);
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
