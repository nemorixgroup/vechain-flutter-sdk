/// Phase 2 - 0.1.1-dev: Thor REST client (HTTP client, error model,
/// network check).
///
/// VeChainThorClient talks to a node's REST API. This example connects
/// to the public testnet node, so it needs an internet connection.
///
/// // Full technical decisions:
/// https://github.com/nemorixgroup/VeChain-Knowledge-Base/tree/main/docs-sdk/phase-2/http-client
library;

import 'package:vechain_flutter_sdk/vechain_flutter_sdk.dart';

Future<void> thorClientExample() async {
  final client = VeChainThorClient(VeChainNetwork.testnet);
  print('Client: $client');

  try {
    // Check that the node really is on testnet before relying on it.
    await client.verifyNetwork();
    print('Network verified: ${client.network.name}');

    // Low-level access: the decoded JSON of any endpoint.
    final best = await client.get('/blocks/best') as Map<String, dynamic>?;
    print('Best block: ${best?['number']}');

    // A block that does not exist is null, not an error.
    print('Missing block: ${await client.get('/blocks/4000000000')}');

    // Node errors carry their type and HTTP status.
    try {
      await client.get('/blocks/not-a-revision');
    } on VeChainThorException catch (e) {
      print('Expected node error: ${e.type.name}, HTTP ${e.statusCode}');
    }
  } on VeChainThorException catch (e) {
    // Without internet, the example ends here instead of crashing.
    print('Could not reach testnet (${e.type.name}): ${e.message}');
  } finally {
    client.close();
  }

  // A node on another network is detected before any work is done.
  final mislabeled = VeChainThorClient(
    VeChainNetwork.custom(
      name: 'mislabeled-mainnet',
      genesisId: VeChainNetwork.mainnet.genesisId,
      nodeUrl: VeChainNetwork.testnet.nodeUrl,
    ),
  );
  try {
    await mislabeled.verifyNetwork();
  } on VeChainThorException catch (e) {
    print('Expected network error: ${e.type.name}');
  } finally {
    mislabeled.close();
  }
}
