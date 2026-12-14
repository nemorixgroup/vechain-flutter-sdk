import 'package:flutter_test/flutter_test.dart';
import 'package:vechain_flutter_sdk/vechain_flutter_sdk.dart';

/// 1 VET (or VTHO) in wei.
final BigInt _oneVet = BigInt.from(10).pow(18);

void main() {
  group('VeChainUnits.format', () {
    test('a whole amount ends in .0, as in the official SDK', () {
      expect(VeChainUnits.format(_oneVet), '1.0');
      expect(VeChainUnits.format(_oneVet * BigInt.from(12)), '12.0');
      expect(VeChainUnits.format(BigInt.zero), '0.0');
    });

    test('a fractional amount shows only the digits it needs', () {
      expect(VeChainUnits.format(BigInt.parse('1500000000000000000')), '1.5');
    });

    test('one wei is the smallest amount', () {
      expect(VeChainUnits.format(BigInt.one), '0.000000000000000001');
    });

    test('formats the balances of the official thor.yaml example', () {
      // balance 0x47ff1f90327aa0f8e and energy 0xcf624158d591398.
      expect(
        VeChainUnits.format(BigInt.parse('83006399998987997070')),
        '83.00639999898799707',
      );
      expect(
        VeChainUnits.format(BigInt.parse('933973647710294936')),
        '0.933973647710294936',
      );
    });

    test('keeps the sign of a negative amount', () {
      expect(VeChainUnits.format(BigInt.parse('-1500000000000000000')), '-1.5');
    });

    test('supports other decimals', () {
      expect(VeChainUnits.format(BigInt.from(1500000), decimals: 6), '1.5');
      expect(VeChainUnits.format(BigInt.from(12), decimals: 0), '12.0');
    });

    test('rejects negative decimals', () {
      expect(
        () => VeChainUnits.format(BigInt.one, decimals: -1),
        throwsArgumentError,
      );
    });
  });

  group('VeChainUnits.parse', () {
    test('parses whole and fractional amounts into wei', () {
      expect(VeChainUnits.parse('1'), _oneVet);
      expect(VeChainUnits.parse('1.5'), BigInt.parse('1500000000000000000'));
      expect(VeChainUnits.parse('0.000000000000000001'), BigInt.one);
      expect(VeChainUnits.parse(' 2.0 '), _oneVet * BigInt.two);
    });

    test('parses a negative amount', () {
      expect(VeChainUnits.parse('-1.5'), BigInt.parse('-1500000000000000000'));
    });

    test('supports other decimals', () {
      expect(VeChainUnits.parse('1.5', decimals: 6), BigInt.from(1500000));
      expect(VeChainUnits.parse('12', decimals: 0), BigInt.from(12));
    });

    test('rejects more fractional digits than decimals', () {
      expect(
        () => VeChainUnits.parse('0.0000000000000000001'),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('at most 18 fractional digits'),
          ),
        ),
      );
      expect(
        () => VeChainUnits.parse('1.5', decimals: 0),
        throwsFormatException,
      );
    });

    test('rejects text that is not a plain decimal number', () {
      for (final amount in [
        '',
        'abc',
        '1,5',
        '1.',
        '.5',
        '1e18',
        '+1',
        '0x10',
      ]) {
        expect(
          () => VeChainUnits.parse(amount),
          throwsFormatException,
          reason: amount,
        );
      }
    });

    test('rejects negative decimals', () {
      expect(() => VeChainUnits.parse('1', decimals: -1), throwsArgumentError);
    });
  });

  group('VeChainUnits round trip', () {
    test('parse(format(wei)) gives back the same wei', () {
      for (final wei in [
        BigInt.zero,
        BigInt.one,
        _oneVet,
        BigInt.parse('83006399998987997070'),
        BigInt.parse('-933973647710294936'),
      ]) {
        expect(VeChainUnits.parse(VeChainUnits.format(wei)), wei);
      }
    });
  });
}
