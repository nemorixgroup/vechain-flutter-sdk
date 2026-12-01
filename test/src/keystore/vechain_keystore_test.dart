import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vechain_flutter_sdk/vechain_flutter_sdk.dart';

import '../../support/keystore_vectors.dart';

// ---- Helpers ----

/// Scrypt with the official parameters takes seconds in pure Dart.
const _slow = Timeout(Duration(minutes: 3));

/// A light scrypt cost, so most tests run fast.
const _lightN = 1024;

const _password = 'password bla bla bla';

/// Decodes a hex constant into bytes.
Uint8List _hex(String hex) => VeChainHex.decode(hex);

/// The official vechain-sdk-js test key pair.
VeChainKeyPair _keyPair() =>
    VeChainKeyPair.fromPrivateKey(_hex(vechainKeystoreVector.privateKey));

/// A keystore of [_keyPair] with light scrypt parameters.
Future<VeChainKeystore> _lightKeystore({String password = _password}) =>
    VeChainKeystore.encryptWith(
      _keyPair(),
      password,
      salt: _hex(vechainKeystoreSalt),
      iv: _hex(vechainKeystoreIv),
      id: vechainKeystoreId,
      n: _lightN,
    );

/// A deep copy of [json] with [change] applied.
Map<String, dynamic> _mutate(
  Map<String, dynamic> json,
  void Function(Map<String, dynamic> copy) change,
) {
  final copy = jsonDecode(jsonEncode(json)) as Map<String, dynamic>;
  change(copy);
  return copy;
}

/// The `crypto` object of a keystore [json].
Map<String, dynamic> _crypto(Map<String, dynamic> json) =>
    json['crypto'] as Map<String, dynamic>;

/// The `kdfparams` object of a keystore [json].
Map<String, dynamic> _kdfParams(Map<String, dynamic> json) =>
    _crypto(json)['kdfparams'] as Map<String, dynamic>;

/// Matches a [VeChainKeystoreException] whose message contains [text].
Matcher _throwsKeystore(String text) => throwsA(
      isA<VeChainKeystoreException>().having(
        (e) => e.message,
        'message',
        contains(text),
      ),
    );

void main() {
  late Map<String, dynamic> lightJson;

  setUpAll(() async {
    lightJson = (await _lightKeystore()).toJson();
  });

  // ---- Official VeChain parameters ----

  group('VeChain vector (official scrypt parameters)', () {
    test(
      'encryptWith produces the expected keystore byte by byte',
      () async {
        final keystore = await VeChainKeystore.encryptWith(
          _keyPair(),
          vechainKeystoreVector.password,
          salt: _hex(vechainKeystoreSalt),
          iv: _hex(vechainKeystoreIv),
          id: vechainKeystoreId,
        );

        expect(keystore.toJson(), jsonDecode(vechainKeystoreVector.json));
      },
      timeout: _slow,
    );

    test(
      'decrypt recovers the official key and address',
      () async {
        final keystore = VeChainKeystore.parse(vechainKeystoreVector.json);
        final keyPair = await keystore.decrypt(vechainKeystoreVector.password);

        expect(keyPair.privateKey, _hex(vechainKeystoreVector.privateKey));
        expect(
          keyPair.address,
          VeChainAddress.parse(vechainKeystoreVector.address),
        );
      },
      timeout: _slow,
    );

    test(
      'encrypt uses the official format and random salt, IV and id',
      () async {
        final first = await VeChainKeystore.encrypt(_keyPair(), _password);
        final second = await VeChainKeystore.encrypt(_keyPair(), _password);
        final json = first.toJson();
        final kdfParams = _kdfParams(json);

        expect(json['version'], 3);
        expect(_crypto(json)['cipher'], 'aes-128-ctr');
        expect(_crypto(json)['kdf'], 'scrypt');
        expect(kdfParams['n'], 131072);
        expect(kdfParams['r'], 8);
        expect(kdfParams['p'], 1);
        expect(kdfParams['dklen'], 32);
        expect((kdfParams['salt'] as String).length, 64);
        expect(json['address'], '769e8aa372c8309c834ea6749b88861ff73581ff');
        expect(
          first.id,
          matches(
            RegExp(
              r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
            ),
          ),
        );

        // Same key, same password, different keystores.
        expect(second.id, isNot(first.id));
        expect(_kdfParams(second.toJson())['salt'], isNot(kdfParams['salt']));
        expect(second.toJsonString(), isNot(first.toJsonString()));

        final keyPair = await first.decrypt(_password);
        expect(keyPair.address, _keyPair().address);
      },
      timeout: _slow,
    );
  });

  // ---- go-ethereum vectors ----

  group('go-ethereum vectors', () {
    test(
      'decrypts the PBKDF2 vector',
      () async {
        final keystore = VeChainKeystore.parse(gethPbkdf2Vector.json);
        final keyPair = await keystore.decrypt(gethPbkdf2Vector.password);

        expect(keystore.kdf, 'pbkdf2');
        expect(keystore.address, isNull);
        expect(keyPair.privateKey, _hex(gethPbkdf2Vector.privateKey));
        expect(
          keyPair.address,
          VeChainAddress.parse(gethPbkdf2Vector.address),
        );
      },
      timeout: _slow,
    );

    test(
      'decrypts the scrypt vector',
      () async {
        final keystore = VeChainKeystore.parse(gethScryptVector.json);
        final keyPair = await keystore.decrypt(gethScryptVector.password);

        expect(keystore.kdf, 'scrypt');
        expect(keyPair.privateKey, _hex(gethScryptVector.privateKey));
        expect(
          keyPair.address,
          VeChainAddress.parse(gethScryptVector.address),
        );
      },
      timeout: _slow,
    );

    test('rejects the 31-byte key vector', () {
      expect(
        () => VeChainKeystore.parse(geth31ByteKeyJson),
        _throwsKeystore('"ciphertext" must be 32 bytes, got 31'),
      );
    });

    test('rejects the 30-byte key vector', () {
      expect(
        () => VeChainKeystore.parse(geth30ByteKeyJson),
        _throwsKeystore('"ciphertext" must be 32 bytes, got 30'),
      );
    });
  });

  // ---- Round trip ----

  group('round trip', () {
    test('parse(toJsonString) decrypts to the same key pair', () async {
      final keystore = await _lightKeystore();
      final restored = VeChainKeystore.parse(keystore.toJsonString());
      final keyPair = await restored.decrypt(_password);

      expect(restored.id, keystore.id);
      expect(restored.address, keystore.address);
      expect(keyPair.privateKey, _keyPair().privateKey);
    });

    test('a keystore without an address still decrypts', () async {
      final json = _mutate(lightJson, (copy) => copy.remove('address'));
      final keystore = VeChainKeystore.fromJson(json);

      expect(keystore.address, isNull);
      expect(keystore.toJson().containsKey('address'), isFalse);
      expect((await keystore.decrypt(_password)).address, _keyPair().address);
    });

    test('accepts an address with 0x and checksum', () {
      final json = _mutate(
        lightJson,
        (copy) => copy['address'] = vechainKeystoreVector.address,
      );

      final keystore = VeChainKeystore.fromJson(json);

      expect(keystore.address, _keyPair().address);
    });

    test('accepts "Crypto" with a capital C', () async {
      final json = _mutate(
        lightJson,
        (copy) => copy['Crypto'] = copy.remove('crypto'),
      );

      final keyPair = await VeChainKeystore.fromJson(json).decrypt(_password);

      expect(keyPair.address, _keyPair().address);
    });

    test('accepts an empty password', () async {
      final keystore = await _lightKeystore(password: '');

      expect((await keystore.decrypt('')).address, _keyPair().address);
    });
  });

  // ---- Decryption failures ----

  group('decrypt failures', () {
    test('a wrong password throws (official case)', () async {
      final keystore = VeChainKeystore.fromJson(lightJson);

      await expectLater(
        keystore.decrypt('WRONG_$_password'),
        _throwsKeystore('wrong password or corrupted keystore'),
      );
    });

    test('a modified ciphertext throws', () async {
      final json = _mutate(lightJson, (copy) {
        final ciphertext = _crypto(copy)['ciphertext'] as String;
        _crypto(copy)['ciphertext'] =
            '${ciphertext.substring(0, 63)}${ciphertext.endsWith('0') ? '1' : '0'}';
      });

      await expectLater(
        VeChainKeystore.fromJson(json).decrypt(_password),
        _throwsKeystore('wrong password or corrupted keystore'),
      );
    });

    test('an address of another account throws', () async {
      final json = _mutate(
        lightJson,
        (copy) => copy['address'] = 'd989829d88b0ed1b06edf5c50174ecfa64f14a64',
      );

      await expectLater(
        VeChainKeystore.fromJson(json).decrypt(_password),
        _throwsKeystore('does not match the keystore address'),
      );
    });

    test('a non-ASCII password throws', () async {
      final keystore = VeChainKeystore.fromJson(lightJson);

      await expectLater(
        keystore.decrypt('contraseña'),
        _throwsKeystore('only ASCII characters are supported'),
      );
    });
  });

  // ---- Encryption failures ----

  group('encryptWith failures', () {
    test('a non-ASCII password throws', () async {
      await expectLater(
        _lightKeystore(password: 'contraseña'),
        _throwsKeystore('only ASCII characters are supported'),
      );
    });

    test('an empty salt throws', () async {
      await expectLater(
        VeChainKeystore.encryptWith(
          _keyPair(),
          _password,
          salt: Uint8List(0),
          iv: _hex(vechainKeystoreIv),
          id: vechainKeystoreId,
          n: _lightN,
        ),
        _throwsKeystore('Invalid salt'),
      );
    });

    test('an IV that is not 16 bytes throws', () async {
      await expectLater(
        VeChainKeystore.encryptWith(
          _keyPair(),
          _password,
          salt: _hex(vechainKeystoreSalt),
          iv: Uint8List(15),
          id: vechainKeystoreId,
          n: _lightN,
        ),
        _throwsKeystore('expected 16 bytes, got 15'),
      );
    });

    test('scrypt parameters above the limits throw', () async {
      await expectLater(
        VeChainKeystore.encryptWith(
          _keyPair(),
          _password,
          salt: _hex(vechainKeystoreSalt),
          iv: _hex(vechainKeystoreIv),
          id: vechainKeystoreId,
          n: 1 << 19,
        ),
        _throwsKeystore('more than 256 MiB'),
      );
    });
  });

  // ---- Parsing ----

  group('parse and fromJson', () {
    test('rejects text that is not JSON', () {
      expect(
        () => VeChainKeystore.parse('not json'),
        _throwsKeystore('not valid JSON'),
      );
    });

    test('rejects JSON that is not an object', () {
      expect(
        () => VeChainKeystore.parse('[1, 2, 3]'),
        _throwsKeystore('must be an object'),
      );
    });

    test('rejects version 4 (official case)', () {
      final json = _mutate(lightJson, (copy) => copy['version'] = 4);

      expect(
        () => VeChainKeystore.fromJson(json),
        _throwsKeystore('only version 3'),
      );
    });

    test('rejects an id that is not a string', () {
      final json = _mutate(lightJson, (copy) => copy['id'] = 1);

      expect(
        () => VeChainKeystore.fromJson(json),
        _throwsKeystore('"id" must be a string'),
      );
    });

    test('rejects a malformed address', () {
      final json = _mutate(lightJson, (copy) => copy['address'] = '0x1234');

      expect(
        () => VeChainKeystore.fromJson(json),
        _throwsKeystore('"address" is not a valid address'),
      );
    });

    test('rejects a missing crypto object', () {
      final json = _mutate(lightJson, (copy) => copy.remove('crypto'));

      expect(
        () => VeChainKeystore.fromJson(json),
        _throwsKeystore('"crypto" must be an object'),
      );
    });

    test('rejects another cipher', () {
      final json = _mutate(
        lightJson,
        (copy) => _crypto(copy)['cipher'] = 'aes-128-cbc',
      );

      expect(
        () => VeChainKeystore.fromJson(json),
        _throwsKeystore('only the aes-128-ctr cipher'),
      );
    });

    test('rejects another KDF', () {
      final json = _mutate(
        lightJson,
        (copy) => _crypto(copy)['kdf'] = 'argon2',
      );

      expect(
        () => VeChainKeystore.fromJson(json),
        _throwsKeystore('only the scrypt and pbkdf2 KDFs'),
      );
    });

    test('rejects a dklen other than 32', () {
      final json = _mutate(lightJson, (copy) => _kdfParams(copy)['dklen'] = 64);

      expect(
        () => VeChainKeystore.fromJson(json),
        _throwsKeystore('"dklen" must be 32'),
      );
    });

    test('rejects an IV that is not 16 bytes', () {
      final json = _mutate(lightJson, (copy) {
        final cipherParams =
            _crypto(copy)['cipherparams'] as Map<String, dynamic>;
        cipherParams['iv'] = '0001';
      });

      expect(
        () => VeChainKeystore.fromJson(json),
        _throwsKeystore('"iv" must be 16 bytes, got 2'),
      );
    });

    test('rejects a MAC that is not 32 bytes', () {
      final json = _mutate(lightJson, (copy) => _crypto(copy)['mac'] = 'ab');

      expect(
        () => VeChainKeystore.fromJson(json),
        _throwsKeystore('"mac" must be 32 bytes, got 1'),
      );
    });

    test('rejects a field that is not hex', () {
      final json = _mutate(lightJson, (copy) => _crypto(copy)['mac'] = 'zz');

      expect(
        () => VeChainKeystore.fromJson(json),
        _throwsKeystore('"mac" is not valid hex'),
      );
    });

    test('rejects an empty salt', () {
      final json = _mutate(lightJson, (copy) => _kdfParams(copy)['salt'] = '');

      expect(
        () => VeChainKeystore.fromJson(json),
        _throwsKeystore('"salt" must not be empty'),
      );
    });
  });

  // ---- KDF safety limits ----

  group('KDF parameters', () {
    test('rejects a scrypt n that is not a power of 2', () {
      final json = _mutate(lightJson, (copy) => _kdfParams(copy)['n'] = 1000);

      expect(
        () => VeChainKeystore.fromJson(json),
        _throwsKeystore('"n" must be a power of 2'),
      );
    });

    test('rejects a scrypt r of 0', () {
      final json = _mutate(lightJson, (copy) => _kdfParams(copy)['r'] = 0);

      expect(
        () => VeChainKeystore.fromJson(json),
        _throwsKeystore('"r" and "p" must be at least 1'),
      );
    });

    test('rejects a scrypt p above 16', () {
      final json = _mutate(lightJson, (copy) => _kdfParams(copy)['p'] = 17);

      expect(
        () => VeChainKeystore.fromJson(json),
        _throwsKeystore('"p" is above the limit of 16'),
      );
    });

    test('rejects scrypt parameters that need more than 256 MiB', () {
      final json =
          _mutate(lightJson, (copy) => _kdfParams(copy)['n'] = 1 << 30);

      expect(
        () => VeChainKeystore.fromJson(json),
        _throwsKeystore('more than 256 MiB'),
      );
    });

    test('accepts the go-ethereum standard scrypt parameters', () {
      final json = _mutate(
        lightJson,
        (copy) => _kdfParams(copy)['n'] = 1 << 18,
      );

      expect(VeChainKeystore.fromJson(json).kdf, 'scrypt');
    });

    test('rejects a PBKDF2 PRF other than hmac-sha256', () {
      final json = _mutate(
        jsonDecode(gethPbkdf2Vector.json) as Map<String, dynamic>,
        (copy) => _kdfParams(copy)['prf'] = 'hmac-sha512',
      );

      expect(
        () => VeChainKeystore.fromJson(json),
        _throwsKeystore('PBKDF2 must use hmac-sha256'),
      );
    });

    test('rejects more PBKDF2 iterations than the limit', () {
      final json = _mutate(
        jsonDecode(gethPbkdf2Vector.json) as Map<String, dynamic>,
        (copy) => _kdfParams(copy)['c'] = 1048577,
      );

      expect(
        () => VeChainKeystore.fromJson(json),
        _throwsKeystore('PBKDF2 "c" must be between 1 and 1048576'),
      );
    });
  });

  // ---- isValid ----

  group('isValid', () {
    test('is true for a supported keystore', () {
      expect(VeChainKeystore.isValid(gethPbkdf2Vector.json), isTrue);
      expect(VeChainKeystore.isValid(jsonEncode(lightJson)), isTrue);
    });

    test('is false for an invalid keystore (official case)', () {
      final json = _mutate(lightJson, (copy) => copy['version'] = 4);

      expect(VeChainKeystore.isValid(jsonEncode(json)), isFalse);
      expect(VeChainKeystore.isValid('not json'), isFalse);
    });
  });

  // ---- Secret protection ----

  group('secret protection', () {
    test('toString shows only the id and the address', () async {
      final keystore = await _lightKeystore();

      expect(
        keystore.toString(),
        'VeChainKeystore(id: $vechainKeystoreId, '
        'address: ${vechainKeystoreVector.address})',
      );
    });

    test('the JSON never contains the private key', () async {
      final json = (await _lightKeystore()).toJsonString();
      final privateKey = vechainKeystoreVector.privateKey.substring(2);

      expect(json.contains(privateKey), isFalse);
      expect(json.contains(_password), isFalse);
    });
  });
}
