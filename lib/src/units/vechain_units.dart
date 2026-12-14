/// Converts between amounts in wei (the smallest unit, as the node
/// returns them) and human-readable decimal strings.
///
/// Why this exists: VET and VTHO have 18 decimals. The node returns
/// balances in wei, so `1 VET` arrives as `1000000000000000000`. A
/// `double` cannot hold that many digits exactly, so amounts stay as
/// `BigInt` in wei, and this class turns them into text and back without
/// losing a single wei.
///
/// Design decisions:
///
/// - [format] follows the official VeChain SDK (`Units.formatUnits`) and
///   ethers: a whole amount ends in `.0` (`"12.0"`), and a fractional one
///   shows only the digits it needs (`"12.5"`).
/// - [parse] is strict: digits, an optional `.` and fraction, and an
///   optional leading `-`. More fractional digits than `decimals` is an
///   error, never a silent rounding.
/// - Both accept a `decimals` argument (18 by default) for tokens with
///   other precisions.
///
/// Example:
/// ```dart
/// final wei = VeChainUnits.parse('1.5'); // 1500000000000000000
/// print(VeChainUnits.format(wei)); // 1.5
/// print(VeChainUnits.format(BigInt.from(10).pow(18))); // 1.0
/// ```
///
/// See:
/// - https://github.com/vechain/vechain-sdk-js/blob/main/packages/core/src/vcdm/currency/Units.ts
abstract final class VeChainUnits {
  /// The decimals of VET and VTHO.
  static const int vetDecimals = 18;

  /// A decimal number: optional `-`, digits, optional `.` and digits.
  static final RegExp _amountPattern = RegExp(r'^-?\d+(\.\d+)?$');

  /// Formats [wei] as a decimal string with [decimals] fractional
  /// digits of precision (18 by default).
  ///
  /// Throws an [ArgumentError] if [decimals] is negative.
  ///
  /// Example:
  /// ```dart
  /// VeChainUnits.format(BigInt.parse('1500000000000000000')); // 1.5
  /// VeChainUnits.format(BigInt.zero); // 0.0
  /// ```
  static String format(BigInt wei, {int decimals = vetDecimals}) {
    _checkDecimals(decimals);
    final sign = wei.isNegative ? '-' : '';
    final digits = wei.abs().toString().padLeft(decimals + 1, '0');

    // Split into whole and fractional digits, then drop trailing zeros.
    final whole = digits.substring(0, digits.length - decimals);
    final fraction = digits
        .substring(digits.length - decimals)
        .replaceFirst(_trailingZeros, '');
    return '$sign$whole.${fraction.isEmpty ? '0' : fraction}';
  }

  /// Parses a decimal [amount] (for example `"1.5"`) into wei, with
  /// [decimals] fractional digits of precision (18 by default).
  ///
  /// Throws a [FormatException] if [amount] is not a plain decimal
  /// number or has more than [decimals] fractional digits, and an
  /// [ArgumentError] if [decimals] is negative.
  ///
  /// Example:
  /// ```dart
  /// VeChainUnits.parse('0.000000000000000001'); // 1 (one wei)
  /// ```
  static BigInt parse(String amount, {int decimals = vetDecimals}) {
    _checkDecimals(decimals);
    final text = amount.trim();
    if (!_amountPattern.hasMatch(text)) {
      throw FormatException(
        'Invalid amount: expected a decimal number such as "1.5".',
        amount,
      );
    }

    final parts = text.split('.');
    final fraction = parts.length == 2 ? parts[1] : '';
    if (fraction.length > decimals) {
      throw FormatException(
        'Invalid amount: at most $decimals fractional digits are allowed, '
        'got ${fraction.length}.',
        amount,
      );
    }

    // Shift the decimal point right by [decimals] digits.
    return BigInt.parse('${parts[0]}${fraction.padRight(decimals, '0')}');
  }

  /// One or more zeros at the end of a string.
  static final RegExp _trailingZeros = RegExp(r'0+$');

  static void _checkDecimals(int decimals) {
    if (decimals < 0) {
      throw ArgumentError.value(decimals, 'decimals', 'must not be negative');
    }
  }
}
