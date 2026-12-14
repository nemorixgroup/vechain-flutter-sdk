[![License: MIT](https://img.shields.io/badge/License-MIT-teal.svg)](https://opensource.org/licenses/MIT)
[![Dart](https://img.shields.io/badge/Dart-3.x-teal.svg)](https://dart.dev)
[![Flutter](https://img.shields.io/badge/Flutter-3.x-blue.svg)](https://flutter.dev)
[![CI](https://github.com/nemorixgroup/vechain-flutter-sdk/actions/workflows/ci.yml/badge.svg)](https://github.com/nemorixgroup/vechain-flutter-sdk/actions)
[![Status](https://img.shields.io/badge/Status-Fase%201%20En%20Progreso-red.svg)](https://github.com/nemorixgroup/vechain-flutter-sdk/blob/main)

[English](README.md) | **Español**

# vechain_flutter_sdk

SDK nativo de Flutter/Dart para la blockchain VeChainThor.
Dart puro · Sin platform channels · MIT · pub.dev

> **Estado: Desarrollo temprano** - la API aún no es estable.
> Fase 1 (Fundamentos) en progreso. Ver
> [CHANGELOG.md](CHANGELOG.md) para más detalles.

Diseñado para ser la **base de apps móviles X-to-Earn en VeChain**:
wallets, transacciones multi-cláusula, fees dinámicos (Galactica), fee
delegation nativa (VIP-191), smart contracts e integración con
VeBetterDAO, todo en un paquete Dart nativo.

## Roadmap (v1.0.0)

| Fase | Foco | Versiones | Estado |
|------|------|-----------|--------|
| 1 | Fundamentos (redes, llaves, mnemónicos, HD wallet, keystore) | `0.0.1-dev` a `0.1.0-dev` | ✅ Completada |
| 2 | Cliente Thor REST (cuentas, bloques, recibos, fees) | `0.1.1-dev` a `0.2.0-dev` | 🔄 En progreso |
| 3 | Transacciones (cláusulas, intrinsic gas, legacy y dynamic fee) | `0.3.x` | ⏳ Planificado |
| 4 | Fee delegation (VIP-191, gas payer local y remoto) | `0.4.x` | ⏳ Planificado |
| 5 | Contratos y tokens (ABI, ERC-20, eventos) | `0.5.x` | ⏳ Planificado |
| 6 | Integración VeBetter (B3TR, VOT3, recompensas X2Earn) | `0.6.x` | ⏳ Planificado |
| 7 | Certificados (VIP-192) y app de ejemplo | `0.7.x` | ⏳ Planificado |
| - | Release estable | `1.0.0` | ⏳ Planificado |


## Documentación y Knowledge Base

Este SDK está construido sobre la [VeChain Knowledge Base](https://github.com/nemorixgroup/VeChain-Knowledge-Base),
una guía para principiantes sobre VeChainThor que cubre su consenso, el
modelo de dos tokens, el modelo de transacción, la fee delegation y el
ecosistema VeBetterDAO. Lectura recomendada antes de entrar a los
detalles internos del SDK.

Cada decisión de implementación detrás de este SDK (elección de
bibliotecas, estándares de codificación y verificación contra las
especificaciones oficiales) está documentada en
[docs-sdk/](https://github.com/nemorixgroup/VeChain-Knowledge-Base/tree/main/docs-sdk).

## Instalación

```yaml
# pubspec.yaml
dependencies:
  vechain_flutter_sdk: ^0.1.2-dev
```

```bash
flutter pub get
```

## Inicio rápido

```dart
import 'dart:convert';
import 'dart:typed_data';

import 'package:vechain_flutter_sdk/vechain_flutter_sdk.dart';

// Las redes oficiales son valores const predefinidos, así que pueden
// usarse como parámetros por defecto. El chain tag se deriva del ID del
// bloque génesis (su último byte), así que nunca pueden contradecirse.
const network = VeChainNetwork.testnet;
print(network.chainTag); // 39 (0x27)
print(network.nodeUrl); // https://testnet.vechain.org
```

```dart
// Una red personalizada apunta a tu propio nodo. Las entradas se
// validan y normalizan (genesis ID en minúsculas, sin barra final); los
// valores inválidos lanzan VeChainNetworkException en lugar de producir
// una red rota.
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
// VeChainThor usa dos hashes de 32 bytes: BLAKE2b-256 para el hash de
// firma y el ID de las transacciones, y Keccak-256 (Keccak legacy, como
// en Ethereum, no SHA3-256) para direcciones y codificación ABI.
final data = Uint8List.fromList(utf8.encode('VeChainThor'));
final blake = VeChainHash.blake2b256(data); // Uint8List, 32 bytes
final keccak = VeChainHash.keccak256(data); // Uint8List, 32 bytes

// Hashear varias partes es igual a hashearlas unidas, tal como el nodo
// construye el ID de una transacción a partir de su hash de firma y el
// sender.
final txIdLike = VeChainHash.blake2b256Concat([blake, keccak]);
```

```dart
// VeChainHex convierte bytes a los strings con prefijo 0x que usan las
// APIs de VeChainThor. La decodificación es estricta: un dígito faltante
// se rechaza, nunca se rellena, porque el valor rellenado serían bytes
// distintos.
print(VeChainHex.encode(blake)); // 0x... (64 dígitos hex en minúsculas)
final bytes = VeChainHex.decode('0xCAFE'); // [202, 254]
VeChainHex.decode('0xabc'); // lanza VeChainCodecException
```

```dart
// Un key pair contiene una llave privada secp256k1, su llave pública en
// ambos formatos y la dirección de la cuenta. Al imprimirlo solo se
// muestra la dirección, así que un key pair en un log nunca expone su
// llave privada.
final keyPair = VeChainKeyPair.generate();
print(keyPair.address); // 0x... (checksum EIP-55)
print(keyPair.publicKey.length); // 65 (sin comprimir)
print(keyPair.compressedPublicKey.length); // 33

// Restaurar desde la llave privada siempre da la misma cuenta.
final restored = VeChainKeyPair.fromPrivateKey(keyPair.privateKey);
print(restored.address == keyPair.address); // true
```

```dart
// Las direcciones se validan de forma estricta. Las formas todo en
// minúsculas o todo en mayúsculas no llevan checksum y se aceptan; una
// dirección con mayúsculas y minúsculas mezcladas debe coincidir con su
// checksum EIP-55, así se detecta un carácter mal copiado. Las
// direcciones cortas se rechazan, nunca se rellenan con ceros.
final address = VeChainAddress.parse(
  '0x769e8aa372c8309c834ea6749b88861ff73581ff',
);
print(address); // 0x769E8AA372c8309c834EA6749B88861FF73581FF
VeChainAddress.parse('0x769F8AA372c8309c834EA6749B88861FF73581FF');
// lanza VeChainAddressException (checksum no coincide)
```

```dart
// La firma se aplica sobre un hash de 32 bytes. Las firmas son
// deterministas (RFC 6979) y siempre tienen una S baja, porque el
// txpool de VeChainThor rechaza las firmas con S alta. El nodo recupera
// al firmante desde la propia firma, así que ninguna llave pública
// viaja con ella.
final hash = VeChainHash.keccak256(
  Uint8List.fromList(utf8.encode('hello world')),
);
final signature = keyPair.sign(hash); // VeChainSignature, 65 bytes
print(signature.recovery); // 0 o 1 (no 27/28 como en Ethereum)
print(signature.recoverAddress(hash) == keyPair.address); // true
```

```dart
// Un mnemónico es el respaldo legible de una wallet: de 12 a 24 palabras
// en inglés (BIP-39) con un checksum incorporado. Al parsearlo se
// normalizan mayúsculas y espacios; una palabra mal escrita o cambiada
// de lugar se rechaza, y los errores indican solo la posición de la
// palabra incorrecta, nunca la palabra.
final mnemonic = VeChainMnemonic.generate(); // 12 palabras por defecto
final restored = VeChainMnemonic.parse(mnemonic.phrase);

// La seed de 64 bytes alimenta el HD wallet. La passphrase vacía por
// defecto coincide con el SDK oficial de VeChain.
final seed = restored.toSeed(); // Uint8List, 64 bytes
print(mnemonic); // VeChainMnemonic(12 words), nunca las palabras
```

```dart
// Un HD wallet deriva todas las cuentas a partir de un solo mnemónico.
// Las cuentas de VeChainThor viven en m/44'/818'/0'/0/i (818 es el coin
// type registrado de VeChain), y fromMnemonic devuelve ese nodo por
// defecto.
final root = VeChainHDKey.fromMnemonic(mnemonic);
final account0 = root.deriveChild(0); // primera cuenta
print(account0.address); // 0x... (checksum EIP-55)
final signer = account0.keyPair; // VeChainKeyPair, listo para firmar

// Una copia watch-only (llave pública + chain code) deriva las mismas
// direcciones sin ninguna llave privada; por ejemplo, en un servidor
// que solo necesita recibir fondos.
final watcher = VeChainHDKey.fromPublicKey(root.publicKey, root.chainCode);
print(watcher.deriveChild(0).address == account0.address); // true
```

```dart
// Un keystore guarda una llave privada cifrada con una contraseña (el
// formato Web3 Secret Storage que usa VeChain: scrypt + AES-128-CTR).
// El cifrado y el descifrado ejecutan scrypt en un isolate aparte, así
// que la UI sigue respondiendo. Las contraseñas deben ser ASCII, para
// que el keystore se abra igual en cualquier wallet.
final keystore = await VeChainKeystore.encrypt(signer, 'my password');
final json = keystore.toJsonString(); // guarda esto, nunca la llave en claro

final restored = VeChainKeystore.parse(json);
final unlocked = await restored.decrypt('my password'); // VeChainKeyPair
print(unlocked.address == signer.address); // true
```

```dart
// Fase 2: un cliente para la API REST de un nodo. verifyNetwork()
// revisa el bloque génesis del nodo, así una URL mal escrita nunca deja
// a la app en la cadena equivocada. Cada falla es una
// VeChainThorException con un tipo (network, timeout, http,
// invalidResponse, wrongNetwork).
final client = VeChainThorClient(VeChainNetwork.testnet); // timeout de 10 s
try {
  await client.verifyNetwork();
  final best = await client.get('/blocks/best'); // JSON decodificado
  print(best);
} on VeChainThorException catch (e) {
  print('${e.type.name}: ${e.message}');
} finally {
  client.close();
}
```

```dart
// Cuentas: saldos de VET y VTHO como BigInt exactos en wei.
// VeChainUnits los convierte a texto y de vuelta sin perder un wei.
// Un VeChainRevision lee la cuenta en un bloque pasado.
final account = await client.accounts.getAccount(signer.address);
print(VeChainUnits.format(account.balance)); // VET, por ejemplo "12.5"
print(VeChainUnits.format(account.energy)); // VTHO

final atBlock = await client.accounts.getAccount(
  signer.address,
  revision: VeChainRevision.number(1000000),
);
final code = await client.accounts.getCode(signer.address); // vacío: no es un contrato
```
## Redes

| Red | Chain Tag | URL del nodo | Explorer |
|-----|-----------|--------------|----------|
| Mainnet | `0x4a` | `https://mainnet.vechain.org` | [explore.vechain.org](https://explore.vechain.org) |
| Testnet | `0x27` | `https://testnet.vechain.org` | [explore-testnet.vechain.org](https://explore-testnet.vechain.org) |
| Solo | `0xf6` | `http://127.0.0.1:8669` | Nodo local |

## Contribuciones

El SDK aún no está listo para contribuciones externas.
Sigue este repositorio para recibir actualizaciones; las contribuciones
serán bienvenidas a partir de la v1.0.0.

Ver [CONTRIBUTING.md](CONTRIBUTING.md) para las futuras pautas.

## Licencia

Licenciado bajo la [Licencia MIT](LICENSE).

## Para desarrolladores de LATAM

Este SDK se desarrolla pensando en la región:

- Documentación bilingüe (inglés / español) desde el primer módulo.
- Parte del ecosistema de SDKs de Nemorix Group para infraestructura
  financiera en LATAM (Hedera, Avalanche, XRPL, Solana, Flare,
  Stronghold, VeChain).
- Desarrollado por [Nemorix Group](https://nemorixpay.com), Ohio, USA.

Síguenos para novedades: **sdks@nemorixpay.com**

## Apoya este proyecto

Si este SDK te resulta útil a ti o a tu equipo, considera apoyar su
desarrollo. Cada contribución ayuda a cubrir infraestructura,
documentación y el tiempo invertido en construir y mantener esta
herramienta open source para la comunidad de VeChain y Flutter. ¡Gracias!

[![Buy Me a Coffee](https://img.shields.io/badge/Buy%20Me%20A%20Coffee-Support-FFDD00?logo=buy-me-a-coffee&logoColor=black)](https://buymeacoffee.com/nemorixgroupllc)
[![Sponsor](https://img.shields.io/badge/Sponsor-GitHub-EA4AAA?logo=github-sponsors&logoColor=white)](https://github.com/sponsors/nemorixgroup)
[![Ko-fi](https://img.shields.io/badge/Ko--fi-Support-FF5E5B?logo=ko-fi&logoColor=white)](https://ko-fi.com/nemorixgroupllc)

---

Construido por [Nemorix Group](https://nemorixpay.com) · MIT
