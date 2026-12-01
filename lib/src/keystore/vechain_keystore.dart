import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:meta/meta.dart';
import 'package:pointycastle/api.dart';
import 'package:pointycastle/block/aes.dart';
import 'package:pointycastle/digests/sha256.dart';
import 'package:pointycastle/key_derivators/api.dart';
import 'package:pointycastle/key_derivators/pbkdf2.dart';
import 'package:pointycastle/key_derivators/scrypt.dart';
import 'package:pointycastle/macs/hmac.dart';
import 'package:pointycastle/stream/ctr.dart';
import 'package:vechain_flutter_sdk/src/address/vechain_address.dart';
import 'package:vechain_flutter_sdk/src/codec/vechain_hex.dart';
import 'package:vechain_flutter_sdk/src/crypto/vechain_hash.dart';
import 'package:vechain_flutter_sdk/src/crypto/vechain_keypair.dart';
import 'package:vechain_flutter_sdk/src/crypto/vechain_secp256k1.dart';
import 'package:vechain_flutter_sdk/src/exceptions/vechain_address_exception.dart';
import 'package:vechain_flutter_sdk/src/exceptions/vechain_codec_exception.dart';
import 'package:vechain_flutter_sdk/src/exceptions/vechain_keystore_exception.dart';

/// A password-encrypted private key in the Web3 Secret Storage format,
/// version 3, the keystore format used by VeChain.
///
/// Why this exists: an app has to keep the user's private key on the
/// device between sessions, and storing it in plain text would expose
/// it to anyone who can read the device's storage. A keystore holds only
/// the encrypted key; the password is needed every time the key is
/// used.
///
/// How it works:
///
/// 1. The password and a random 32-byte salt go through scrypt
///    (`N = 131072`, `r = 8`, `p = 1`, the official VeChain SDK values)
///    to produce a 32-byte derived key.
/// 2. The first 16 bytes of the derived key encrypt the private key with
///    AES-128-CTR and a random 16-byte IV.
/// 3. The MAC, `keccak256(derivedKey[16..31] ++ ciphertext)`, detects a
///    wrong password or a modified file before anything is decrypted.
///
/// Design decisions:
///
/// - [encrypt] and [decrypt] return a `Future` and run the key
///   derivation in a separate isolate with `Isolate.run`. Scrypt needs
///   about 128 MiB of memory and can take seconds on a phone; running it
///   on the main isolate would freeze the UI.
/// - Encryption always uses scrypt with the official parameters.
///   Decryption also accepts PBKDF2 (`hmac-sha256`), which the
///   specification requires from every compliant implementation.
/// - Passwords must be ASCII. Wallets disagree on how to normalize other
///   characters (NFKC, NFC or none), and only ASCII gives the same bytes
///   in all of them.
/// - Decryption rejects KDF parameters that would need more than 256 MiB
///   of memory (the go-ethereum standard keystore), more than 16
///   parallel scrypt lanes, or more than 1,048,576 PBKDF2 iterations, so
///   a malicious file cannot exhaust the device.
/// - The MAC is compared in constant time, the decrypted key must be a
///   valid 32-byte secp256k1 key, and when the keystore has an address,
///   it must match the decrypted key.
/// - Temporary buffers (derived key, password bytes, plain private key)
///   are overwritten with zeros after use. This is best effort: Dart
///   cannot guarantee that no other copy remains in memory.
///
/// Example:
/// ```dart
/// final keyPair = VeChainKeyPair.generate();
/// final keystore = await VeChainKeystore.encrypt(keyPair, 'my password');
/// final json = keystore.toJsonString(); // store this
///
/// final restored = VeChainKeystore.parse(json);
/// final decrypted = await restored.decrypt('my password');
/// print(decrypted.address == keyPair.address); // true
/// ```
///
/// See:
/// - https://ethereum.org/en/developers/docs/data-structures-and-encoding/web3-secret-storage/
/// - https://github.com/vechain/vechain-sdk-js/blob/main/packages/core/src/keystore/keystore.ts
@immutable
class VeChainKeystore {
  const VeChainKeystore._({
    required this.id,
    required this.address,
    required Uint8List iv,
    required Uint8List ciphertext,
    required _KdfParams kdfParams,
    required Uint8List mac,
  })  : _iv = iv,
        _ciphertext = ciphertext,
        _kdfParams = kdfParams,
        _mac = mac;

  /// Reads a keystore from its JSON text.
  ///
  /// Throws a [VeChainKeystoreException] if [json] is not a valid JSON
  /// object or not a supported keystore (see [VeChainKeystore.fromJson]).
  ///
  /// Example:
  /// ```dart
  /// final keystore = VeChainKeystore.parse(storedJson);
  /// ```
  factory VeChainKeystore.parse(String json) {
    final Object? decoded;
    try {
      decoded = jsonDecode(json);
    } on FormatException {
      throw const VeChainKeystoreException('Invalid keystore: not valid JSON.');
    }
    if (decoded is! Map<String, dynamic>) {
      throw const VeChainKeystoreException(
        'Invalid keystore: the JSON must be an object.',
      );
    }
    return VeChainKeystore.fromJson(decoded);
  }

  /// Reads a keystore from a decoded JSON object.
  ///
  /// Only version 3 keystores with the `aes-128-ctr` cipher, a 32-byte
  /// derived key, and the `scrypt` or `pbkdf2` (`hmac-sha256`) KDF are
  /// accepted. The `address` field is optional.
  ///
  /// Throws a [VeChainKeystoreException] if a field is missing, malformed
  /// or unsupported, or if the KDF parameters are above the safety
  /// limits.
  ///
  /// Example:
  /// ```dart
  /// final keystore = VeChainKeystore.fromJson(
  ///   jsonDecode(storedJson) as Map<String, dynamic>,
  /// );
  /// ```
  factory VeChainKeystore.fromJson(Map<String, dynamic> json) {
    // ---- Header ----
    if (json['version'] != version) {
      throw const VeChainKeystoreException(
        'Unsupported keystore: only version 3 is supported.',
      );
    }
    final id = json['id'];
    if (id is! String) {
      throw const VeChainKeystoreException(
        'Invalid keystore: "id" must be a string.',
      );
    }
    final address = _readAddress(json['address']);

    // ---- Cipher ----
    // Version 1 files used "Crypto"; JSON decoders like Go's accept both.
    final crypto = _readMap(json['crypto'] ?? json['Crypto'], 'crypto');
    if (_readString(crypto, 'cipher').toLowerCase() != cipher) {
      throw const VeChainKeystoreException(
        'Unsupported keystore: only the aes-128-ctr cipher is supported.',
      );
    }
    final cipherParams = _readMap(crypto['cipherparams'], 'cipherparams');
    final iv = _readHex(cipherParams, 'iv', length: ivLength);
    final ciphertext = _readHex(
      crypto,
      'ciphertext',
      length: VeChainSecp256k1.privateKeyLength,
    );
    final mac = _readHex(crypto, 'mac', length: VeChainHash.hashLength);

    // ---- Key derivation ----
    final kdfParams = _readMap(crypto['kdfparams'], 'kdfparams');
    if (_readInt(kdfParams, 'dklen') != derivedKeyLength) {
      throw const VeChainKeystoreException(
        'Unsupported keystore: "dklen" must be 32.',
      );
    }
    final salt = _readHex(kdfParams, 'salt');
    if (salt.isEmpty) {
      throw const VeChainKeystoreException(
        'Invalid keystore: "salt" must not be empty.',
      );
    }

    final _KdfParams kdf;
    switch (_readString(crypto, 'kdf').toLowerCase()) {
      case _scrypt:
        final n = _readInt(kdfParams, 'n');
        final r = _readInt(kdfParams, 'r');
        final p = _readInt(kdfParams, 'p');
        _checkScryptParams(n, r, p);
        kdf = _KdfParams.scrypt(salt: salt, n: n, r: r, p: p);
      case _pbkdf2:
        if (_readString(kdfParams, 'prf').toLowerCase() != _hmacSha256) {
          throw const VeChainKeystoreException(
            'Unsupported keystore: PBKDF2 must use hmac-sha256.',
          );
        }
        final c = _readInt(kdfParams, 'c');
        if (c < 1 || c > maxPbkdf2Iterations) {
          throw const VeChainKeystoreException(
            'Unsupported keystore: PBKDF2 "c" must be between 1 and '
            '$maxPbkdf2Iterations.',
          );
        }
        kdf = _KdfParams.pbkdf2(salt: salt, c: c);
      default:
        throw const VeChainKeystoreException(
          'Unsupported keystore: only the scrypt and pbkdf2 KDFs are '
          'supported.',
        );
    }

    return VeChainKeystore._(
      id: id,
      address: address,
      iv: iv,
      ciphertext: ciphertext,
      kdfParams: kdf,
      mac: mac,
    );
  }

  // ---- Constants ----

  /// The only supported keystore version.
  static const int version = 3;

  /// The only supported cipher.
  static const String cipher = 'aes-128-ctr';

  /// The scrypt CPU and memory cost used for encryption (2^17), as in
  /// the official VeChain SDK.
  static const int scryptN = 131072;

  /// The scrypt block size used for encryption.
  static const int scryptR = 8;

  /// The scrypt parallelization used for encryption.
  static const int scryptP = 1;

  /// The length of the derived key, in bytes.
  static const int derivedKeyLength = 32;

  /// The length of the random salt used for encryption, in bytes.
  static const int saltLength = 32;

  /// The length of the AES-128-CTR initialization vector, in bytes.
  static const int ivLength = 16;

  /// The most memory a keystore's scrypt parameters may need, in bytes
  /// (256 MiB, the go-ethereum standard keystore).
  static const int maxScryptMemory = 256 * 1024 * 1024;

  /// The highest scrypt parallelization accepted.
  static const int maxScryptP = 16;

  /// The highest number of PBKDF2 iterations accepted.
  static const int maxPbkdf2Iterations = 1048576;

  static const String _scrypt = 'scrypt';
  static const String _pbkdf2 = 'pbkdf2';
  static const String _hmacSha256 = 'hmac-sha256';
  static const int _aesKeyLength = 16;

  // ---- Fields ----

  /// The keystore identifier, a UUID.
  final String id;

  /// The account address stored in the keystore, or null if the
  /// keystore has none.
  ///
  /// It is readable without the password.
  final VeChainAddress? address;

  final Uint8List _iv;
  final Uint8List _ciphertext;
  final _KdfParams _kdfParams;
  final Uint8List _mac;

  /// The key derivation function: `scrypt` or `pbkdf2`.
  String get kdf => _kdfParams.name;

  // ---- Encryption ----

  /// Encrypts the private key of [keyPair] with [password].
  ///
  /// Uses scrypt with the official VeChain parameters, a random salt, a
  /// random IV and a random UUID, so encrypting the same key twice gives
  /// two different keystores. The key derivation runs in a separate
  /// isolate.
  ///
  /// Throws a [VeChainKeystoreException] if [password] contains a
  /// non-ASCII character.
  ///
  /// Example:
  /// ```dart
  /// final keystore = await VeChainKeystore.encrypt(keyPair, 'my password');
  /// ```
  static Future<VeChainKeystore> encrypt(
    VeChainKeyPair keyPair,
    String password,
  ) {
    final random = Random.secure();
    return encryptWith(
      keyPair,
      password,
      salt: _randomBytes(random, saltLength),
      iv: _randomBytes(random, ivLength),
      id: _uuidV4(random),
    );
  }

  /// Encrypts like [encrypt], but with a fixed [salt], [iv] and [id], and
  /// optional scrypt parameters [n], [r] and [p].
  ///
  /// Intended for tests only: deterministic inputs allow byte-by-byte
  /// comparison with known vectors, and lighter scrypt parameters keep
  /// tests fast. Apps must use [encrypt].
  ///
  /// Throws a [VeChainKeystoreException] if [password] is not ASCII,
  /// [salt] is empty, [iv] is not 16 bytes, or the scrypt parameters are
  /// invalid or above the safety limits.
  @visibleForTesting
  static Future<VeChainKeystore> encryptWith(
    VeChainKeyPair keyPair,
    String password, {
    required Uint8List salt,
    required Uint8List iv,
    required String id,
    int n = scryptN,
    int r = scryptR,
    int p = scryptP,
  }) async {
    // ---- Validation ----
    final passwordBytes = _encodePassword(password);
    if (salt.isEmpty) {
      throw const VeChainKeystoreException(
        'Invalid salt: it must not be empty.',
      );
    }
    if (iv.length != ivLength) {
      throw VeChainKeystoreException(
        'Invalid IV: expected $ivLength bytes, got ${iv.length}.',
      );
    }
    _checkScryptParams(n, r, p);
    final kdf = _KdfParams.scrypt(
      salt: Uint8List.fromList(salt),
      n: n,
      r: r,
      p: p,
    );

    // ---- Key derivation (separate isolate) ----
    final derivedKey = await Isolate.run(() => _deriveKey(kdf, passwordBytes));

    // ---- Encryption and MAC ----
    final privateKey = keyPair.privateKey;
    final ciphertext = _aesCtr(
      derivedKey.sublist(0, _aesKeyLength),
      iv,
      privateKey,
    );
    final mac = VeChainHash.keccak256Concat([
      derivedKey.sublist(_aesKeyLength, derivedKeyLength),
      ciphertext,
    ]);

    // Best effort: clear the secrets this isolate holds.
    _wipe(derivedKey);
    _wipe(passwordBytes);
    _wipe(privateKey);

    return VeChainKeystore._(
      id: id,
      address: keyPair.address,
      iv: Uint8List.fromList(iv),
      ciphertext: ciphertext,
      kdfParams: kdf,
      mac: mac,
    );
  }

  // ---- Decryption ----

  /// Decrypts this keystore with [password] and returns its key pair.
  ///
  /// The key derivation runs in a separate isolate.
  ///
  /// Throws a [VeChainKeystoreException] if [password] contains a
  /// non-ASCII character, if the password is wrong or the keystore was
  /// modified (MAC mismatch), if the decrypted bytes are not a valid
  /// private key, or if they do not match the keystore address.
  ///
  /// Example:
  /// ```dart
  /// final keyPair = await keystore.decrypt('my password');
  /// ```
  Future<VeChainKeyPair> decrypt(String password) async {
    final passwordBytes = _encodePassword(password);
    final kdf = _kdfParams;

    // ---- Key derivation (separate isolate) ----
    final derivedKey = await Isolate.run(() => _deriveKey(kdf, passwordBytes));
    _wipe(passwordBytes);

    // ---- Password check ----
    final expectedMac = VeChainHash.keccak256Concat([
      derivedKey.sublist(_aesKeyLength, derivedKeyLength),
      _ciphertext,
    ]);
    if (!_constantTimeEquals(expectedMac, _mac)) {
      _wipe(derivedKey);
      throw const VeChainKeystoreException(
        'Decryption failed: wrong password or corrupted keystore.',
      );
    }

    // ---- Decryption ----
    final privateKey = _aesCtr(
      derivedKey.sublist(0, _aesKeyLength),
      _iv,
      _ciphertext,
    );
    _wipe(derivedKey);
    if (!VeChainSecp256k1.isValidPrivateKey(privateKey)) {
      _wipe(privateKey);
      throw const VeChainKeystoreException(
        'Decryption failed: the keystore does not hold a valid private key.',
      );
    }
    final keyPair = VeChainKeyPair.fromPrivateKey(privateKey);
    _wipe(privateKey);

    // ---- Address check ----
    final storedAddress = address;
    if (storedAddress != null && keyPair.address != storedAddress) {
      throw const VeChainKeystoreException(
        'Decryption failed: the decrypted key does not match the keystore '
        'address.',
      );
    }
    return keyPair;
  }

  // ---- Validation ----

  /// Whether [json] is a keystore this SDK can read.
  ///
  /// Checks only the format; it does not check the password.
  ///
  /// Example:
  /// ```dart
  /// print(VeChainKeystore.isValid(storedJson)); // true
  /// ```
  static bool isValid(String json) {
    try {
      VeChainKeystore.parse(json);
      return true;
    } on VeChainKeystoreException {
      return false;
    }
  }

  // ---- Serialization ----

  /// The keystore as a JSON object, ready for `jsonEncode`.
  ///
  /// The address is written in lowercase without `0x`, as go-ethereum
  /// does.
  Map<String, dynamic> toJson() {
    final storedAddress = address;
    return <String, dynamic>{
      if (storedAddress != null)
        'address': storedAddress.toString().substring(2).toLowerCase(),
      'crypto': <String, dynamic>{
        'cipher': cipher,
        'cipherparams': <String, dynamic>{'iv': _toHex(_iv)},
        'ciphertext': _toHex(_ciphertext),
        'kdf': _kdfParams.name,
        'kdfparams': _kdfParams.toJson(),
        'mac': _toHex(_mac),
      },
      'id': id,
      'version': version,
    };
  }

  /// The keystore as JSON text, ready to store.
  String toJsonString() => jsonEncode(toJson());

  /// Shows only the id and the address.
  @override
  String toString() =>
      'VeChainKeystore(id: $id, address: ${address ?? 'none'})';

  // ---- Private helpers ----

  static Uint8List _deriveKey(_KdfParams kdf, Uint8List password) {
    if (kdf.name == _scrypt) {
      final scrypt = Scrypt()
        ..init(
          ScryptParameters(kdf.n!, kdf.r!, kdf.p!, derivedKeyLength, kdf.salt),
        );
      return scrypt.process(password);
    }
    final pbkdf2 = PBKDF2KeyDerivator(HMac(SHA256Digest(), 64))
      ..init(Pbkdf2Parameters(kdf.salt, kdf.c!, derivedKeyLength));
    return pbkdf2.process(password);
  }

  static Uint8List _aesCtr(Uint8List key, Uint8List iv, Uint8List input) {
    final ctr = CTRStreamCipher(AESEngine())
      ..init(true, ParametersWithIV<KeyParameter>(KeyParameter(key), iv));
    return ctr.process(input);
  }

  static void _checkScryptParams(int n, int r, int p) {
    // pointycastle throws an ArgumentError on these, so check them first.
    if (n < 2 || (n & (n - 1)) != 0) {
      throw const VeChainKeystoreException(
        'Invalid scrypt parameters: "n" must be a power of 2 greater than 1.',
      );
    }
    if (r < 1 || p < 1) {
      throw const VeChainKeystoreException(
        'Invalid scrypt parameters: "r" and "p" must be at least 1.',
      );
    }
    if (p > maxScryptP) {
      throw const VeChainKeystoreException(
        'Unsupported scrypt parameters: "p" is above the limit of '
        '$maxScryptP.',
      );
    }
    // Scrypt needs 128 * n * r bytes; checked without overflowing.
    if (r > maxScryptMemory ~/ 128 || n > maxScryptMemory ~/ (128 * r)) {
      throw const VeChainKeystoreException(
        'Unsupported scrypt parameters: they need more than 256 MiB of '
        'memory.',
      );
    }
  }

  static Uint8List _encodePassword(String password) {
    // Only ASCII gives the same bytes under NFKC, NFC or no normalization.
    if (password.codeUnits.any((unit) => unit > 0x7f)) {
      throw const VeChainKeystoreException(
        'Invalid password: only ASCII characters are supported, so the '
        'keystore opens the same way in every wallet.',
      );
    }
    return Uint8List.fromList(password.codeUnits);
  }

  static VeChainAddress? _readAddress(Object? value) {
    if (value == null || value == '') return null;
    if (value is! String) {
      throw const VeChainKeystoreException(
        'Invalid keystore: "address" must be a string.',
      );
    }
    final withPrefix =
        value.startsWith('0x') || value.startsWith('0X') ? value : '0x$value';
    try {
      return VeChainAddress.parse(withPrefix);
    } on VeChainAddressException {
      throw const VeChainKeystoreException(
        'Invalid keystore: "address" is not a valid address.',
      );
    }
  }

  static Map<String, dynamic> _readMap(Object? value, String name) {
    if (value is! Map<String, dynamic>) {
      throw VeChainKeystoreException(
        'Invalid keystore: "$name" must be an object.',
      );
    }
    return value;
  }

  static String _readString(Map<String, dynamic> map, String key) {
    final value = map[key];
    if (value is! String) {
      throw VeChainKeystoreException(
        'Invalid keystore: "$key" must be a string.',
      );
    }
    return value;
  }

  static int _readInt(Map<String, dynamic> map, String key) {
    final value = map[key];
    if (value is! int) {
      throw VeChainKeystoreException(
        'Invalid keystore: "$key" must be an integer.',
      );
    }
    return value;
  }

  static Uint8List _readHex(
    Map<String, dynamic> map,
    String key, {
    int? length,
  }) {
    final Uint8List bytes;
    try {
      bytes = VeChainHex.decode(_readString(map, key));
    } on VeChainCodecException {
      throw VeChainKeystoreException(
        'Invalid keystore: "$key" is not valid hex.',
      );
    }
    if (length != null && bytes.length != length) {
      throw VeChainKeystoreException(
        'Invalid keystore: "$key" must be $length bytes, got '
        '${bytes.length}.',
      );
    }
    return bytes;
  }

  static String _toHex(Uint8List bytes) =>
      VeChainHex.encode(bytes).substring(VeChainHex.prefix.length);

  static Uint8List _randomBytes(Random random, int length) =>
      Uint8List.fromList(
        List<int>.generate(length, (_) => random.nextInt(256)),
      );

  static String _uuidV4(Random random) {
    final bytes = _randomBytes(random, 16);
    // Version 4 in the high nibble of byte 6, RFC 4122 variant in byte 8.
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = _toHex(bytes);
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-'
        '${hex.substring(20)}';
  }

  static bool _constantTimeEquals(Uint8List a, Uint8List b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }

  static void _wipe(Uint8List bytes) => bytes.fillRange(0, bytes.length, 0);
}

/// The key derivation function of a keystore and its parameters.
@immutable
class _KdfParams {
  const _KdfParams.scrypt({
    required this.salt,
    required int this.n,
    required int this.r,
    required int this.p,
  })  : name = VeChainKeystore._scrypt,
        c = null;

  const _KdfParams.pbkdf2({required this.salt, required int this.c})
      : name = VeChainKeystore._pbkdf2,
        n = null,
        r = null,
        p = null;

  final String name;
  final Uint8List salt;
  final int? n;
  final int? r;
  final int? p;
  final int? c;

  Map<String, dynamic> toJson() {
    final saltHex = VeChainKeystore._toHex(salt);
    if (name == VeChainKeystore._scrypt) {
      return <String, dynamic>{
        'dklen': VeChainKeystore.derivedKeyLength,
        'n': n,
        'p': p,
        'r': r,
        'salt': saltHex,
      };
    }
    return <String, dynamic>{
      'c': c,
      'dklen': VeChainKeystore.derivedKeyLength,
      'prf': VeChainKeystore._hmacSha256,
      'salt': saltHex,
    };
  }
}
