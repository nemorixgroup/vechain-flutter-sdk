import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:vechain_flutter_sdk/vechain_flutter_sdk.dart';

// ---- Helpers ----

/// The official vechain-sdk-js test address, in EIP-55 form.
final _address = VeChainAddress.parse(
  '0x769E8AA372c8309c834EA6749B88861FF73581FF',
);

/// The same address in lowercase, as it appears in request paths.
const _addressPath = '/accounts/0x769e8aa372c8309c834ea6749b88861ff73581ff';

/// A testnet client whose requests are answered by [handler].
VeChainThorClient _client(MockClientHandler handler) => VeChainThorClient(
      VeChainNetwork.testnet,
      httpClient: MockClient(handler),
    );

/// A JSON response with status 200.
http.Response _json(Object? body) => http.Response(jsonEncode(body), 200);

/// A client that fails the test if any request is sent.
VeChainThorClient _noRequestClient() => _client(
      (_) async => fail('no request should be sent'),
    );

/// Matches a [VeChainThorException] of [type].
Matcher _throwsThor(VeChainThorErrorType type) => throwsA(
      isA<VeChainThorException>().having((e) => e.type, 'type', type),
    );

void main() {
  test('client.accounts is created once', () {
    final client = _noRequestClient();

    expect(identical(client.accounts, client.accounts), isTrue);
  });

  // ---- getAccount ----

  group('getAccount', () {
    test('reads the account at best, with the address in lowercase', () async {
      late Uri url;
      final client = _client((request) async {
        url = request.url;
        return _json({
          'balance': '0x47ff1f90327aa0f8e',
          'energy': '0xcf624158d591398',
          'hasCode': false,
        });
      });

      final account = await client.accounts.getAccount(_address);

      expect(url.path, _addressPath);
      expect(url.hasQuery, isFalse);
      expect(account.balance, BigInt.parse('83006399998987997070'));
      expect(account.energy, BigInt.parse('933973647710294936'));
      expect(account.hasCode, isFalse);
    });

    test('sends the revision in the query', () async {
      late Uri url;
      final client = _client((request) async {
        url = request.url;
        return _json({'balance': '0x0', 'energy': '0x0', 'hasCode': false});
      });

      await client.accounts.getAccount(
        _address,
        revision: VeChainRevision.number(1000),
      );

      expect(url.queryParameters, {'revision': '1000'});
    });

    test('rejects the next revision without sending a request', () {
      expect(
        () => _noRequestClient().accounts.getAccount(
              _address,
              revision: VeChainRevision.next,
            ),
        throwsArgumentError,
      );
    });

    test('an answer that is not an object is an invalid response', () async {
      final client = _client((_) async => _json(null));

      await expectLater(
        client.accounts.getAccount(_address),
        _throwsThor(VeChainThorErrorType.invalidResponse),
      );
    });

    test('a node error keeps its type and status', () async {
      final client = _client(
        (_) async => http.Response('revision: leveldb: not found', 400),
      );

      await expectLater(
        client.accounts.getAccount(_address),
        throwsA(
          isA<VeChainThorException>()
              .having((e) => e.type, 'type', VeChainThorErrorType.http)
              .having((e) => e.statusCode, 'statusCode', 400),
        ),
      );
    });
  });

  // ---- getCode ----

  group('getCode', () {
    test('decodes the bytecode', () async {
      late Uri url;
      final client = _client((request) async {
        url = request.url;
        return _json({'code': '0x6060604052'});
      });

      final code = await client.accounts.getCode(_address);

      expect(url.path, '$_addressPath/code');
      expect(code, [0x60, 0x60, 0x60, 0x40, 0x52]);
    });

    test('returns empty bytes for an account that is not a contract', () async {
      final client = _client((_) async => _json({'code': '0x'}));

      expect(await client.accounts.getCode(_address), isEmpty);
    });

    test('a code that is not hex is an invalid response', () async {
      final client = _client((_) async => _json({'code': 'not hex'}));

      await expectLater(
        client.accounts.getCode(_address),
        _throwsThor(VeChainThorErrorType.invalidResponse),
      );
    });
  });

  // ---- getStorage ----

  group('getStorage', () {
    test('reads the 32-byte value at a key', () async {
      late Uri url;
      final value = '0x${'0' * 63}1';
      final client = _client((request) async {
        url = request.url;
        return _json({'value': value});
      });

      final key = Uint8List(32)..[31] = 1;
      final result = await client.accounts.getStorage(
        _address,
        key,
        revision: VeChainRevision.finalized,
      );

      expect(url.path, '$_addressPath/storage/0x${'0' * 63}1');
      expect(url.queryParameters, {'revision': 'finalized'});
      expect(result, Uint8List(32)..[31] = 1);
    });

    test('rejects a key that is not 32 bytes without sending a request', () {
      expect(
        () => _noRequestClient().accounts.getStorage(_address, Uint8List(31)),
        throwsArgumentError,
      );
    });

    test('a value that is not 32 bytes is an invalid response', () async {
      final client = _client((_) async => _json({'value': '0x01'}));

      await expectLater(
        client.accounts.getStorage(_address, Uint8List(32)),
        _throwsThor(VeChainThorErrorType.invalidResponse),
      );
    });
  });
}
