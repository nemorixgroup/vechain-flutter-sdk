# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

Versioning by phase: each phase is built in small `-dev` sub-versions
and closes with a consolidation release. Phase 1 runs from `0.0.1-dev`
and closes at `0.1.0-dev`; Phase 2 starts at `0.1.1-dev` and closes at
`0.2.0-dev`, and so on.

## 0.1.2-dev

Phase 2 in progress: typed account reads.

### Added

- `client.accounts` (`VeChainAccountsModule`) with `getAccount`,
  `getCode` and `getStorage`, for `GET /accounts/{address}`, `/code`
  and `/storage/{key}`
- `VeChainAccount` with the VET `balance` and VTHO `energy` as exact
  `BigInt` values in wei, and `hasCode`
- `VeChainRevision` (`best`, `justified`, `finalized`, `next`, a block
  number or a block ID), validated as the node does: numbers up to
  `2^32 - 1` and 32-byte IDs
- `VeChainUnits.format` and `VeChainUnits.parse`, to convert between
  wei and decimal text (18 decimals by default)
- 42 unit tests (with the example answer of the official `thor.yaml`
  as a vector) and 6 integration tests against the built-in VTHO
  contract on testnet
- Example: `example/phase2/accounts_example.dart`

### Design Decisions

- Endpoints are grouped in modules (`client.accounts`), as in the
  official SDK, so the client does not grow with every endpoint
- Balances are `BigInt` in wei, never `double`, which cannot hold 18
  decimals exactly; dedicated VET and VTHO value types can be added on
  top later if needed
- `VeChainUnits.format` follows the official SDK and ethers: a whole
  amount ends in `.0`; `parse` rejects more fractional digits than
  the decimals instead of rounding
- Amounts are read as hexadecimal or decimal, the two forms the node's
  number type accepts
- Account reads reject `VeChainRevision.next` before sending the
  request, because the node only allows it for simulation
- `/storage/raw/{key}` is left out: the specification says it is not a
  general purpose API
- Invalid arguments (a `next` revision, a key that is not 32 bytes, a
  block number out of range) throw `ArgumentError`, and an invalid
  amount in `VeChainUnits.parse` throws `FormatException`, like
  `BigInt.parse`

### Status

Phase 2 in progress: the base client and account reads are ready.   
Not ready for production use.   
Next: Blocks (`0.1.3-dev`).

## 0.1.1-dev

Phase 2 starts: the base client for the REST API of a VeChainThor
node.

### Added

- `VeChainThorClient`, built on `package:http`, with the node URL of a
  `VeChainNetwork`, JSON encoding and decoding, and a 10 second default
  timeout (as in the official VeChain SDK)
- `get` and `post` low-level methods that return the decoded JSON
  (`null` when the node reports a missing block or transaction)
- `verifyNetwork`, which compares the node's genesis block ID with the
  configured network
- An optional `http.Client` in the constructor, so Flutter apps can
  inject `cupertino_http` or `cronet_http`; `close` only closes a
  client the SDK created
- `VeChainThorException` with `VeChainThorErrorType` (`network`,
  `timeout`, `http`, `invalidResponse`, `wrongNetwork`) and the HTTP
  `statusCode` when the node answered
- 24 unit tests (with `MockClient`, no network) and the first 6
  integration tests, against the public testnet node
- Example: `example/phase2/thor_client_example.dart`

### Changed

- New dependency: `http` `^1.6.0`
- Minimum SDK raised to Dart 3.4 and Flutter 3.22, as required by
  `http` 1.6.0
- `very_good_analysis` upgraded to 11.1.0 (development only); the
  package needed no changes

### Design Decisions

- `package:http` over `dio`: maintained by the Dart team, 4
  dependencies instead of 7, `MockClient` included for tests, and
  swappable native clients; interceptors and form data are not needed
  for a JSON API
- The timeout uses `Future.timeout` over the whole exchange and also
  aborts the request (`AbortableRequest`), so it works with any client,
  including injected ones that cannot abort
- The node returns its errors as plain text with an HTTP status; the
  text is kept in the message, shortened to 200 characters, and HTML
  pages from proxies are left out, as the official SDK does
- Socket errors are caught as `http.ClientException`, without
  importing `dart:io`, so the client also works on the web
- Integration tests run only locally (`pre_commit`); CI keeps running
  the unit tests, so a public node outage cannot break it

### Status

Phase 2 in progress: the base Thor REST client is ready.  
Not ready for production use.  
Next: Accounts (`0.1.2-dev`).  

## 0.1.0-dev

Phase 1 closing audit: a review of every Phase 1 class for accuracy,
edge cases, consistency and tooling. No new features.

### Added

- 4 unit tests: node URLs with a query string, a fragment or
  credentials are rejected (and credentials are never echoed), and
  `VeChainHDKey.address` matches its public key and key pair
- `example/analysis_options.yaml`, so the examples are analyzed with
  the package rules (only `print` is allowed)

### Changed

- `VeChainNetwork.custom` now rejects node URLs with a query string, a
  fragment or credentials (`user:password@`), because request paths are
  appended to the URL in Phase 2 and the URL may appear in logs; the
  error for credentials never repeats the URL
- `VeChainHDKey.address` is computed once, when the node is built,
  instead of on every read
- `VeChainHDKey.fromPrivateKey` uses the shared secp256k1 validation;
  the exception type and message are unchanged
- `VeChainKeyPair`, `VeChainMnemonic` and `VeChainHDKey` are now
  annotated with `@immutable`, like the other Phase 1 classes
- `flutter analyze` (pre_commit and CI) now covers `example/`

### Fixed

- An inaccurate comment in `VeChainKeystore.fromJson` about the
  `Crypto` field
- The roadmap version ranges in the README and README.es, which still
  used the old `0.N.x` scheme
- A duplicated `Quick Start` heading in the README
- The import order of the example entry point and a few style issues
  in the examples, found once they were analyzed

### Design Decisions

- Web is still not a declared platform. Every crypto and codec test
  (94) passes on Chrome with the same official vectors, so pointycastle
  behaves the same in JavaScript; the remaining work is the keystore,
  which uses `Isolate.run` and a bitwise check that is limited to 32
  bits in JavaScript. Web support will be revisited for the Phase 7
  demo app
- Dependency upgrades (`very_good_analysis` 11, `meta` 1.19) are left
  for the start of Phase 2, to keep the audit free of lint churn

### Status

Phase 1 complete: networks, hashing, keys and addresses, signatures,
mnemonics, HD wallets and keystores, audited and verified against
official vectors.  
Not ready for production use.  
Next: Thor REST client, starting with the HTTP client analysis
(`0.1.1-dev`).

## 0.0.8-dev

Phase 1 in progress: password-encrypted keystores (Web3 Secret
Storage, version 3).

### Added

- `VeChainKeystore.encrypt`, which encrypts a `VeChainKeyPair` with
  scrypt (`N = 131072`, `r = 8`, `p = 1`, the official VeChain SDK
  values), AES-128-CTR, a random 32-byte salt, a random 16-byte IV and
  a random UUID v4
- `VeChainKeystore.decrypt`, which returns the `VeChainKeyPair`, and
  accepts scrypt and PBKDF2 (`hmac-sha256`) keystores
- `VeChainKeystore.parse`, `fromJson`, `toJson`, `toJsonString` and
  `isValid`
- `VeChainKeystore` getters for `id`, `address` (optional in the
  format) and `kdf`
- `VeChainKeystoreException` for malformed or unsupported keystores,
  unsafe KDF parameters, non-ASCII passwords, wrong passwords and
  address mismatches
- 47 unit tests, including the go-ethereum keystore test vectors
  (PBKDF2, scrypt, and the 31 and 30-byte keys) and a byte-by-byte
  vector with the official VeChain parameters
- Example: `example/phase1/keystore_example.dart`

### Design Decisions

- `encrypt` and `decrypt` are asynchronous and run the key derivation
  in a separate isolate (`Isolate.run`), so scrypt does not freeze a
  Flutter UI
- Only ASCII passwords are accepted: the official SDK documents NFKC,
  its experimental mode uses NFC and go-ethereum does not normalize,
  and only ASCII gives the same bytes in all three
- Decryption also accepts PBKDF2, which the specification requires
  from every compliant implementation; encryption always uses scrypt
  with the official parameters
- Decryption rejects KDF parameters that need more than 256 MiB of
  memory, more than 16 scrypt lanes or more than 1,048,576 PBKDF2
  iterations, so a malicious keystore cannot exhaust the device
- The MAC is compared in constant time, the decrypted key must be a
  valid 32-byte key (the 31 and 30-byte go-ethereum vectors are
  rejected), and an address in the keystore must match the decrypted
  key
- The address is written in lowercase without `0x`, as go-ethereum
  does
- The scrypt test vector published on ethereum.org is not used: its
  listed derived key does not match its own parameters; the original
  vector from go-ethereum is used instead
- Temporary buffers are overwritten with zeros after use, as best
  effort, since Dart cannot guarantee that no other copy remains in
  memory

### Status

Phase 1 in progress: every Phase 1 feature is complete (networks,
hashing, keys and addresses, signatures, mnemonics, HD wallets and
keystores).  
Not ready for production use.  
Next: Phase 1 closing audit (`0.1.0-dev`).

## 0.0.7-dev

Phase 1 in progress: BIP-32 hierarchical deterministic (HD) wallets.

### Added

- `VeChainHDKey.fromMnemonic`, which derives the official VeChain
  account node `m/44'/818'/0'/0` by default, with an optional path and
  passphrase
- `VeChainHDKey.fromSeed`, `fromPrivateKey` and `fromPublicKey`
  (watch-only), as in the official SDK
- `VeChainHDKey.derive` for any valid BIP-32 path, and `deriveChild`
  for normal and hardened children
- `VeChainHDKey` getters for the private key (null when watch-only),
  the compressed public key, the chain code, `depth`, `index`,
  `isWatchOnly`, `address` and `keyPair`
- `VeChainHDKey.vetDerivationPath` and `VeChainHDKey.hardenedOffset`
- `VeChainHDKeyException` for malformed paths, wrong seed or chain code
  lengths, out-of-range indexes, and private key operations on
  watch-only keys
- `compressPublicKey` in the internal `VeChainSecp256k1` class
- 30 unit tests, including the official BIP-32 test vectors 1 and 2
  and the official VeChain addresses and private keys derived from the
  official test mnemonic
- Example: `example/phase1/hdkey_example.dart`

### Changed

- `VeChainKeyPair` compresses its public key with the shared
  `VeChainSecp256k1.compressPublicKey` instead of a private copy of the
  same logic

### Fixed

- Three dartdoc warnings ("unresolved doc reference") caused by the
  range `[1, n - 1]` being read as a doc link; the range is now written
  as code

### Design Decisions

- `derive` accepts any syntactically valid BIP-32 path; the official
  `isDerivationPathValid` allows fewer shapes than the official
  `derive` actually accepts
- `fromMnemonic` takes a validated `VeChainMnemonic` instead of raw
  words
- An index that produces an invalid key (odds of about 1 in 2^127)
  throws instead of silently moving to the next index, which would
  return a different account than the one requested
- Extended keys (`xprv`/`xpub` in Base58) are out of scope for now; the
  tests use the official BIP-32 vectors converted to raw chain codes and
  keys, with their checksums verified
- Getters return copies, and `toString` never shows the private key or
  the chain code, since a public key plus its chain code reveals every
  normal child's public key

### Status

Phase 1 in progress: HD wallets complete and verified against the
official BIP-32 vectors and the official VeChain account addresses.  
Not ready for production use.  
Next: Keystore (`0.0.8-dev`).

## 0.0.6-dev

Phase 1 in progress: BIP-39 mnemonics and seed derivation.

### Added

- `VeChainMnemonic.generate` (12, 15, 18, 21 or 24 words; 12 by
  default), `VeChainMnemonic.fromEntropy` and `VeChainMnemonic.parse`
- `VeChainMnemonic.words`, `phrase` and `entropy`, all returned as
  copies
- `VeChainMnemonic.toSeed`, deriving the 64-byte BIP-39 seed with
  PBKDF2-HMAC-SHA512 (2048 iterations) and an optional passphrase
- The official BIP-39 English wordlist (2048 words), generated by
  `scripts/generate_bip39_wordlist.dart`, which checks the SHA-256 of
  the official file before writing it
- `VeChainMnemonicException` for invalid mnemonics, entropy, word
  counts and passphrases
- 29 unit tests, including the 24 official BIP-39 vectors (entropy,
  mnemonic and seed), the official VeChain test mnemonic, and an
  integrity check of the wordlist against the official SHA-256
- Example: `example/phase1/mnemonic_example.dart`

### Design Decisions

- BIP-39 is implemented in the SDK with pointycastle (SHA-256 and
  PBKDF2-HMAC-SHA512) instead of a third-party package: the mnemonic is
  the master secret of every account, and the implementation is
  verified against all the official vectors
- English wordlist only, as in the official VeChain SDK
- `parse` trims the phrase, accepts any whitespace between words and
  ignores letter case, and uses the same normalized words to validate
  and to derive the seed; the official SDK lowercases only when
  deriving
- The passphrase is optional and empty by default, which gives exactly
  the official VeChain SDK seed; only ASCII passphrases are accepted,
  because BIP-39 requires Unicode NFKD normalization, which the Dart
  core libraries do not provide
- `toString` never shows the words, and errors identify an invalid word
  only by its position

### Status

Phase 1 in progress: BIP-39 mnemonics and seed derivation complete and
verified against all 24 official BIP-39 vectors.   
Not ready for production use.   
Next: HD wallet (`0.0.7-dev`).

## 0.0.5-dev

Phase 1 in progress: secp256k1 signatures and public key recovery.

### Added

- `VeChainKeyPair.sign`, which signs a 32-byte hash and returns a
  `VeChainSignature`
- `VeChainSignature`: a validated 65-byte signature (r + s + recovery)
  with `fromBytes`, `bytes`, `r`, `s`, `recovery`, value equality and a
  hex `toString`
- `VeChainSignature.recoverPublicKey` and
  `VeChainSignature.recoverAddress`, which identify the signer of a hash
- `sign` and `recoverPublicKey` in the internal `VeChainSecp256k1`
  class, with the recovery byte and public key recovery implemented by
  the SDK (SEC 1, section 4.1.6)
- 26 unit tests, including the official signature vector from the
  VeChain SDK for JavaScript and an independent vector with recovery
  byte 1
- Example: `example/phase1/signature_example.dart`

### Design Decisions

- Signatures use RFC 6979 (a deterministic nonce derived with
  HMAC-SHA256), so the same hash and key always give the same
  signature, matching the official SDK byte for byte
- Signatures are always normalized to a low S, because the VeChainThor
  transaction pool rejects high-S signatures (including the gas payer
  signature under VIP-191) to prevent signature malleability
- `VeChainSignature.fromBytes` rejects a high S, where the official
  SDK accepts it; such a signature would be rejected by the network
  anyway, so the SDK reports it early with a clear message
- The recovery byte is 0 or 1, as in the official SDK, not 27 or 28 as
  in Ethereum transactions
- Only 32-byte hashes can be signed or recovered; the SDK never signs a
  raw message

### Status

Phase 1 in progress: signatures and public key recovery complete and
verified against the official VeChain signature vector.   
Not ready for production use.   
Next: Mnemonic (BIP-39) (`0.0.6-dev`). 

## 0.0.4-dev

Phase 1 in progress: secp256k1 key pairs, address derivation, and the
EIP-55 address checksum.

### Added

- `VeChainKeyPair.generate`, using `Random.secure()` and discarding any
  value outside the valid range [1, n - 1]
- `VeChainKeyPair.fromPrivateKey`, validating the key length and range
- `VeChainKeyPair` getters for the private key, the 65-byte uncompressed
  public key, the 33-byte compressed public key, and the address
- `VeChainAddress.fromPublicKey` (compressed or uncompressed key),
  `VeChainAddress.parse`, and `VeChainAddress.fromBytes`
- `VeChainAddress.toString` with the EIP-55 mixed-case checksum, and
  value equality by bytes
- `VeChainCryptoException` for invalid keys and curve points, and
  `VeChainAddressException` for invalid addresses
- 67 unit tests, including the official key and address vectors from
  the VeChain SDK for JavaScript and the EIP-55 specification vectors
- Example: `example/phase1/keypair_example.dart`

### Design Decisions

- `VeChainAddress.parse` enforces EIP-55: a mixed-case address must
  match its checksum; the official SDK accepts any mixed case without
  checking it
- Short addresses are rejected instead of being padded with zeros, as
  the official `Address.of` does, because padding produces a different
  valid-looking address
- Public keys are decoded and validated explicitly: only `0x02`/`0x03`
  (33 bytes) or `0x04` (65 bytes), with the curve equation checked and
  compressed points decompressed by the SDK itself, because
  pointycastle's `decodePoint` skips the on-curve check for
  uncompressed points
- Key pair getters return copies and `toString` shows only the address;
  private key bytes cannot be reliably wiped from memory in Dart, so the
  SDK limits exposure instead of promising to erase them
- secp256k1 operations live in an internal `VeChainSecp256k1` class
  shared by keys and addresses; it is not exported

### Status

Phase 1 in progress: key pairs, address derivation and the EIP-55
checksum complete and verified against the official VeChain vectors.  
Not ready for production use.  
Next: Signatures and public key recovery (`0.0.5-dev`).

## 0.0.3-dev

Phase 1 in progress: the two hash functions VeChainThor uses, and a
strict hex codec.

### Added

- `VeChainHash.blake2b256` and `VeChainHash.keccak256`, each returning
  32 bytes
- `VeChainHash.blake2b256Concat` and `VeChainHash.keccak256Concat`,
  which hash several parts as if they were concatenated, mirroring the
  node's multi-input hash functions
- `VeChainHex.encode` (always `0x` plus lowercase digits) and
  `VeChainHex.decode` (optional `0x` prefix, any case)
- `VeChainCodecException`, thrown for invalid hex strings
- 33 unit tests, including the official BLAKE2b-256 and Keccak-256
  vectors from the VeChain SDK for JavaScript
- Example: `example/phase1/hash_example.dart`

### Design Decisions

- Keccak-256 is the legacy Keccak used by Ethereum and by the
  VeChainThor node (`NewLegacyKeccak256`), not SHA3-256; a dedicated
  test guards against mixing them up
- BLAKE2b is configured with a 32-byte digest explicitly, because the
  pointycastle default is 64 bytes
- `VeChainHex.decode` rejects an odd number of digits instead of
  padding with a leading zero as the official `Hex` type does: this
  codec handles bytes (hashes, addresses, signatures), where a missing
  digit is a copy error, not an equivalent value

### Status

Phase 1 in progress: hashing (BLAKE2b-256, Keccak-256) and the hex
codec complete and verified against the official VeChain vectors.  
Not ready for production use.  
Next: Keypair, address and checksum (`0.0.4-dev`).

## 0.0.2-dev

Phase 1 in progress: network configuration, the identity every
transaction depends on.

### Added

- `VeChainNetwork`: an immutable network definition with `name`,
  `genesisId`, `nodeUrl`, a derived `chainTag`, and a `nodeUri` getter
- Official networks as `const` values, usable as default parameters:
  `VeChainNetwork.mainnet` (chain tag `0x4a`),
  `VeChainNetwork.testnet` (`0x27`) and `VeChainNetwork.solo` (`0xf6`)
- `VeChainNetwork.custom` for private or local nodes, with validation:
  non-empty name, a genesis ID of `0x` plus 64 hex characters, and an
  absolute `http`/`https` node URL with a host
- Input normalization in `VeChainNetwork.custom`: surrounding
  whitespace is trimmed, the genesis ID is lowercased, and trailing
  slashes are removed from the node URL
- Value equality (`==` and `hashCode`) and a readable `toString` that
  shows the chain tag in hex
- `VeChainNetworkException`, thrown for any invalid network definition
- 27 unit tests covering the official constants, custom networks,
  normalization, equality, and every validation error
- Example: `example/phase1/network_example.dart`

### Design Decisions

- The chain tag is derived from the last byte of the genesis ID
  instead of being stored, so a network with an inconsistent chain tag
  cannot be built
- `nodeUrl` is a `String` rather than a `Uri`, because `Uri` cannot be
  `const`; official networks need to be `const` to work as default
  parameter values
- The solo node uses `http://127.0.0.1:8669` instead of `localhost`,
  following the official SDK, which does so to avoid IPv6 resolution
  issues
- The EVM chain ID (`0x186a9` on mainnet, `0x186aa` on testnet) is
  intentionally left out: native VeChain transactions use the chain
  tag, and the EVM chain ID will be added with the contracts phase

## 0.0.1-dev

### Added

- Project scaffolding: package structure, MIT license, lint rules
  (`very_good_analysis`), CI workflow, and `pre_commit` scripts for
  macOS/Linux (`.sh`) and Windows (`.ps1`)
- Test layout: unit tests in `test/src/` mirroring `lib/src/`, and
  integration tests against the VeChain testnet in `test/integration/`
  