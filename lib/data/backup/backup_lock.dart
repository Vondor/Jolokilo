// SPDX-FileCopyrightText: 2026 Jolokilo contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:cryptography/dart.dart';

/// How a backup with a password is locked. Nothing here is made up by us:
///
/// - Argon2id, version 1.3 (RFC 9106), makes the key out of the password;
/// - ChaCha20-Poly1305 (RFC 8439) locks the database part, once, as one piece.
///
/// Both come from the package `cryptography`. Written down for other programs in
/// `docs/DATA_FORMAT.md`, "A backup with a password".
const passwordProtection = 'argon2id-chacha20-poly1305';

/// The bytes that ChaCha20-Poly1305 adds at the end.
const lockTagBytes = 16;

const _keyBytes = 32;
const _saltBytes = 16;
const _nonceBytes = 12;

/// How much work each guess of a password costs. The second of the two that
/// RFC 9106 recommends, with one lane, because the package works on one after
/// the other anyway.
typedef KeyCost = ({int memoryKib, int passes});
const usualKeyCost = (memoryKib: 64 * 1024, passes: 3);

/// What a file may ask of this phone before anything about it is certain:
/// twice the memory and four times the work of [usualKeyCost].
const _mostMemoryKib = 128 * 1024;
const _mostWork = 4 * 64 * 1024 * 3;

/// Everything beside the password that the key depends on. It is no secret and
/// stands in every file it locked.
final class KeyRecipe {
  const KeyRecipe({
    required this.salt,
    required this.memoryKib,
    required this.passes,
    this.lanes = 1,
  });

  /// With a new random salt: the same password gives another key each time.
  factory KeyRecipe.fresh([KeyCost cost = usualKeyCost]) => KeyRecipe(
    salt: _hex(_random(_saltBytes)),
    memoryKib: cost.memoryKib,
    passes: cost.passes,
  );

  /// Throws if something is missing or has another form.
  factory KeyRecipe.parse(Map<String, dynamic> json) {
    final salt = json['salt'] as String;
    if (!_isHex(salt, _saltBytes)) throw const FormatException('salt');
    return KeyRecipe(
      salt: salt,
      memoryKib: json['memory_kib'] as int,
      passes: json['passes'] as int,
      lanes: json['lanes'] as int,
    );
  }

  /// 16 bytes as 32 signs 0-9 and a-f.
  final String salt;
  final int memoryKib;
  final int passes;
  final int lanes;

  Map<String, Object> toJson() => {
    'salt': salt,
    'memory_kib': memoryKib,
    'passes': passes,
    'lanes': lanes,
  };

  /// False for what this app never writes. A later version may ask for more, or
  /// somebody wants to keep the phone busy.
  bool get isBearable =>
      lanes == 1 &&
      memoryKib >= 8 &&
      memoryKib <= _mostMemoryKib &&
      passes >= 1 &&
      passes <= _mostWork &&
      memoryKib * passes <= _mostWork;

  @override
  bool operator ==(Object other) =>
      other is KeyRecipe &&
      salt == other.salt &&
      memoryKib == other.memoryKib &&
      passes == other.passes &&
      lanes == other.lanes;

  @override
  int get hashCode => Object.hash(salt, memoryKib, passes, lanes);
}

/// Opens every backup that has its [recipe]. Never in the database, a message
/// or a log.
final class BackupKey {
  const BackupKey._(this.recipe, this._bytes);

  /// What [toStored] gave. Throws if it is something else.
  factory BackupKey.fromStored(Uint8List stored) {
    final json = jsonDecode(utf8.decode(stored)) as Map<String, dynamic>;
    final key = json['key'] as String;
    if (!_isHex(key, _keyBytes)) throw const FormatException('key');
    return BackupKey._(KeyRecipe.parse(json), _bytesOf(key));
  }

  /// Out of the [password], in a thread of its own: it takes about a second and
  /// 64 MB of memory on purpose. [password] has to be prepared already, see
  /// `BackupPassword`.
  static Future<BackupKey> derive(String password, KeyRecipe recipe) async {
    if (!recipe.isBearable) throw ArgumentError('Too much work');
    final bytes = await _derive(password, recipe);
    return BackupKey._(recipe, bytes);
  }

  // By itself, so that the thread gets nothing else with it.
  static Future<Uint8List> _derive(String password, KeyRecipe recipe) =>
      Isolate.run(() async {
        final key =
            await DartArgon2id(
              parallelism: recipe.lanes,
              memory: recipe.memoryKib,
              iterations: recipe.passes,
              hashLength: _keyBytes,
              // This is a thread of its own already.
              maxIsolates: 0,
            ).deriveKey(
              secretKey: SecretKey(utf8.encode(password)),
              nonce: _bytesOf(recipe.salt),
            );
        return Uint8List.fromList(await key.extractBytes());
      }, debugName: 'password to key');

  final KeyRecipe recipe;
  final Uint8List _bytes;

  /// To be locked by Android before it is stored.
  Uint8List toStored() =>
      utf8.encode(jsonEncode({...recipe.toJson(), 'key': _hex(_bytes)}));

  bool isSame(BackupKey other) =>
      recipe == other.recipe && _hex(_bytes) == _hex(other._bytes);

  /// The key itself never.
  @override
  String toString() => 'BackupKey';
}

/// Locks or opens the database part of one file, piece by piece, so that a big
/// one needs no more memory than a small one.
///
/// While opening, nothing that [add] gave is worth anything before [isGenuine]
/// said yes.
final class DatabaseLock {
  /// [readable] is all that stands before the database part. It is not locked,
  /// but it can't be changed without [isGenuine] saying no.
  DatabaseLock.closing(BackupKey key, String nonce, List<int> readable)
    : this._(key, nonce, readable, isEncrypting: true);

  DatabaseLock.opening(BackupKey key, String nonce, List<int> readable)
    : this._(key, nonce, readable, isEncrypting: false);

  DatabaseLock._(
    BackupKey key,
    String nonce,
    List<int> readable, {
    required bool isEncrypting,
  }) {
    _state.initializeSync(
      isEncrypting: isEncrypting,
      secretKey: SecretKeyData(key._bytes),
      nonce: _bytesOf(nonce),
      aad: readable,
    );
  }

  final _state = const DartChacha20.poly1305Aead().newState();

  /// 12 random bytes as 24 signs, for one file only.
  static String newNonce() => _hex(_random(_nonceBytes));

  static bool isNonce(String text) => _isHex(text, _nonceBytes);

  /// Changes [part] itself and returns it.
  Uint8List add(Uint8List part) {
    _state.convertChunkSync(part, possibleBuffer: part);
    return part;
  }

  /// Call it once, after the last part.
  List<int> tag() {
    _state.convertSync(const []);
    return _state.mac.bytes;
  }

  /// Whether nothing was changed, and the key is the right one: nobody can tell
  /// one from the other. Call it once, after the last part.
  bool isGenuine(List<int> tag) => Mac(this.tag()) == Mac(tag);
}

final _secure = Random.secure();

Uint8List _random(int bytes) =>
    Uint8List.fromList([for (var i = 0; i < bytes; i++) _secure.nextInt(256)]);

String _hex(List<int> bytes) =>
    [for (final it in bytes) it.toRadixString(16).padLeft(2, '0')].join();

bool _isHex(String text, int bytes) =>
    text.length == 2 * bytes && RegExp(r'^[0-9a-f]*$').hasMatch(text);

Uint8List _bytesOf(String hex) => Uint8List.fromList([
  for (var i = 0; i < hex.length; i += 2)
    int.parse(hex.substring(i, i + 2), radix: 16),
]);
