[![License: MIT](https://img.shields.io/badge/License-MIT-teal.svg)](https://opensource.org/licenses/MIT)
[![Dart](https://img.shields.io/badge/Dart-3.x-teal.svg)](https://dart.dev)
[![Flutter](https://img.shields.io/badge/Flutter-3.x-blue.svg)](https://flutter.dev)
[![CI](https://github.com/nemorixgroup/vechain-flutter-sdk/actions/workflows/ci.yml/badge.svg)](https://github.com/nemorixgroup/vechain-flutter-sdk/actions)
[![Status](https://img.shields.io/badge/Status-Phase%201%20In%20Progress-red.svg)](https://github.com/nemorixgroup/vechain-flutter-sdk/blob/main)

**English** | [Español](README.es.md)

# vechain_flutter_sdk

A native Flutter/Dart SDK for the VeChainThor blockchain.
Pure Dart · No platform channels · MIT · pub.dev

> **Status: Early Development** - API is not stable.
> Phase 1 (Foundations) in progress. See
> [CHANGELOG.md](CHANGELOG.md) for details.

Built to be the **foundation for mobile X-to-Earn apps on VeChain**:
wallets, multi-clause transactions, dynamic fees (Galactica), native
fee delegation (VIP-191), smart contracts, and VeBetterDAO integration,
all in one native Dart package.

## Roadmap (v1.0.0)

| Phase | Focus | Versions | Status |
|-------|-------|----------|--------|
| 1 | Foundations (networks, keys, mnemonics, HD wallet, keystore) | `0.0.1-dev` to `0.1.0-dev` | ✅ Done |
| 2 | Thor REST client (accounts, blocks, receipts, fees) | `0.1.1-dev` to `0.2.0-dev` | 🔄 In progress |
| 3 | Transactions (clauses, intrinsic gas, legacy and dynamic fee) | `0.3.x` | ⏳ Planned |
| 4 | Fee delegation (VIP-191, local and remote gas payer) | `0.4.x` | ⏳ Planned |
| 5 | Contracts and tokens (ABI, ERC-20, events) | `0.5.x` | ⏳ Planned |
| 6 | VeBetter integration (B3TR, VOT3, X2Earn rewards) | `0.6.x` | ⏳ Planned |
| 7 | Certificates (VIP-192) and demo app | `0.7.x` | ⏳ Planned |
| - | Stable release | `1.0.0` | ⏳ Planned |


## Documentation & Knowledge Base

This SDK is built on top of the [VeChain Knowledge Base](https://github.com/nemorixgroup/VeChain-Knowledge-Base),
a beginner-friendly guide to VeChainThor covering its consensus,
dual-token model, transaction model, fee delegation, and the VeBetterDAO
ecosystem. Recommended reading before diving into the SDK internals.

Every implementation decision behind this SDK (library choices,
encoding standards, verification against official specs) is documented
in [docs-sdk/](https://github.com/nemorixgroup/VeChain-Knowledge-Base/tree/main/docs-sdk).

## Installation

```yaml
# pubspec.yaml
dependencies:
  vechain_flutter_sdk: ^0.1.2-dev
```

```bash
flutter pub get
```

## Quick Start

```dart
import 'dart:convert';
import 'dart:typed_data';

import 'package:vechain_flutter_sdk/vechain_flutter_sdk.dart';

// The official networks are predefined const values, so they can be
// used as default parameters. The chain tag is derived from the
// genesis block ID (its last byte), so the two can never disagree.
const network = VeChainNetwork.testnet;
print(network.chainTag); // 39 (0x27)
print(network.nodeUrl); // https://testnet.vechain.org
```

```dart
// A custom network points to your own node. Inputs are validated and
// normalized (lowercase genesis ID, no trailing slash); invalid values
// throw VeChainNetworkException instead of producing a broken network.
final myNode = VeChainNetwork.custom(
  name: 'my-mainnet-node',
  genesisId:
      '0x00000000851caf3cfdb6e899cf5958bfb1ac3413d346d43539627e6be7ec1b4a',
  nodeUrl: 'https://my-node.example.com/',
);
print(myNode.chainTag); // 74 (0x4a)
print(myNode.nodeUrl); // https://my-node.example.com
```

```dart
// VeChainThor uses two 32-byte hashes: BLAKE2b-256 for transaction
// signing hashes and IDs, and Keccak-256 (legacy Keccak, as in
// Ethereum, not SHA3-256) for addresses and ABI encoding.
final data = Uint8List.fromList(utf8.encode('VeChainThor'));
final blake = VeChainHash.blake2b256(data); // Uint8List, 32 bytes
final keccak = VeChainHash.keccak256(data); // Uint8List, 32 bytes

// Hashing several parts equals hashing them joined, the same way the
// node builds a transaction ID from its signing hash and sender.
final txIdLike = VeChainHash.blake2b256Concat([blake, keccak]);
```

```dart
// VeChainHex converts bytes to the 0x-prefixed strings used by the
// VeChainThor APIs. Decoding is strict: a missing digit is rejected,
// never padded, because a padded value would be different bytes.
print(VeChainHex.encode(blake)); // 0x... (64 lowercase hex digits)
final bytes = VeChainHex.decode('0xCAFE'); // [202, 254]
VeChainHex.decode('0xabc'); // throws VeChainCodecException
```

```dart
// A key pair holds a secp256k1 private key, its public key in both
// formats, and the account address. Printing it shows only the
// address, so a key pair in a log never leaks its private key.
final keyPair = VeChainKeyPair.generate();
print(keyPair.address); // 0x... (EIP-55 checksum)
print(keyPair.publicKey.length); // 65 (uncompressed)
print(keyPair.compressedPublicKey.length); // 33

// Restoring from the private key always gives the same account.
final restored = VeChainKeyPair.fromPrivateKey(keyPair.privateKey);
print(restored.address == keyPair.address); // true
```

```dart
// Addresses are parsed strictly. All-lowercase and all-uppercase forms
// carry no checksum and are accepted; a mixed-case address must match
// its EIP-55 checksum, so one mistyped character is caught. Short
// addresses are rejected, never padded with zeros.
final address = VeChainAddress.parse(
  '0x769e8aa372c8309c834ea6749b88861ff73581ff',
);
print(address); // 0x769E8AA372c8309c834EA6749B88861FF73581FF
VeChainAddress.parse('0x769F8AA372c8309c834EA6749B88861FF73581FF');
// throws VeChainAddressException (checksum mismatch)
```

```dart
// Signing works on a 32-byte hash. Signatures are deterministic
// (RFC 6979) and always have a low S, because the VeChainThor
// transaction pool rejects high-S signatures. The node recovers the
// signer from the signature itself, so no public key travels with it.
final hash = VeChainHash.keccak256(
  Uint8List.fromList(utf8.encode('hello world')),
);
final signature = keyPair.sign(hash); // VeChainSignature, 65 bytes
print(signature.recovery); // 0 or 1 (not 27/28 as in Ethereum)
print(signature.recoverAddress(hash) == keyPair.address); // true
```

```dart
// A mnemonic is the human-readable backup of a wallet: 12 to 24
// English words (BIP-39) with a built-in checksum. Parsing normalizes
// case and spacing; a mistyped or swapped word is rejected, and errors
// report only the position of a bad word, never the word itself.
final mnemonic = VeChainMnemonic.generate(); // 12 words by default
final restored = VeChainMnemonic.parse(mnemonic.phrase);

// The 64-byte seed feeds the HD wallet. The default empty passphrase
// matches the official VeChain SDK.
final seed = restored.toSeed(); // Uint8List, 64 bytes
print(mnemonic); // VeChainMnemonic(12 words), never the words
```

```dart
// An HD wallet derives every account from one mnemonic. VeChainThor
// accounts live under m/44'/818'/0'/0/i (818 is VeChain's registered
// coin type), and fromMnemonic returns that node by default.
final root = VeChainHDKey.fromMnemonic(mnemonic);
final account0 = root.deriveChild(0); // first account
print(account0.address); // 0x... (EIP-55 checksum)
final signer = account0.keyPair; // VeChainKeyPair, ready to sign

// A watch-only copy (public key + chain code) derives the same
// addresses without any private key, e.g. on a server that only
// needs to receive funds.
final watcher = VeChainHDKey.fromPublicKey(root.publicKey, root.chainCode);
print(watcher.deriveChild(0).address == account0.address); // true
```

```dart
// A keystore stores a private key encrypted with a password (the
// Web3 Secret Storage format VeChain uses: scrypt + AES-128-CTR).
// Encryption and decryption run scrypt in a separate isolate, so the
// UI keeps responding. Passwords must be ASCII, so the keystore opens
// the same way in every wallet.
final keystore = await VeChainKeystore.encrypt(signer, 'my password');
final json = keystore.toJsonString(); // store this, never the plain key

final restored = VeChainKeystore.parse(json);
final unlocked = await restored.decrypt('my password'); // VeChainKeyPair
print(unlocked.address == signer.address); // true
```

```dart
// Phase 2: a client for a node's REST API. verifyNetwork() checks the
// node's genesis block, so a mistyped URL can never put the app on the
// wrong chain. Every failure is a VeChainThorException with a type
// (network, timeout, http, invalidResponse, wrongNetwork).
final client = VeChainThorClient(VeChainNetwork.testnet); // 10 s timeout
try {
  await client.verifyNetwork();
  final best = await client.get('/blocks/best'); // decoded JSON
  print(best);
} on VeChainThorException catch (e) {
  print('${e.type.name}: ${e.message}');
} finally {
  client.close();
}
```

```dart
// Accounts: VET and VTHO balances as exact BigInt values in wei.
// VeChainUnits converts them to text and back without losing a wei.
// A VeChainRevision reads the account at a past block.
final account = await client.accounts.getAccount(signer.address);
print(VeChainUnits.format(account.balance)); // VET, e.g. "12.5"
print(VeChainUnits.format(account.energy)); // VTHO

final atBlock = await client.accounts.getAccount(
  signer.address,
  revision: VeChainRevision.number(1000000),
);
final code = await client.accounts.getCode(signer.address); // empty: not a contract
```
## Networks

| Network | Chain Tag | Node URL | Explorer |
|---------|-----------|----------|----------|
| Mainnet | `0x4a` | `https://mainnet.vechain.org` | [explore.vechain.org](https://explore.vechain.org) |
| Testnet | `0x27` | `https://testnet.vechain.org` | [explore-testnet.vechain.org](https://explore-testnet.vechain.org) |
| Solo | `0xf6` | `http://127.0.0.1:8669` | Local node |

## Contributing

The SDK is not ready for external contributions yet.
Follow this repository for updates; contributions will
be welcome starting with v1.0.0.

See [CONTRIBUTING.md](CONTRIBUTING.md) for future guidelines.

## License

Licensed under the [MIT License](LICENSE).

## For LATAM developers

This SDK is being developed with native support for the region in mind:

- Bilingual documentation (English / Spanish) from the very first module.
- Part of Nemorix Group's SDK ecosystem for financial infrastructure
  in LATAM (Hedera, Avalanche, XRPL, Solana, Flare, Stronghold, VeChain).
- Developed by [Nemorix Group](https://nemorixpay.com), Ohio, USA.

Follow us for updates: **sdks@nemorixpay.com**

## Support This Project

If this SDK is useful to you or your team, consider supporting its
development. Every contribution helps cover infrastructure,
documentation, and the time invested in building and maintaining this
open source tool for the VeChain and Flutter community. Thank you!

[![Buy Me a Coffee](https://img.shields.io/badge/Buy%20Me%20A%20Coffee-Support-FFDD00?logo=buy-me-a-coffee&logoColor=black)](https://buymeacoffee.com/nemorixgroupllc)
[![Sponsor](https://img.shields.io/badge/Sponsor-GitHub-EA4AAA?logo=github-sponsors&logoColor=white)](https://github.com/sponsors/nemorixgroup)
[![Ko-fi](https://img.shields.io/badge/Ko--fi-Support-FF5E5B?logo=ko-fi&logoColor=white)](https://ko-fi.com/nemorixgroupllc)

---

Built by [Nemorix Group](https://nemorixpay.com) · MIT
