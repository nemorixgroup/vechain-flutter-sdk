import 'package:flutter_test/flutter_test.dart';
import 'package:vechain_flutter_sdk/vechain_flutter_sdk.dart';

/// The example answer of `GET /accounts/{address}` in the official
/// thor.yaml.
const _officialExample = <String, dynamic>{
  'balance': '0x47ff1f90327aa0f8e',
  'energy': '0xcf624158d591398',
  'hasCode': false,
};

/// Matches an invalid response [VeChainThorException].
final Matcher _throwsInvalidResponse = throwsA(
  isA<VeChainThorException>().having(
    (e) => e.type,
    'type',
    VeChainThorErrorType.invalidResponse,
  ),
);

void main() {
  group('VeChainAccount.fromJson', () {
    test('reads the official thor.yaml example', () {
      final account = VeChainAccount.fromJson(_officialExample);

      expect(account.balance, BigInt.parse('83006399998987997070'));
      expect(account.energy, BigInt.parse('933973647710294936'));
      expect(account.hasCode, isFalse);
    });

    test('also accepts decimal amounts', () {
      final account = VeChainAccount.fromJson(const {
        'balance': '1000000000000000000',
        'energy': '0',
        'hasCode': true,
      });

      expect(account.balance, BigInt.from(10).pow(18));
      expect(account.energy, BigInt.zero);
      expect(account.hasCode, isTrue);
    });

    test('rejects a missing or non-boolean hasCode', () {
      expect(
        () => VeChainAccount.fromJson({..._officialExample}..remove('hasCode')),
        _throwsInvalidResponse,
      );
      expect(
        () => VeChainAccount.fromJson(const {
          'balance': '0x47ff1f90327aa0f8e',
          'energy': '0xcf624158d591398',
          'hasCode': 'false',
        }),
        _throwsInvalidResponse,
      );
    });

    test('rejects malformed amounts', () {
      for (final balance in <Object?>[
        null,
        10,
        '',
        '0x',
        '-1',
        'abc',
        '0xzz',
      ]) {
        expect(
          () => VeChainAccount.fromJson(
            {..._officialExample, 'balance': balance},
          ),
          _throwsInvalidResponse,
          reason: '$balance',
        );
      }
    });
  });

  group('VeChainAccount', () {
    test('is equal by value', () {
      expect(
        VeChainAccount.fromJson(_officialExample),
        VeChainAccount(
          balance: BigInt.parse('83006399998987997070'),
          energy: BigInt.parse('933973647710294936'),
          hasCode: false,
        ),
      );
      expect(
        VeChainAccount.fromJson(_officialExample).hashCode,
        VeChainAccount.fromJson(_officialExample).hashCode,
      );
    });

    test('toString shows both balances in VET and VTHO', () {
      expect(
        VeChainAccount.fromJson(_officialExample).toString(),
        'VeChainAccount(balance: 83.00639999898799707 VET, '
        'energy: 0.933973647710294936 VTHO, hasCode: false)',
      );
    });
  });
}
