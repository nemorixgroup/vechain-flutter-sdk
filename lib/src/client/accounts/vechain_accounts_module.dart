import 'dart:typed_data';

import 'package:vechain_flutter_sdk/src/address/vechain_address.dart';
import 'package:vechain_flutter_sdk/src/client/accounts/vechain_account.dart';
import 'package:vechain_flutter_sdk/src/client/vechain_revision.dart';
import 'package:vechain_flutter_sdk/src/client/vechain_thor_client.dart';
import 'package:vechain_flutter_sdk/src/codec/vechain_hex.dart';
import 'package:vechain_flutter_sdk/src/exceptions/vechain_codec_exception.dart';
import 'package:vechain_flutter_sdk/src/exceptions/vechain_thor_exception.dart';

/// Reads accounts from a VeChainThor node: balances, contract bytecode
/// and contract storage.
///
/// Why this exists: these are the first typed reads of the SDK. Each
/// method builds the right request, validates the node's answer and
/// returns Dart types (`BigInt`, `Uint8List`) instead of raw JSON.
///
/// Get it from a client as `client.accounts`; do not create it
/// directly.
///
/// Every method takes an optional [VeChainRevision] to read the account
/// as it was at another block (the node uses `best` when it is omitted).
/// [VeChainRevision.next] is not allowed here, because the node rejects
/// it for account reads.
///
/// Example:
/// ```dart
/// final client = VeChainThorClient(VeChainNetwork.testnet);
/// final account = await client.accounts.getAccount(address);
/// print(VeChainUnits.format(account.balance));
/// ```
///
/// See:
/// - https://github.com/vechain/thor/blob/master/api/doc/thor.yaml
/// - https://github.com/vechain/vechain-sdk-js/blob/main/packages/network/src/thor-client/accounts/AccountsModule.ts
class VeChainAccountsModule {
  /// Creates the module for a client. Apps use
  /// `VeChainThorClient.accounts` instead of calling this.
  VeChainAccountsModule(this._client);

  /// The length of a storage key and of a storage value, in bytes.
  static const int storageSlotLength = 32;

  final VeChainThorClient _client;

  /// Returns the VET balance, VTHO balance and contract flag of
  /// [address] (`GET /accounts/{address}`).
  ///
  /// Throws an [ArgumentError] if [revision] is [VeChainRevision.next],
  /// and a [VeChainThorException] if the request fails or the answer is
  /// malformed. A revision that does not exist is an HTTP 400 from the
  /// node.
  ///
  /// Example:
  /// ```dart
  /// final account = await client.accounts.getAccount(address);
  /// ```
  Future<VeChainAccount> getAccount(
    VeChainAddress address, {
    VeChainRevision? revision,
  }) async {
    final json = await _client.get(
      _path(address),
      query: _query(revision),
    );
    if (json is! Map<String, dynamic>) {
      throw const VeChainThorException(
        'Invalid response: the account is not a JSON object.',
        type: VeChainThorErrorType.invalidResponse,
      );
    }
    return VeChainAccount.fromJson(json);
  }

  /// Returns the bytecode of the contract at [address]
  /// (`GET /accounts/{address}/code`), or empty bytes if [address] is not
  /// a contract.
  ///
  /// Throws an [ArgumentError] if [revision] is [VeChainRevision.next],
  /// and a [VeChainThorException] if the request fails or the answer is
  /// malformed.
  ///
  /// Example:
  /// ```dart
  /// final code = await client.accounts.getCode(contract);
  /// print(code.isEmpty ? 'not a contract' : '${code.length} bytes');
  /// ```
  Future<Uint8List> getCode(
    VeChainAddress address, {
    VeChainRevision? revision,
  }) async {
    final json = await _client.get(
      '${_path(address)}/code',
      query: _query(revision),
    );
    return _readHexField(json, 'code');
  }

  /// Returns the 32-byte value stored at [key] in the contract at
  /// [address] (`GET /accounts/{address}/storage/{key}`).
  ///
  /// [key] must be exactly 32 bytes. A position that was never written
  /// returns 32 zero bytes.
  ///
  /// Throws an [ArgumentError] if [key] is not 32 bytes or [revision] is
  /// [VeChainRevision.next], and a [VeChainThorException] if the request
  /// fails or the answer is malformed.
  ///
  /// Example:
  /// ```dart
  /// final value = await client.accounts.getStorage(
  ///   contract,
  ///   Uint8List(32), // slot 0
  /// );
  /// ```
  Future<Uint8List> getStorage(
    VeChainAddress address,
    Uint8List key, {
    VeChainRevision? revision,
  }) async {
    if (key.length != storageSlotLength) {
      throw ArgumentError.value(
        key.length,
        'key',
        'must be $storageSlotLength bytes',
      );
    }
    final json = await _client.get(
      '${_path(address)}/storage/${VeChainHex.encode(key)}',
      query: _query(revision),
    );
    return _readHexField(json, 'value', length: storageSlotLength);
  }

  // ---- Private helpers ----

  /// The account path, with the address in lowercase.
  static String _path(VeChainAddress address) =>
      '/accounts/${address.toString().toLowerCase()}';

  /// The query for [revision]; account reads reject `next`.
  static Map<String, String>? _query(VeChainRevision? revision) {
    if (revision == null) return null;
    if (revision.isNext) {
      throw ArgumentError.value(
        revision,
        'revision',
        'next is not allowed for account reads',
      );
    }
    return {'revision': revision.value};
  }

  /// Decodes the hex string in [field] of [json], optionally checking
  /// its [length] in bytes.
  static Uint8List _readHexField(
    Object? json,
    String field, {
    int? length,
  }) {
    final value = json is Map<String, dynamic> ? json[field] : null;
    final bytes = value is String ? _tryDecode(value) : null;
    if (bytes == null) {
      throw VeChainThorException(
        'Invalid response: "$field" is not a hex string.',
        type: VeChainThorErrorType.invalidResponse,
      );
    }
    if (length != null && bytes.length != length) {
      throw VeChainThorException(
        'Invalid response: "$field" must be $length bytes, got '
        '${bytes.length}.',
        type: VeChainThorErrorType.invalidResponse,
      );
    }
    return bytes;
  }

  /// [value] decoded from hex, or null if it is not valid hex.
  static Uint8List? _tryDecode(String value) {
    try {
      return VeChainHex.decode(value);
    } on VeChainCodecException {
      return null;
    }
  }
}
