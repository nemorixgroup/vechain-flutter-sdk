// Integration tests against the public VeChainThor testnet node
// (https://testnet.vechain.org). They need an internet connection and
// run with `flutter test test/integration --concurrency=1`.
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vechain_flutter_sdk/vechain_flutter_sdk.dart';

/// A generous timeout for a public node over the internet.
const _timeout = Duration(seconds: 30);

/// The built-in VTHO (Energy) contract, the same address on every
/// network (vechain-sdk-js and thor.yaml).
final _energy = VeChainAddress.parse(
  '0x0000000000000000000000000000456e65726779',
);

/// The official vechain-sdk-js test address: a plain wallet.
final _wallet = VeChainAddress.parse(
  '0x769E8AA372c8309c834EA6749B88861FF73581FF',
);

void main() {
  late VeChainThorClient client;

  setUp(
    () => client = VeChainThorClient(VeChainNetwork.testnet, timeout: _timeout),
  );

  tearDown(() => client.close());

  group('accounts on testnet', () {
    test('the VTHO contract is a contract with bytecode', () async {
      final account = await client.accounts.getAccount(_energy);
      final code = await client.accounts.getCode(_energy);

      expect(account.hasCode, isTrue);
      expect(code, isNotEmpty);
    });

    test('a wallet has no bytecode', () async {
      final account = await client.accounts.getAccount(_wallet);
      final code = await client.accounts.getCode(_wallet);

      expect(account.hasCode, isFalse);
      expect(code, isEmpty);
    });

    test('the VTHO contract already exists at the genesis block', () async {
      final account = await client.accounts.getAccount(
        _energy,
        revision: VeChainRevision.number(0),
      );

      expect(account.hasCode, isTrue);
    });

    test('reads the finalized state', () async {
      final account = await client.accounts.getAccount(
        _energy,
        revision: VeChainRevision.finalized,
      );

      expect(account.hasCode, isTrue);
    });

    test('a storage slot is 32 bytes', () async {
      final value = await client.accounts.getStorage(_energy, Uint8List(32));

      expect(value, hasLength(32));
    });

    test('a block that does not exist yet is an HTTP 400', () async {
      await expectLater(
        client.accounts.getAccount(
          _wallet,
          revision: VeChainRevision.number(4000000000),
        ),
        throwsA(
          isA<VeChainThorException>()
              .having((e) => e.type, 'type', VeChainThorErrorType.http)
              .having((e) => e.statusCode, 'statusCode', 400),
        ),
      );
    });
  });
}
