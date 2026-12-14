/// Phase 2 - 0.1.2-dev: Accounts (balances, bytecode, storage, revisions
/// and units).
///
/// client.accounts reads an account's VET and VTHO balances, contract
/// bytecode and storage, now or at a past block. This example uses the
/// public testnet node, so it needs an internet connection.
///
/// // Full technical decisions:
/// https://github.com/nemorixgroup/VeChain-Knowledge-Base/tree/main/docs-sdk/phase-2/accounts
library;

import 'dart:typed_data';

import 'package:vechain_flutter_sdk/vechain_flutter_sdk.dart';

Future<void> accountsExample() async {
  // Amounts stay exact as BigInt in wei; VeChainUnits converts them.
  final wei = VeChainUnits.parse('1.5');
  print('1.5 VET in wei: $wei');
  print('Back to VET: ${VeChainUnits.format(wei)}');

  final client = VeChainThorClient(VeChainNetwork.testnet);
  final energy = VeChainAddress.parse(
    '0x0000000000000000000000000000456e65726779',
  );
  final wallet = VeChainAddress.parse(
    '0x769E8AA372c8309c834EA6749B88861FF73581FF',
  );

  try {
    // The built-in VTHO contract: an account with bytecode.
    final contract = await client.accounts.getAccount(energy);
    final code = await client.accounts.getCode(energy);
    print('VTHO contract: hasCode ${contract.hasCode}, ${code.length} bytes');

    // A plain wallet, with its balances in VET and VTHO.
    final account = await client.accounts.getAccount(wallet);
    print('Wallet: $account');

    // The same contract at the genesis block (block 0). Account reads
    // accept best, justified, finalized, a block number or a block ID;
    // VeChainRevision.next is only for simulation, and passing it here
    // is a programming error (ArgumentError) caught before any request.
    final genesis = await client.accounts.getAccount(
      energy,
      revision: VeChainRevision.number(0),
    );
    print('VTHO contract at block 0: hasCode ${genesis.hasCode}');

    // One storage slot: always 32 bytes.
    final slot = await client.accounts.getStorage(energy, Uint8List(32));
    print('Storage slot 0: ${slot.length} bytes');
  } on VeChainThorException catch (e) {
    print('Could not reach testnet (${e.type.name}): ${e.message}');
  } finally {
    client.close();
  }
}
