// SPDX-FileCopyrightText: 2027 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'backup_place.dart';
import 'nextcloud_address.dart';
import 'nextcloud_connection.dart';
import 'nextcloud_sign_in.dart';
import 'nextcloud_xml.dart';

/// The folder "Jolokilo" in somebody's own Nextcloud, made when it is first
/// used and made again if they deleted it. The app's password would open all
/// their files, but nothing here ever leaves this folder.
///
/// [PlaceProblem.gone] means that the app's password does not work any more:
/// the user has to sign in again. [PlaceProblem.refused] means that it works,
/// but "Allow filesystem access" is switched off for it in their Nextcloud.
///
/// While a file is written it is called `jolokilo-unfinished-….tmp`. Not
/// `.part` as in a folder on the phone: Nextcloud uses that name itself and
/// refuses it. If the app is stopped then, the file stays until something is
/// written at least a day later; before that it may belong to another phone
/// that is still writing.
final class NextcloudFolder implements DistantPlace {
  NextcloudFolder(
    this._account, {
    this.mark = '',
    this._newClient,
    this._limits = const NetLimits(),
  });

  final NextcloudAccount _account;

  @override
  final String mark;

  /// Only tests have their own.
  final HttpClient Function()? _newClient;
  final NetLimits _limits;

  /// The name of the folder, also for the screen.
  static const name = 'Jolokilo';

  static final _unfinished = RegExp(r'^jolokilo-unfinished-[\w-]{20}\.tmp$');
  static final _random = Random.secure();

  /// A list of some thousand files.
  static const _longestList = 4 * 1024 * 1024;

  /// Enough for any backup, and less than any phone has in all.
  static const _largestFile = 1024 * 1024 * 1024;

  List<String> get _path => [
    'remote.php',
    'dav',
    'files',
    _account.userId,
    name,
  ];

  Uri _at([String? file]) => addressOf(_account.server, [..._path, ?file]);

  /// How many broken uploads are removed at most before one file is written.
  static const _mostDropped = 5;
  static const _dropLimits = NetLimits(
    silence: Duration(seconds: 10),
    answer: Duration(seconds: 10),
  );

  /// Writing takes the most: three questions for the folder, the file, its
  /// size, its name, and if the answer to that was lost, three again.
  @override
  Duration longest(int bytes) => longestWith(bytes, _limits);

  /// The same without an account.
  static Duration longestWith(
    int bytes, [
    NetLimits limits = const NetLimits(),
  ]) =>
      limits.answer * 9 +
      limits.perMegabyte * (bytes / (1 << 20)) +
      _dropLimits.answer * (_mostDropped + 1);

  @override
  Future<List<PlacedFile>> list() => _with((connection) async {
    final (:files, now: _) = await _look(connection);
    return [
      for (final file in files)
        if (!file.isFolder)
          if (file.bytes case final bytes?)
            (name: file.name, bytes: bytes)
          // One of somebody else does not matter, one of ours must not be
          // missing unnoticed.
          else if (file.name.toLowerCase().contains('.jolokilo'))
            throw const PlaceException(PlaceProblem.failed, 'no size'),
    ];
  });

  @override
  Future<void> write(String name, File from) async {
    _checkName(name);
    final random = base64Url.encode([
      for (var i = 0; i < 15; i++) _random.nextInt(256),
    ]);
    final part = 'jolokilo-unfinished-$random.tmp';
    var isThere = false;
    try {
      await _with((connection) async {
        final bytes = await from.length();
        final (:files, :now) = await _look(connection);
        // Also with other capital letters: somebody's computer may show the
        // folder on a disk that does not tell them apart.
        if (files.any((it) => it.name.toLowerCase() == name.toLowerCase())) {
          throw const PlaceException(PlaceProblem.failed, 'name is taken');
        }
        await _dropUnfinished(files, now);
        isThere = true;
        final put = await connection.ask(
          'PUT',
          _at(part),
          headers: const {
            HttpHeaders.ifNoneMatchHeader: '*',
            HttpHeaders.contentTypeHeader: 'application/octet-stream',
          },
          file: from,
          bytes: bytes,
        );
        _expect(put, 'PUT', const {201, 204});
        // The server compares the length, too, but this is the last moment
        // before the file counts as a backup.
        if (await _sizeOf(connection, part) != bytes) {
          throw const PlaceException(PlaceProblem.failed, 'not all arrived');
        }
        await _rename(connection, part, name, bytes);
        isThere = false;
      });
    } on PlaceException catch (error) {
      if (isThere) await _dropQuietly([part]);
      if (error.problem == PlaceProblem.noSuchFile) {
        throw PlaceException(PlaceProblem.failed, error.detail);
      }
      rethrow;
    }
  }

  @override
  Future<void> read(String name, File to) => _with((connection) async {
    _checkName(name);
    final half = File('${to.path}.part');
    try {
      final status = await connection.download(
        _at(name),
        half,
        size: () => _sizeOf(connection, name),
        most: _largestFile,
      );
      _expect(
        (status: status, body: const [], date: null),
        'GET',
        const {200},
        isFile: true,
      );
      await half.rename(to.path);
    } catch (_) {
      try {
        if (half.existsSync()) await half.delete();
      } on FileSystemException {
        // It lies where the caller keeps what is only for now.
      }
      rethrow;
    }
  });

  @override
  Future<void> delete(String name) => _with((connection) async {
    _checkName(name);
    // Deleting a folder would delete everything in it.
    await _sizeOf(connection, name);
    _expect(await connection.ask('DELETE', _at(name)), 'DELETE', const {
      200,
      204,
    }, isFile: true);
  });

  /// Gives [part] its final name, unless somebody has taken that by now.
  Future<void> _rename(
    NextcloudConnection connection,
    String part,
    String name,
    int bytes,
  ) async {
    try {
      final move = await connection.ask(
        'MOVE',
        _at(part),
        headers: {'Destination': '${_at(name)}', 'Overwrite': 'F'},
      );
      if (move.status == HttpStatus.preconditionFailed) {
        throw const PlaceException(PlaceProblem.failed, 'name is taken');
      }
      // An error in between says nothing about the file.
      if (move.status < 500) return _expect(move, 'MOVE', const {201, 204});
      if (await _wasRenamed(connection, part, name, bytes)) return;
      _expect(move, 'MOVE', const {});
    } on NetProblem {
      final fresh = _connect();
      try {
        if (await _wasRenamed(fresh, part, name, bytes)) return;
      } on Exception {
        // Then nobody knows. If the file has its name, it is whole.
      } finally {
        fresh.close();
      }
      rethrow;
    }
  }

  /// Nobody else knows the name [part]. So if it is gone and [name] is there,
  /// that is our file.
  Future<bool> _wasRenamed(
    NextcloudConnection connection,
    String part,
    String name,
    int bytes,
  ) async {
    final (:files, now: _) = await _look(connection);
    return !files.any((it) => it.name == part) &&
        files.any((it) => it.name == name && it.bytes == bytes);
  }

  /// On a connection of its own: whatever goes wrong here, the backup goes on.
  Future<void> _dropUnfinished(List<_Found> files, DateTime? now) async {
    if (now == null) return;
    final old = <String>[];
    for (final file in files) {
      if (file.isFolder || !_unfinished.hasMatch(file.name)) continue;
      final changed = file.changed;
      if (changed == null || now.difference(changed).inHours < 24) continue;
      old.add(file.name);
    }
    if (old.isNotEmpty) await _dropQuietly([...old.take(_mostDropped)]);
  }

  /// Tries it only once: the next backup tries again.
  Future<void> _dropQuietly(List<String> names) async {
    final connection = _connect(_dropLimits);
    try {
      for (final name in names) {
        await connection.ask('DELETE', _at(name));
      }
    } on NetProblem {
      // It stays.
    } finally {
      connection.close();
    }
  }

  /// What is in the folder, and the time on the server's clock. Makes the
  /// folder if it is missing.
  Future<({List<_Found> files, DateTime? now})> _look(
    NextcloudConnection connection,
  ) async {
    final answer = await _propfind(connection, _at(), '1');
    if (answer.status == HttpStatus.notFound) {
      final made = await connection.ask('MKCOL', _at());
      // 405: another phone was faster.
      _expect(made, 'MKCOL', const {201, 405});
      if (made.status == HttpStatus.created) {
        return (files: const <_Found>[], now: null);
      }
      final again = await _propfind(connection, _at(), '1');
      return _read(again);
    }
    return _read(answer);
  }

  ({List<_Found> files, DateTime? now}) _read(NetAnswer answer) {
    _expect(answer, 'PROPFIND', const {207});
    final folder = _at().pathSegments;
    final files = <_Found>[];
    final names = <String>{};
    var isThere = false;
    for (final entry in readDavEntries(answer.body, _at())) {
      if (_isSame(entry.path, folder)) {
        if (!entry.isFolder) {
          throw const PlaceException(PlaceProblem.failed, 'no folder');
        }
        isThere = true;
        continue;
      }
      if (entry.path.length != folder.length + 1 ||
          !_isSame(entry.path.sublist(0, folder.length), folder)) {
        throw const PlaceException(PlaceProblem.failed, 'other folder');
      }
      // No server has two files of one name; a confused one may say so.
      if (!names.add(entry.path.last)) continue;
      files.add((
        name: entry.path.last,
        bytes: entry.bytes,
        isFolder: entry.isFolder,
        changed: entry.changed,
      ));
    }
    if (!isThere) throw const PlaceException(PlaceProblem.failed, 'no folder');
    DateTime? now;
    try {
      now = HttpDate.parse(answer.date ?? '');
    } on Exception {
      // Then nothing is cleaned up.
    }
    return (files: files, now: now);
  }

  /// How big the file is. A folder counts as no file.
  Future<int> _sizeOf(NextcloudConnection connection, String name) async {
    final answer = await _propfind(connection, _at(name), '0');
    _expect(answer, 'PROPFIND', const {207}, isFile: true);
    final entries = readDavEntries(answer.body, _at(name));
    if (entries case [final entry]
        when _isSame(entry.path, _at(name).pathSegments)) {
      if (entry.isFolder) throw const PlaceException(PlaceProblem.noSuchFile);
      if (entry.bytes case final bytes?) return bytes;
    }
    throw const PlaceException(PlaceProblem.failed, 'no size');
  }

  Future<NetAnswer> _propfind(
    NextcloudConnection connection,
    Uri uri,
    String depth,
  ) => connection.ask(
    'PROPFIND',
    uri,
    headers: {
      'Depth': depth,
      HttpHeaders.contentTypeHeader: 'application/xml; charset=utf-8',
    },
    body: utf8.encode(
      '<?xml version="1.0" encoding="UTF-8"?>'
      '<d:propfind xmlns:d="DAV:"><d:prop><d:resourcetype/>'
      '<d:getcontentlength/><d:getlastmodified/></d:prop></d:propfind>',
    ),
    most: _longestList,
  );

  /// With [isFile], 404 means that the file is not there. Otherwise the folder
  /// is gone in the middle of it.
  static void _expect(
    NetAnswer answer,
    String step,
    Set<int> good, {
    bool isFile = false,
  }) {
    final status = answer.status;
    if (good.contains(status)) return;
    throw PlaceException(switch (status) {
      HttpStatus.unauthorized => PlaceProblem.gone,
      // Before anything was done with a file, so it is about all of them.
      HttpStatus.forbidden when step == 'PROPFIND' || step == 'MKCOL' =>
        PlaceProblem.refused,
      HttpStatus.notFound when isFile => PlaceProblem.noSuchFile,
      HttpStatus.insufficientStorage => PlaceProblem.full,
      _ => PlaceProblem.failed,
    }, '$step $status');
  }

  static bool _isSame(List<String> one, List<String> other) {
    if (one.length != other.length) return false;
    for (var i = 0; i < one.length; i++) {
      if (one[i] != other[i]) return false;
    }
    return true;
  }

  /// A name that would lead out of the folder, or that no server can keep.
  static void _checkName(String name) {
    if (name.isEmpty ||
        name.length > 200 ||
        name == '.' ||
        name == '..' ||
        name.contains(RegExp(r'[/\\\x00-\x1f\x7f]'))) {
      throw const PlaceException(PlaceProblem.failed, 'no name for a file');
    }
  }

  NextcloudConnection _connect([NetLimits? limits]) => NextcloudConnection(
    _account.server,
    loginName: _account.loginName,
    password: _account.appPassword,
    newClient: _newClient,
    limits: limits ?? _limits,
  );

  /// Nothing but a [PlaceException] comes out, and none names the server or
  /// the user.
  Future<R> _with<R>(Future<R> Function(NextcloudConnection) act) async {
    final connection = _connect();
    try {
      return await act(connection);
    } on PlaceException {
      rethrow;
    } on NetProblem catch (error) {
      throw PlaceException(switch (error.trouble) {
        // The sign-in came from there over a connection that could be trusted.
        // So this is most likely not the server but the Wi-Fi of a hotel or a
        // gym that wants a sign-in of its own first: nothing was sent, and it
        // is over when the phone is somewhere else.
        NetTrouble.offline || NetTrouble.untrusted => PlaceProblem.offline,
        NetTrouble.moved || NetTrouble.strange => PlaceProblem.failed,
      }, error.trouble.name);
    } on FileSystemException catch (error) {
      // 28 and 122 are Linux's numbers for "no room left".
      final code = error.osError?.errorCode;
      throw PlaceException(
        code == 28 || code == 122 ? PlaceProblem.full : PlaceProblem.failed,
        'on the phone: $code',
      );
    } on FormatException {
      throw const PlaceException(PlaceProblem.failed, 'answer');
    } catch (error) {
      throw PlaceException(PlaceProblem.failed, '${error.runtimeType}');
    } finally {
      connection.close();
    }
  }
}

typedef _Found = ({String name, int? bytes, bool isFolder, DateTime? changed});
