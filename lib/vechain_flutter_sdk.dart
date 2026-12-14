// -------------------------------------
// ignore_for_file: directives_ordering

/// A native Flutter/Dart SDK for the VeChainThor blockchain.
///
/// Pure Dart, no platform channels.
library;

// ---- Phase 1: Foundations ----

export 'src/address/vechain_address.dart';
export 'src/codec/vechain_hex.dart';
export 'src/crypto/vechain_hash.dart';
export 'src/crypto/vechain_keypair.dart';
export 'src/crypto/vechain_signature.dart';
export 'src/exceptions/vechain_address_exception.dart';
export 'src/exceptions/vechain_codec_exception.dart';
export 'src/exceptions/vechain_crypto_exception.dart';
export 'src/exceptions/vechain_hdkey_exception.dart';
export 'src/exceptions/vechain_keystore_exception.dart';
export 'src/exceptions/vechain_mnemonic_exception.dart';
export 'src/exceptions/vechain_network_exception.dart';
export 'src/exceptions/vechain_thor_exception.dart';
export 'src/hdkey/vechain_hdkey.dart';
export 'src/keystore/vechain_keystore.dart';
export 'src/mnemonic/vechain_mnemonic.dart';
export 'src/network/vechain_network.dart';

// ---- Phase 2: Thor REST client ----
export 'src/client/accounts/vechain_account.dart';
export 'src/client/accounts/vechain_accounts_module.dart';
export 'src/client/vechain_revision.dart';
export 'src/client/vechain_thor_client.dart';
export 'src/units/vechain_units.dart';
