// Integration tests against the public VeChainThor testnet node
// (https://testnet.vechain.org). They need an internet connection and
// run with `flutter test test/integration --concurrency=1`.
import 'package:flutter_test/flutter_test.dart';
import 'package:vechain_flutter_sdk/vechain_flutter_sdk.dart';

/// A generous timeout for a public node over the internet.
const _timeout = Duration(seconds: 30);

void main() {
  late VeChainThorClient client;

  setUp(
    () => client = VeChainThorClient(VeChainNetwork.testnet, timeout: _timeout),
  );

  tearDown(() => client.close());

  group('VeChainThorClient on testnet', () {
    test('verifyNetwork passes on the official testnet node', () async {
      await expectLater(client.verifyNetwork(), completes);
    });

    test('block 0 is the testnet genesis block', () async {
      final genesis = await client.get('/blocks/0') as Map<String, dynamic>?;

      expect(genesis?['number'], 0);
      expect(genesis?['id'], VeChainNetwork.testnet.genesisId);
    });

    test('the best block has a number and an id', () async {
      final best = await client.get('/blocks/best') as Map<String, dynamic>?;

      expect(
        best?['number'],
        isA<int>().having((n) => n, 'number', greaterThan(0)),
      );
      expect(best?['id'], matches(RegExp(r'^0x[0-9a-f]{64}$')));
    });

    test('a block that does not exist yet is null', () async {
      expect(await client.get('/blocks/4000000000'), isNull);
    });

    test('an invalid revision is an HTTP 400 from the node', () async {
      await expectLater(
        client.get('/blocks/not-a-revision'),
        throwsA(
          isA<VeChainThorException>()
              .having((e) => e.type, 'type', VeChainThorErrorType.http)
              .having((e) => e.statusCode, 'statusCode', 400),
        ),
      );
    });

    test('a network mislabeled as mainnet is detected', () async {
      final mislabeled = VeChainThorClient(
        VeChainNetwork.custom(
          name: 'mislabeled',
          genesisId: VeChainNetwork.mainnet.genesisId,
          nodeUrl: VeChainNetwork.testnet.nodeUrl,
        ),
        timeout: _timeout,
      );
      addTearDown(mislabeled.close);

      await expectLater(
        mislabeled.verifyNetwork(),
        throwsA(
          isA<VeChainThorException>().having(
            (e) => e.type,
            'type',
            VeChainThorErrorType.wrongNetwork,
          ),
        ),
      );
    });
  });
}
