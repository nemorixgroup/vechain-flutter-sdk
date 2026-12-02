/// Phase 1 - 0.0.8-dev: Keystore (Web3 Secret Storage).
///
/// A keystore stores a private key encrypted with a password, so an app
/// can keep it on the device without ever writing the plain key. VeChain
/// uses Ethereum's keystore format (version 3) with scrypt and
/// AES-128-CTR.
///
/// // Full technical decisions:
/// https://github.com/nemorixgroup/VeChain-Knowledge-Base/tree/main/docs-sdk/phase-1/keystore
library;

import 'package:vechain_flutter_sdk/vechain_flutter_sdk.dart';

Future<void> keystoreExample() async {
  // Encrypt a key pair with a password. Scrypt runs in a separate
  // isolate, so a Flutter UI keeps responding while it works.
  final keyPair = VeChainKeyPair.generate();
  final keystore = await VeChainKeystore.encrypt(keyPair, 'my password');
  print('Keystore: $keystore');
  print('KDF: ${keystore.kdf}');

  // The JSON text is what an app stores; it never holds the plain key.
  final json = keystore.toJsonString();
  print('Valid keystore JSON: ${VeChainKeystore.isValid(json)}');

  // Later: read the stored JSON and decrypt it with the password.
  final restored = VeChainKeystore.parse(json);
  final decrypted = await restored.decrypt('my password');
  print('Same account: ${decrypted.address == keyPair.address}');

  // A wrong password is detected by the MAC before anything is
  // decrypted.
  try {
    await restored.decrypt('wrong password');
  } on VeChainKeystoreException catch (e) {
    print('Expected password error: ${e.message}');
  }

  // Only ASCII passwords are accepted, so the keystore opens the same
  // way in every wallet.
  try {
    await VeChainKeystore.encrypt(keyPair, 'contraseña');
  } on VeChainKeystoreException catch (e) {
    print('Expected ASCII error: ${e.message}');
  }
}
