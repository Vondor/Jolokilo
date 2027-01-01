// SPDX-FileCopyrightText: 2027 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jolokilo/platform/backup/nextcloud_connection.dart';
import 'package:jolokilo/platform/backup/nextcloud_sign_in.dart';

import 'fake_nextcloud.dart';

void main() {
  late Directory folder;
  late ThrowawayCertificate certificate;
  late FakeNextcloud cloud;
  late NextcloudSignIn signIn;

  setUpAll(() async {
    folder = await Directory.systemTemp.createTemp('nextcloud-sign-in');
    certificate = await ThrowawayCertificate.make(folder);
  });
  tearDownAll(() => folder.delete(recursive: true));

  /// Only for tests that wait for it: a busy computer needs longer now and
  /// then.
  const hasty = NetLimits(
    silence: Duration(seconds: 1),
    answer: Duration(seconds: 2),
  );
  NextcloudSignIn make({
    DateTime Function() now = DateTime.now,
    Duration tryUserFor = const Duration(seconds: 30),
    NetLimits limits = const NetLimits(),
  }) => NextcloudSignIn(
    newClient: certificate.client,
    limits: limits,
    askEvery: const Duration(milliseconds: 20),
    tryUserFor: tryUserFor,
    now: now,
  );

  final leftBehind = <String>[];

  setUp(() async {
    cloud = await FakeNextcloud.start(certificate);
    leftBehind.clear();
    signIn = make()..onLeftBehind = (server) => leftBehind.add('$server');
  });
  tearDown(() async {
    signIn.cancel();
    await cloud.close();
  });

  /// Also looks that the exception tells nothing that is nobody's business.
  Matcher fails(SignInProblem problem) => throwsA(
    isA<SignInException>()
        .having((it) => it.problem, 'problem', problem)
        .having(
          (it) => '$it',
          'text',
          allOf(
            isNot(contains('localhost')),
            isNot(contains('127.0.0.1')),
            isNot(contains(FakeNextcloud.token)),
            isNot(contains(FakeNextcloud.password)),
            isNot(contains('sam')),
          ),
        ),
  );

  Future<void> until(bool Function() condition) async {
    final watch = Stopwatch()..start();
    while (!condition()) {
      if (watch.elapsed > const Duration(seconds: 20)) fail('waited too long');
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  }

  int polls() => cloud.log.where((it) => it.endsWith('/poll')).length;
  bool isForgotten() => !cloud.isPasswordValid;

  test('signs in once the user has agreed', () async {
    final pending = await signIn.start('localhost:${cloud.port}/');
    expect('${pending.login}', '${cloud.address}/login/v2/flow/abc');
    final account = signIn.finish(pending);
    await until(() => polls() > 2);
    cloud.hasAgreed = true;
    final NextcloudAccount(:server, :loginName, :userId, :appPassword) =
        await account;
    expect('$server', cloud.address);
    expect(loginName, FakeNextcloud.loginName);
    // Not the name they signed in with.
    expect(userId, cloud.user);
    expect(appPassword, FakeNextcloud.password);
    // The server calls the app's password after this.
    expect(cloud.userAgents, {'Jolokilo'});
    // Nothing about the user before there is something.
    final before = cloud.log.lastIndexWhere((it) => it.endsWith('/poll'));
    expect(cloud.authorizations.take(before + 1), everyElement(isNull));
    expect(cloud.log.last, 'GET /ocs/v1.php/cloud/user');
  });

  test('takes packed answers, though it does not ask for them', () async {
    cloud
      ..packsAlways = true
      ..hasAgreed = true;
    final asked = <String?>{};
    cloud.fault = (request) async {
      asked.add(request.headers.value('accept-encoding'));
      return false;
    };
    final account = await signIn.finish(await signIn.start(cloud.address));
    expect(account.userId, cloud.user);
    expect(await signIn.signOut(account), isTrue);
    expect(asked, {'identity'});
  });

  test('finds the server behind the address of a page', () async {
    for (final page in ['apps/files/files?dir=/', 's/Ab12', 'login#x']) {
      final pending = await signIn.start('${cloud.address}/$page');
      expect('${pending.server}', cloud.address);
    }
    // A folder that is called like a page is taken as it is.
    final other = await FakeNextcloud.start(certificate, root: '/apps/cloud');
    addTearDown(other.close);
    final pending = await signIn.start(other.address);
    expect('${pending.server}', other.address);
    expect(other.log, hasLength(1));
  });

  test('works for a Nextcloud in a folder of its server', () async {
    final other = await FakeNextcloud.start(certificate, root: '/a/nextcloud');
    addTearDown(other.close);
    other.hasAgreed = true;
    final pending = await signIn.start('${other.address}/index.php/login');
    final account = await signIn.finish(pending);
    expect('${account.server}', other.address);
    expect(account.userId, other.user);
  });

  group('start fails', () {
    test('without an address', () async {
      await expectLater(
        signIn.start('my cloud'),
        fails(SignInProblem.notAnAddress),
      );
      await expectLater(
        signIn.start('http://localhost:${cloud.port}'),
        fails(SignInProblem.notSecure),
      );
      expect(cloud.log, isEmpty);
    });

    test('with a certificate that nobody signed, as the app is made', () async {
      await expectLater(
        NextcloudSignIn().start(cloud.address),
        fails(SignInProblem.untrusted),
      );
      expect(cloud.log, isEmpty);
    });

    test('with a certificate for another name', () async {
      final other = await ThrowawayCertificate.make(
        folder,
        names: 'DNS:cloud.example.org',
      );
      final wrong = await FakeNextcloud.start(other);
      addTearDown(wrong.close);
      final mine = NextcloudSignIn(newClient: other.client);
      await expectLater(
        mine.start(wrong.address),
        fails(SignInProblem.untrusted),
      );
      expect(wrong.log, isEmpty);
    });

    test('with a server that speaks only http', () async {
      final plain = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(plain.close);
      plain.listen((socket) {
        socket
          ..write('HTTP/1.1 400 Bad Request\r\nContent-Length: 0\r\n\r\n')
          ..listen((_) {}, onError: (_) {}, onDone: socket.destroy);
      });
      await expectLater(
        signIn.start('localhost:${plain.port}'),
        fails(SignInProblem.untrusted),
      );
    });

    test('if nobody answers', () async {
      final port = cloud.port;
      await cloud.close();
      await expectLater(
        signIn.start('localhost:$port'),
        fails(SignInProblem.offline),
      );
    });

    test('if the answer never comes or never ends', () async {
      signIn = make(limits: hasty);
      cloud.fault = (_) => Completer<bool>().future;
      await expectLater(
        signIn.start(cloud.address),
        fails(SignInProblem.offline),
      );
      cloud.fault = (request) async {
        for (var i = 0; i < 200; i++) {
          request.response.write(' ');
          await request.response.flush();
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
        return true;
      };
      await expectLater(
        signIn.start(cloud.address),
        fails(SignInProblem.offline),
      );
    });

    final answers = {
      'another page': (
        always(200, body: '<html>Hi</html>'),
        SignInProblem.noNextcloud,
      ),
      'other JSON': (
        always(200, body: '{"login":1}'),
        SignInProblem.noNextcloud,
      ),
      'not found': (always(404), SignInProblem.noNextcloud),
      'an error': (always(503), SignInProblem.failed),
      'a huge page': (
        always(200, body: ' ' * 1000000),
        SignInProblem.noNextcloud,
      ),
      'something packed': (
        always(200, headers: {'content-encoding': 'gzip'}, body: 'x'),
        SignInProblem.noNextcloud,
      ),
      'an unknown packing': (
        always(200, headers: {'content-encoding': 'br'}, body: 'x'),
        SignInProblem.noNextcloud,
      ),
      'a few bytes that become gigabytes': (
        bomb(200),
        SignInProblem.noNextcloud,
      ),
    };
    for (final MapEntry(key: name, value: (fault, problem))
        in answers.entries) {
      test('with $name as the answer', () async {
        cloud.fault = fault;
        await expectLater(signIn.start(cloud.address), fails(problem));
      });
    }

    test('with a redirect, and nobody follows it', () async {
      final other = await FakeNextcloud.start(certificate);
      addTearDown(other.close);
      for (final to in [
        other.address,
        'http://localhost:${cloud.port}/',
        '${cloud.address}/elsewhere',
      ]) {
        cloud.fault = always(302, headers: {'location': to});
        await expectLater(
          signIn.start(cloud.address),
          fails(SignInProblem.noNextcloud),
        );
      }
      expect(other.log, isEmpty);
      expect(cloud.log, hasLength(3));
    });

    test('if the server names addresses that are not its own', () async {
      for (final own in [
        'http://localhost:${cloud.port}',
        'https://127.0.0.1:${cloud.port}',
        'https://localhost:1',
        'https://localhost:99999999999999999999',
        'https://evil.example',
        'https://localhost:${cloud.port}@evil.example',
        '',
      ]) {
        cloud.ownAddress = own;
        await expectLater(
          signIn.start(cloud.address),
          fails(SignInProblem.wrongSetUp),
          reason: own,
        );
      }
    });
  });

  group('finish', () {
    late PendingSignIn pending;
    setUp(() async => pending = await signIn.start(cloud.address));

    test('goes on after a lost network and a server that restarts', () async {
      var times = 0;
      cloud.fault = (request) async {
        times++;
        if (times.isOdd) {
          await cutOff(request);
          return true;
        }
        return always(503)(request);
      };
      final account = signIn.finish(pending);
      await until(() => times > 5);
      cloud
        ..hasAgreed = true
        ..fault = null;
      expect((await account).userId, cloud.user);
    });

    test('can be gone on with by another one from a kept value', () async {
      final first = signIn.finish(pending);
      expect(signIn.finish(pending), same(first));
      await until(() => polls() > 0);
      unawaited(expectLater(first, fails(SignInProblem.cancelled)));
      signIn.cancel();
      cloud.hasAgreed = true;
      final kept = PendingSignIn(
        server: pending.server,
        login: pending.login,
        poll: pending.poll,
        token: pending.token,
        started: pending.started,
      );
      expect((await make().finish(kept)).appPassword, FakeNextcloud.password);
    });

    test('stops at once when cancelled, also in a question', () async {
      cloud.fault = (_) => Completer<bool>().future;
      final account = signIn.finish(pending);
      unawaited(expectLater(account, fails(SignInProblem.cancelled)));
      await until(() => polls() == 1);
      final watch = Stopwatch()..start();
      signIn.cancel();
      await account.then<void>((_) {}, onError: (_) {});
      expect(watch.elapsed, lessThan(const Duration(seconds: 10)));
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(polls(), 1);
      // It can go on afterwards.
      cloud
        ..fault = null
        ..hasAgreed = true;
      expect((await signIn.finish(pending)).userId, cloud.user);
    });

    test('ends after 20 minutes, but asks once more before', () async {
      final late = make(
        now: () => pending.started.add(const Duration(minutes: 21)),
      );
      await expectLater(late.finish(pending), fails(SignInProblem.expired));
      expect(polls(), 1);
      // Agreed in time, while Android held the app.
      cloud.hasAgreed = true;
      expect((await late.finish(pending)).userId, cloud.user);
    });

    test('gives the password back if it belongs to another server', () async {
      cloud
        ..hasAgreed = true
        ..ownAddress = 'https://127.0.0.1:${cloud.port}';
      await expectLater(
        signIn.finish(pending),
        fails(SignInProblem.wrongSetUp),
      );
      await until(isForgotten);
    });

    test('gives the password back if the port is no number', () async {
      cloud
        ..hasAgreed = true
        ..ownAddress = 'https://localhost:99999999999999999999';
      await expectLater(
        signIn.finish(pending),
        fails(SignInProblem.wrongSetUp),
      );
      await until(isForgotten);
    });

    test('ends at once if the answer came before', () async {
      cloud.hasAgreed = true;
      await signIn.finish(pending);
      final asked = polls();
      await expectLater(signIn.finish(pending), fails(SignInProblem.used));
      // Also after a password that was taken back.
      final other = await FakeNextcloud.start(certificate);
      addTearDown(other.close);
      final mine = make();
      other
        ..hasAgreed = true
        ..user = '..';
      final its = await mine.start(other.address);
      await expectLater(mine.finish(its), fails(SignInProblem.failed));
      await expectLater(mine.finish(its), fails(SignInProblem.used));
      expect(polls(), asked);
    });

    test('ends at once with a redirect', () async {
      cloud.fault = always(302, headers: {'location': 'https://evil.example'});
      await expectLater(signIn.finish(pending), fails(SignInProblem.failed));
      expect(polls(), 1);
    });

    test('goes on after a huge answer that is no yes', () async {
      cloud.fault = always(503, body: ' ' * 1000000);
      final account = signIn.finish(pending);
      await until(() => polls() > 2);
      cloud
        ..fault = null
        ..hasAgreed = true;
      expect((await account).userId, cloud.user);
    });

    final useless = {
      'a redirect': always(302, headers: {'location': 'https://evil.example'}),
      'a huge answer': always(200, body: ' ' * 1000000),
      'a few bytes that become gigabytes': bomb(200),
    };
    for (final MapEntry(key: name, value: answer) in useless.entries) {
      test('gives the password back for $name instead of a user', () async {
        cloud
          ..hasAgreed = true
          ..fault = (request) async =>
              request.uri.path.endsWith('/user') && await answer(request);
        await expectLater(signIn.finish(pending), fails(SignInProblem.failed));
        expect(cloud.isPasswordValid, isFalse);
        expect(cloud.log.where((it) => it.endsWith('/user')), hasLength(1));
      });
    }

    test('a clock that jumps ahead does not end it', () async {
      var now = DateTime.now();
      final mine = make(now: () => now);
      final its = await mine.start(cloud.address);
      now = now.add(const Duration(days: 1));
      final account = mine.finish(its);
      await until(() => polls() > 2);
      cloud.hasAgreed = true;
      expect((await account).userId, cloud.user);
    });

    test('fails soon if the one answer with the password got lost', () async {
      cloud.fault = (request) async {
        await cutOff(
          request,
          'HTTP/1.1 200 OK\r\nContent-Length: 100\r\n\r\n{"server":',
        );
        return true;
      };
      await expectLater(signIn.finish(pending), fails(SignInProblem.failed));
    });

    test('fails soon with an answer that makes no sense', () async {
      for (final body in [
        '[]',
        'x',
        '{"server":"${cloud.address}","loginName":"","appPassword":"x"}',
        r'{"server":"x","loginName":"a\nb","appPassword":"x"}',
        '{"server":"${cloud.address}","loginName":"a","appPassword":1}',
      ]) {
        cloud.fault = always(200, body: body);
        await expectLater(make().finish(pending), fails(SignInProblem.failed));
      }
    });

    test('keeps the password while the name of the user is missing', () async {
      cloud
        ..hasAgreed = true
        ..fault = (request) async {
          if (!request.uri.path.contains('/ocs/')) return false;
          await cutOff(request);
          return true;
        };
      signIn = make(tryUserFor: const Duration(milliseconds: 100));
      await expectLater(signIn.finish(pending), fails(SignInProblem.offline));
      expect(cloud.isPasswordValid, isTrue);
      final asked = polls();
      cloud.fault = null;
      expect((await signIn.finish(pending)).userId, cloud.user);
      expect(polls(), asked);
    });

    test('hands the password on to whoever keeps it, and another one goes on '
        'with that', () async {
      cloud
        ..hasAgreed = true
        ..fault = (request) async =>
            request.uri.path.contains('/ocs/') && await always(503)(request);
      late String kept;
      signIn = make(tryUserFor: const Duration(milliseconds: 100))
        ..onReceived = (answered) async {
          kept = jsonEncode(answered);
          return true;
        };
      await expectLater(signIn.finish(pending), fails(SignInProblem.offline));
      // Whoever keeps it gives it back.
      cloud.fault = null;
      signIn.cancel();
      final asked = polls();
      final late = make(now: () => DateTime.now().add(const Duration(days: 1)));
      final again = PendingSignIn.fromJson(jsonDecode(kept));
      expect('$again', 'PendingSignIn');
      expect((await late.finish(again)).toJson(), {
        'server': cloud.address,
        'login_name': FakeNextcloud.loginName,
        'user_id': cloud.user,
        'app_password': FakeNextcloud.password,
      });
      expect((polls(), cloud.isPasswordValid), (asked, true));
    });

    test('gives the password back when cancelled then', () async {
      cloud
        ..hasAgreed = true
        ..fault = (request) async =>
            request.uri.path.endsWith('/user') && await always(503)(request);
      final account = signIn.finish(pending);
      unawaited(expectLater(account, fails(SignInProblem.cancelled)));
      await until(() => cloud.log.last.endsWith('/user'));
      signIn.cancel();
      await until(isForgotten);
      expect(leftBehind, isEmpty);
    });

    test('says at which server it could not be given back', () async {
      // Cancelled, a useless answer instead of the user, and an answer with the
      // password that is cut off.
      for (final how in ['cancel', 'user', 'poll']) {
        final other = await FakeNextcloud.start(certificate);
        addTearDown(other.close);
        other
          ..hasAgreed = true
          ..fault = (request) async {
            final path = request.uri.path;
            if (path.endsWith('/apppassword')) return always(503)(request);
            if (how == 'poll' && path.endsWith('/poll')) {
              return always(200, body: '{"server":')(request);
            }
            if (!path.endsWith('/user')) return false;
            return how == 'cancel'
                ? always(503)(request)
                : always(200, body: ' ' * 1000000)(request);
          };
        final mine = make();
        mine.onLeftBehind = (server) => leftBehind.add('$server');
        final account = mine.finish(await mine.start(other.address));
        unawaited(
          expectLater(
            account,
            fails(
              how == 'cancel' ? SignInProblem.cancelled : SignInProblem.failed,
            ),
          ),
        );
        if (how == 'cancel') {
          await until(() => other.log.any((it) => it.endsWith('/user')));
          mine.cancel();
        }
        await until(() => leftBehind.isNotEmpty);
        expect(leftBehind, [other.address], reason: how);
        leftBehind.clear();
      }
    });

    test('takes no name of a user that leads elsewhere', () async {
      for (final user in ['..', '.', '', 'a/../b', r'a\b', 'a\nb']) {
        final other = await FakeNextcloud.start(certificate);
        addTearDown(other.close);
        other
          ..hasAgreed = true
          ..user = user;
        final mine = make();
        final its = await mine.start(other.address);
        await expectLater(mine.finish(its), fails(SignInProblem.failed));
        expect(other.isPasswordValid, isFalse);
      }
    });
  });

  group('sign out', () {
    late NextcloudAccount account;
    setUp(() {
      account = NextcloudAccount(
        server: Uri.parse(cloud.address),
        loginName: FakeNextcloud.loginName,
        userId: cloud.user,
        appPassword: FakeNextcloud.password,
      );
    });

    test('takes the password back', () async {
      expect(await signIn.signOut(account), isTrue);
      expect(cloud.log, ['DELETE /ocs/v2.php/core/apppassword']);
      expect(isForgotten(), isTrue);
      // As after the user has revoked it there: it works no more.
      expect(await signIn.signOut(account), isTrue);
    });

    test('says so if it did not work, and never throws', () async {
      for (final body in ['', '[]', '{"ocs":{"meta":{"statuscode":997}}}']) {
        cloud.fault = always(200, body: body);
        expect(await signIn.signOut(account), isFalse);
      }
      cloud.fault = always(503);
      expect(await signIn.signOut(account), isFalse);
      cloud.fault = always(403);
      expect(await signIn.signOut(account), isFalse);
      cloud.fault = always(302, headers: {'location': 'https://evil.example'});
      expect(await signIn.signOut(account), isFalse);
      await cloud.close();
      expect(await signIn.signOut(account), isFalse);
    });
  });

  group('an account', () {
    const stored = {
      'server': 'https://cloud.example.org/nextcloud',
      'login_name': 'sam@example.org',
      'user_id': 'sam',
      'app_password': 'secret',
    };

    test('is stored and read again', () {
      final account = NextcloudAccount.fromJson(jsonDecode(jsonEncode(stored)));
      expect(account.toJson(), stored);
      expect('$account', 'NextcloudAccount');
    });

    test('is refused if it is not whole, without telling what was there', () {
      for (final wrong in [
        null,
        'x',
        const <String, Object?>{},
        for (final name in stored.keys) {...stored, name: ''},
        for (final name in stored.keys) {...stored, name: 1},
        {...stored, 'server': 'http://cloud.example.org'},
        {...stored, 'user_id': '../other'},
        {...stored, 'server': 'https://x.example:99999999999999999999'},
      ]) {
        expect(
          () => NextcloudAccount.fromJson(wrong),
          throwsA(
            isA<FormatException>().having(
              (it) => '$it',
              'text',
              'FormatException: No Nextcloud account',
            ),
          ),
        );
      }
    });
  });

  test('a sign-in says nothing secret about itself', () async {
    final pending = await signIn.start(cloud.address);
    expect('$pending', 'PendingSignIn');
  });
}
