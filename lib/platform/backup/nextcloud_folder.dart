// SPDX-FileCopyrightText: 2027 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'backup_place.dart';
import 'nextcloud_address.dart';
import 'nextcloud_connection.dart';
import 'nextcloud_path.dart';
import 'nextcloud_query.dart';
import 'nextcloud_sign_in.dart';
import 'nextcloud_xml.dart';

/// A folder in somebody's own Nextcloud: [path] below their files, `Jolokilo`
/// if they did not say anything else. The app's password would open all their
/// files, but nothing here ever leaves this folder, except to make the ones it
/// lies in.
///
/// **It is made when the first file is written, and only then.** Once it was
/// seen ([isKnown], [onKnown]) and is not there any more, that is
/// [PlaceProblem.missing]: a new one would begin empty, while the backups may
/// just have moved with a folder that was renamed.
///
/// As long as it was never seen, [path] is what somebody typed, and what is
/// there counts more, see [_settle]: `backups` is their `Backups`, and if they
/// type the folder that holds the backups itself, it is that one.
///
/// [PlaceProblem.gone] means that the app's password does not work any more:
/// the user has to sign in again. [PlaceProblem.refused] means that it works,
/// but "Allow filesystem access" is switched off for it in their Nextcloud.
/// [PlaceProblem.readOnly] is a folder that somebody else shares with them
/// without the right to change it.
///
/// While a file is written it is called `jolokilo-unfinished-….tmp`. Not
/// `.part` as in a folder on the phone: Nextcloud uses that name itself and
/// refuses it. If the app is stopped then, the file stays until something is
/// written at least a day later; before that it may belong to another phone
/// that is still writing.
final class NextcloudFolder implements DistantPlace {
  NextcloudFolder(
    this._account, {
    String path = nextcloudFolderName,
    this._isKnown = false,
    this.onKnown,
    this.mark = '',
    this._newClient,
    this._limits = const NetLimits(),
  }) : _parts = path.split('/');

  final NextcloudAccount _account;

  /// Such as `Backups/Jolokilo`, see [isNextcloudPath].
  String get path => _parts.join('/');
  List<String> _parts;

  /// It was there before.
  bool get isKnown => _isKnown;
  bool _isKnown;

  /// Called with the [path] when it is seen or made for the first time.
  final Future<void> Function(String path)? onKnown;

  @override
  final String mark;

  /// Only tests have their own.
  final HttpClient Function()? _newClient;
  final NetLimits _limits;

  static final _unfinished = RegExp(r'^jolokilo-unfinished-[\w-]{20}\.tmp$');
  static final _random = Random.secure();

  /// A list of some thousand files.
  static const _longestList = 4 * 1024 * 1024;

  /// Enough for any backup, and less than any phone has in all.
  static const _largestFile = 1024 * 1024 * 1024;

  Uri _at([String? file]) => _below([..._parts, ?file]);

  Uri _below(List<String> path) => addressOf(_account.server, [
    ...['remote.php', 'dav', 'files', _account.userId],
    ...path,
  ]);

  /// How many broken uploads are removed at most before one file is written.
  static const _mostDropped = 5;
  static const _dropLimits = NetLimits(
    silence: Duration(seconds: 10),
    answer: Duration(seconds: 10),
  );

  /// A search is not needed for a backup, and some servers never answer it.
  static const _searchLimits = NetLimits(
    silence: Duration(seconds: 30),
    answer: Duration(seconds: 30),
  );

  /// Writing takes the most: two questions for the folder, for each folder on
  /// the way to it two and a search to see what is there and one to make it,
  /// two again, the file, its size, its name, and if the answer to that was
  /// lost, two more.
  @override
  Duration longest(int bytes) => longestWith(bytes, _limits);

  /// The same without an account.
  static Duration longestWith(
    int bytes, [
    NetLimits limits = const NetLimits(),
  ]) =>
      limits.answer * (10 + 3 * mostFolders) +
      _searchLimits.answer * mostFolders +
      limits.perMegabyte * (bytes / (1 << 20)) +
      _dropLimits.answer * (_mostDropped + 1);

  @override
  Future<List<PlacedFile>> list() => _with((connection) async {
    final (:files, now: _) = await _look(connection) ?? _empty;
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
    _checkIsOurs();
    final random = base64Url.encode([
      for (var i = 0; i < 15; i++) _random.nextInt(256),
    ]);
    final part = 'jolokilo-unfinished-$random.tmp';
    var isThere = false;
    try {
      await _with((connection) async {
        final bytes = await from.length();
        final (:files, :now) = await _lookOrMake(connection);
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
    _checkIsOurs();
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
    final (:files, now: _) = await _look(connection) ?? _empty;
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

  bool get _isOurs => _parts.last == nextcloudFolderName;

  /// Another one can hold what the user has collected: it is only for looking
  /// and reading, whatever the rest of the app wants.
  void _checkIsOurs() {
    if (_isOurs) return;
    throw const PlaceException(PlaceProblem.noFolder, 'not ours');
  }

  static const _Content _empty = (files: [], now: null);

  /// What is in the folder, and the time on the server's clock. Null if it was
  /// never there. With [toWrite] it has to be one that can be written into.
  Future<_Content?> _look(
    NextcloudConnection connection, {
    bool toWrite = false,
  }) async {
    var answer = await _propfind(connection, _at(), '1');
    if (answer.status == HttpStatus.notFound) {
      await _checkHome(connection);
      if (_isKnown) throw const PlaceException(PlaceProblem.missing);
      if (!_isSettled) {
        await _settle(connection);
        // Not if that failed: the next look must not take it for an empty place.
        _isSettled = true;
        answer = await _propfind(connection, _at(), '1');
      }
    }
    // Some names it refuses even to look for.
    if (answer.status == HttpStatus.badRequest) {
      throw const PlaceException(PlaceProblem.noFolder, 'PROPFIND 400');
    }
    if (answer.status != HttpStatus.notFound) {
      final content = _read(answer, toWrite: toWrite);
      await _knows();
      return content;
    }
    return null;
  }

  /// Without the right to the files Nextcloud shows none, as if they were not
  /// there. That is no reason to speak of a folder that is gone.
  Future<void> _checkHome(NextcloudConnection connection) async {
    final home = await _propfind(connection, _below(const []), '0');
    _expect(home, 'PROPFIND', const {207});
    final may = readDavEntries(home.body, _below(const [])).firstOrNull?.may;
    if (may != null && !may.contains('C')) {
      throw const PlaceException(PlaceProblem.refused, 'no files');
    }
  }

  var _isSettled = false;

  /// What may be done in the deepest folder on the way that is there. Null if
  /// that is the user's top folder, or if the server does not say it.
  String? _mayAround;

  /// More folders of one name than this, and the app guesses nothing.
  static const _mostAlike = 100;

  /// Finds out how the folder is written that the user typed around ours, if it
  /// is not there as they typed it. On each level a folder with exactly the
  /// name counts, otherwise the only one that differs just in small and capital
  /// letters. Ours is always in there and always called `Jolokilo`.
  ///
  /// It never lists what is there: that is nobody's business but the user's.
  /// It searches for the one name. Where the server can't search, the folder is
  /// as it was typed.
  Future<void> _settle(NextcloudConnection connection) async {
    // Nobody typed the usual one.
    if (_parts.length == 1 || !_isOurs) return;
    Future<String?> isThere(List<String> path) async {
      final uri = _below(path);
      final answer = await _propfind(connection, uri, '0');
      if (answer.status == HttpStatus.notFound) return null;
      _expect(answer, 'PROPFIND', const {HttpStatus.multiStatus});
      final entry = readDavEntries(answer.body, uri).firstOrNull;
      // Its rights would be taken for those of a folder.
      if (entry != null && !entry.isFolder) {
        throw const PlaceException(PlaceProblem.noFolder, 'a file');
      }
      return entry?.may ?? '';
    }

    final found = <String>[];
    for (final part in _parts.take(_parts.length - 1)) {
      var name = part;
      var may = await isThere([...found, name]);
      if (may == null) {
        final alike = await _alike(found, part);
        if (alike != null) {
          name = alike;
          // A server can still know the name of one that is gone.
          may = await isThere([...found, name]);
        }
      }
      if (may == null) break;
      found.add(name);
      _mayAround = may.isEmpty ? null : may;
    }
    _parts = [...found, ..._parts.skip(found.length)];
  }

  /// The only folder directly in [level] that is called like [name], but for
  /// small and capital letters.
  Future<String?> _alike(List<String> level, String name) async {
    final found = {
      for (final it in await _foldersLike(level, name))
        if (it.isFolder &&
            it.path.last.toLowerCase() == name.toLowerCase() &&
            isNextcloudPath(it.path.last))
          it.path.last,
    };
    return found.length == 1 ? found.single : null;
  }

  /// The folders directly in [level] that are called like [name]. Nothing if
  /// the server can't say it, whatever the reason: what the app does next shows
  /// whether there is a connection at all. A server that only fails at searching
  /// must not stop every backup.
  Future<List<DavEntry>> _foldersLike(List<String> level, String name) async {
    final List<DavEntry> found;
    // Of its own: without an answer it is of no use any more.
    final connection = _connect(_searchLimits);
    try {
      (status: _, :found) = await searchNextcloud(
        connection,
        _account,
        pattern: likeName(name),
        most: _mostAlike,
        folder: level,
        folders: true,
      );
    } on NetProblem {
      return const [];
    } on FormatException {
      return const [];
    } finally {
      connection.close();
    }
    // There may be more, and one of them may be the better one.
    if (found.length >= _mostAlike) return const [];
    // The server searches in all folders below, too.
    final folder = _below(level).pathSegments;
    return [
      for (final it in found)
        if (it.path.length == folder.length + 1 &&
            _isSame(it.path.sublist(0, folder.length), folder))
          it,
    ];
  }

  Future<_Content> _lookOrMake(NextcloudConnection connection) async {
    if (await _look(connection, toWrite: true) case final there?) return there;
    // Before an empty folder is left behind where nothing can be written.
    _checkRights(_mayAround);
    for (var depth = 1; depth <= _parts.length; depth++) {
      final made = await connection.ask(
        'MKCOL',
        _below([..._parts.take(depth)]),
      );
      switch (made.status) {
        // 405: it is there, or a file of that name; the next one shows which.
        case HttpStatus.created || HttpStatus.methodNotAllowed:
          break;
        case HttpStatus.badRequest || HttpStatus.conflict:
          throw PlaceException(PlaceProblem.noFolder, 'MKCOL ${made.status}');
        case HttpStatus.forbidden when depth > 1:
          throw const PlaceException(PlaceProblem.readOnly, 'MKCOL 403');
        default:
          _expect(made, 'MKCOL', const {});
      }
    }
    // Not only trusted: another phone can have been faster, or a file is there.
    final there = _read(await _propfind(connection, _at(), '1'), toWrite: true);
    await _knows();
    return there;
  }

  Future<void> _knows() async {
    if (_isKnown) return;
    _isKnown = true;
    await onKnown?.call(path);
  }

  /// All three: a file is renamed when it is complete, and old ones go. Without
  /// one of them each try would leave half a backup behind.
  static void _checkRights(String? may) {
    if (may != null && !const ['C', 'D', 'V'].every(may.contains)) {
      throw const PlaceException(PlaceProblem.readOnly, 'rights');
    }
  }

  _Content _read(NetAnswer answer, {bool toWrite = false}) {
    _expect(answer, 'PROPFIND', const {207});
    final folder = _at().pathSegments;
    final files = <_Found>[];
    final names = <String>{};
    var isThere = false;
    for (final entry in readDavEntries(answer.body, _at())) {
      if (_isSame(entry.path, folder)) {
        if (!entry.isFolder) {
          throw const PlaceException(PlaceProblem.noFolder, 'a file');
        }
        if (toWrite) _checkRights(entry.may);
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
      '<d:propfind xmlns:d="DAV:" xmlns:oc="http://owncloud.org/ns" '
      'xmlns:s="http://open-collaboration-services.org/ns">'
      '<d:prop><d:resourcetype/><d:getcontentlength/><d:getlastmodified/>'
      '<oc:permissions/><s:share-permissions/></d:prop></d:propfind>',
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
      // The folder is there. Nobody but its owner can say what is allowed.
      HttpStatus.forbidden when step == 'PUT' || step == 'MOVE' =>
        PlaceProblem.readOnly,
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

  Future<R> _with<R>(Future<R> Function(NextcloudConnection) act) =>
      withNextcloud(_connect, act);
}

/// Nothing but a [PlaceException] comes out of it, and none names the server or
/// the user.
Future<R> withNextcloud<R>(
  NextcloudConnection Function() connect,
  Future<R> Function(NextcloudConnection) act,
) async {
  final connection = connect();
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

typedef _Content = ({List<_Found> files, DateTime? now});
typedef _Found = ({String name, int? bytes, bool isFolder, DateTime? changed});
