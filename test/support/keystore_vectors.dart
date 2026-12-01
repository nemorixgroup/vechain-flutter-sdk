/// Keystore test vectors.
///
/// The go-ethereum vectors come from
/// https://github.com/ethereum/go-ethereum/blob/master/accounts/keystore/testdata/v3_test_vector.json
/// The scrypt vector published on ethereum.org is not used: its listed
/// derived key does not match its own parameters.
///
/// The VeChain vector encrypts the official vechain-sdk-js test key
/// with the official keystore test password and scrypt parameters
/// (`N = 131072`, `r = 8`, `p = 1`), using a fixed salt and IV. It was
/// computed with two independent scrypt implementations (OpenSSL and
/// pycryptodome), which gave the same derived key.
library;

/// A Web3 Secret Storage keystore with its password and expected key.
typedef KeystoreVector = ({
  String json,
  String password,
  String privateKey,
  String address,
});

/// go-ethereum: the Web3 Secret Storage PBKDF2 test vector.
const KeystoreVector gethPbkdf2Vector = (
  json: '''
{
  "crypto": {
    "cipher": "aes-128-ctr",
    "cipherparams": {"iv": "6087dab2f9fdbbfaddc31a909735c1e6"},
    "ciphertext": "5318b4d5bcd28de64ee5559e671353e16f075ecae9f99c7a79a38af5f869aa46",
    "kdf": "pbkdf2",
    "kdfparams": {
      "c": 262144,
      "dklen": 32,
      "prf": "hmac-sha256",
      "salt": "ae3cd4e7013836a3df6bd7241b12db061dbe2c6785853cce422d148a624ce0bd"
    },
    "mac": "517ead924a9d0dc3124507e3393d175ce3ff7c1e96529c6c555ce9e51205e9b2"
  },
  "id": "3198bc9c-6672-5ab3-d995-4942343ae5b6",
  "version": 3
}
''',
  password: 'testpassword',
  privateKey:
      '0x7a28b5ba57c53603b0b07b56bba752f7784bf506fa95edc395f5cf6c7514fe9d',
  address: '0x008aeeda4d805471df9b2a5b0f38a0c3bcba786b',
);

/// go-ethereum: the original Web3 Secret Storage scrypt test vector
/// (`n = 262144`, `r = 1`, `p = 8`).
const KeystoreVector gethScryptVector = (
  json: '''
{
  "crypto": {
    "cipher": "aes-128-ctr",
    "cipherparams": {"iv": "83dbcc02d8ccb40e466191a123791e0e"},
    "ciphertext": "d172bf743a674da9cdad04534d56926ef8358534d458fffccd4e6ad2fbde479c",
    "kdf": "scrypt",
    "kdfparams": {
      "dklen": 32,
      "n": 262144,
      "r": 1,
      "p": 8,
      "salt": "ab0c7876052600dd703518d6fc3fe8984592145b591fc8fb5c6d43190334ba19"
    },
    "mac": "2103ac29920d71da29f15d75b4a16dbe95cfd7ff8faea1056c33131d846e3097"
  },
  "id": "3198bc9c-6672-5ab3-d995-4942343ae5b6",
  "version": 3
}
''',
  password: 'testpassword',
  privateKey:
      '0x7a28b5ba57c53603b0b07b56bba752f7784bf506fa95edc395f5cf6c7514fe9d',
  address: '0x008aeeda4d805471df9b2a5b0f38a0c3bcba786b',
);

/// go-ethereum: a keystore whose secret is a 31-byte key.
const String geth31ByteKeyJson = '''
{
  "crypto": {
    "cipher": "aes-128-ctr",
    "cipherparams": {"iv": "e0c41130a323adc1446fc82f724bca2f"},
    "ciphertext": "9517cd5bdbe69076f9bf5057248c6c050141e970efa36ce53692d5d59a3984",
    "kdf": "scrypt",
    "kdfparams": {
      "dklen": 32,
      "n": 2,
      "r": 8,
      "p": 1,
      "salt": "711f816911c92d649fb4c84b047915679933555030b3552c1212609b38208c63"
    },
    "mac": "d5e116151c6aa71470e67a7d42c9620c75c4d23229847dcc127794f0732b0db5"
  },
  "id": "fecfc4ce-e956-48fd-953b-30f8b52ed66c",
  "version": 3
}
''';

/// go-ethereum: a keystore whose secret is a 30-byte key.
const String geth30ByteKeyJson = '''
{
  "crypto": {
    "cipher": "aes-128-ctr",
    "cipherparams": {"iv": "3ca92af36ad7c2cd92454c59cea5ef00"},
    "ciphertext": "108b7d34f3442fc26ab1ab90ca91476ba6bfa8c00975a49ef9051dc675aa",
    "kdf": "scrypt",
    "kdfparams": {
      "dklen": 32,
      "n": 2,
      "r": 8,
      "p": 1,
      "salt": "d0769e608fb86cda848065642a9c6fa046845c928175662b8e356c77f914cd3b"
    },
    "mac": "75d0e6759f7b3cefa319c3be41680ab6beea7d8328653474bd06706d4cc67420"
  },
  "id": "a37e1559-5955-450d-8075-7b8931b392b2",
  "version": 3
}
''';

/// The official VeChain keystore parameters applied to the official
/// vechain-sdk-js test key, with a fixed salt (`00..1f`), IV (`00..0f`)
/// and id.
const KeystoreVector vechainKeystoreVector = (
  json: '''
{
  "address": "769e8aa372c8309c834ea6749b88861ff73581ff",
  "crypto": {
    "cipher": "aes-128-ctr",
    "cipherparams": {"iv": "000102030405060708090a0b0c0d0e0f"},
    "ciphertext": "5e6a067d0456b82e144aca09b44bde7a731e3039ce005b937643ea6dddc39cd9",
    "kdf": "scrypt",
    "kdfparams": {
      "dklen": 32,
      "n": 131072,
      "p": 1,
      "r": 8,
      "salt": "000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f"
    },
    "mac": "f0493347b4fb97205fb7e51b866bff49e26338ff53e76a096af170036ac2d87c"
  },
  "id": "8c3e5a1f-2b4d-4e6f-9a0b-1c2d3e4f5a6b",
  "version": 3
}
''',
  password: 'password bla bla bla',
  privateKey:
      '0x5434c159b817c377a55f6be66369622976014e78bce2adfd3e44e5de88ce502f',
  address: '0x769E8AA372c8309c834EA6749B88861FF73581FF',
);

/// The fixed salt of [vechainKeystoreVector].
const String vechainKeystoreSalt =
    '0x000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';

/// The fixed IV of [vechainKeystoreVector].
const String vechainKeystoreIv = '0x000102030405060708090a0b0c0d0e0f';

/// The fixed id of [vechainKeystoreVector].
const String vechainKeystoreId = '8c3e5a1f-2b4d-4e6f-9a0b-1c2d3e4f5a6b';
