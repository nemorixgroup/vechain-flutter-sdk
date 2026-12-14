import 'package:meta/meta.dart';
import 'package:vechain_flutter_sdk/src/exceptions/vechain_thor_exception.dart';
import 'package:vechain_flutter_sdk/src/units/vechain_units.dart';

/// The state of an account at a given block: its VET balance, its VTHO
/// balance (energy) and whether it is a smart contract.
///
/// Why this exists: `GET /accounts/{address}` returns both balances as
/// hexadecimal strings in wei. This class turns them into exact `BigInt`
/// values once, so an app never handles the raw strings or loses
/// precision with a `double`.
///
/// Both balances are in wei (18 decimals). Use [VeChainUnits.format] to
/// show them, for example `VeChainUnits.format(account.balance)`.
///
/// The VTHO balance is calculated by the node at the time of the block
/// queried, so it can change between blocks even without transactions.
///
/// Example:
/// ```dart
/// final account = await client.accounts.getAccount(address);
/// print(VeChainUnits.format(account.balance)); // VET
/// print(VeChainUnits.format(account.energy)); // VTHO
/// print(account.hasCode); // false for a wallet
/// ```
///
/// See:
/// - https://github.com/vechain/thor/blob/master/api/doc/thor.yaml
@immutable
class VeChainAccount {
  /// Creates an account state from its balances in wei and its
  /// [hasCode] flag.
  const VeChainAccount({
    required this.balance,
    required this.energy,
    required this.hasCode,
  });

  /// Reads an account from the node's JSON answer
  /// (`{"balance": "0x...", "energy": "0x...", "hasCode": false}`).
  ///
  /// The balances may be hexadecimal (`0x` prefix, as the node writes
  /// them) or decimal, the two forms the node's number type accepts.
  ///
  /// Throws a [VeChainThorException] of type
  /// [VeChainThorErrorType.invalidResponse] if a field is missing or
  /// malformed.
  factory VeChainAccount.fromJson(Map<String, dynamic> json) {
    final hasCode = json['hasCode'];
    if (hasCode is! bool) {
      throw const VeChainThorException(
        'Invalid response: the account has no boolean "hasCode".',
        type: VeChainThorErrorType.invalidResponse,
      );
    }
    return VeChainAccount(
      balance: _readAmount(json['balance'], 'balance'),
      energy: _readAmount(json['energy'], 'energy'),
      hasCode: hasCode,
    );
  }

  // ---- Fields ----

  /// The VET balance, in wei.
  final BigInt balance;

  /// The VTHO balance (energy), in wei.
  final BigInt energy;

  /// Whether the account is a smart contract.
  final bool hasCode;

  // ---- Equality ----

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is VeChainAccount &&
          other.balance == balance &&
          other.energy == energy &&
          other.hasCode == hasCode;

  @override
  int get hashCode => Object.hash(balance, energy, hasCode);

  @override
  String toString() =>
      'VeChainAccount(balance: ${VeChainUnits.format(balance)} VET, '
      'energy: ${VeChainUnits.format(energy)} VTHO, hasCode: $hasCode)';

  // ---- Private helpers ----

  /// A non-negative amount written as `0x` hex or as decimal digits.
  static final RegExp _amountPattern = RegExp(r'^(0x[0-9a-fA-F]+|\d+)$');

  static BigInt _readAmount(Object? value, String field) {
    if (value is! String || !_amountPattern.hasMatch(value)) {
      throw VeChainThorException(
        'Invalid response: the account "$field" is not a valid amount.',
        type: VeChainThorErrorType.invalidResponse,
      );
    }
    return value.startsWith('0x')
        ? BigInt.parse(value.substring(2), radix: 16)
        : BigInt.parse(value);
  }
}
