import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:vechain_flutter_sdk/vechain_flutter_sdk.dart';

// ---- Helpers ----

const _testnetGenesisId =
    '0x000000000b2bce3c70bc649a02749e8687721b09ed2e15997f466536b20bb127';

/// A client for testnet whose requests are answered by [handler].
VeChainThorClient _client(
  MockClientHandler handler, {
  VeChainNetwork network = VeChainNetwork.testnet,
  Duration timeout = VeChainThorClient.defaultTimeout,
}) =>
    VeChainThorClient(
      network,
      httpClient: MockClient(handler),
      timeout: timeout,
    );

/// A JSON response with [status].
http.Response _json(Object? body, {int status = 200}) =>
    http.Response(jsonEncode(body), status);

/// Matches a [VeChainThorException] of [type] whose message contains
/// [text].
Matcher _throwsThor(VeChainThorErrorType type, [String text = '']) => throwsA(
      isA<VeChainThorException>()
          .having((e) => e.type, 'type', type)
          .having((e) => e.message, 'message', contains(text)),
    );

/// An HTTP client that records whether it was closed.
class _TrackingClient extends http.BaseClient {
  bool closed = false;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      throw UnimplementedError();

  @override
  void close() => closed = true;
}

void main() {
  // ---- Constructor ----

  group('VeChainThorClient constructor', () {
    test('keeps the network and uses a 10 second default timeout', () {
      final client = VeChainThorClient(VeChainNetwork.testnet);

      expect(client.network, VeChainNetwork.testnet);
      expect(client.timeout, const Duration(seconds: 10));
      client.close();
    });

    test('rejects a timeout that is not greater than zero', () {
      expect(
        () => VeChainThorClient(VeChainNetwork.testnet, timeout: Duration.zero),
        throwsArgumentError,
      );
    });

    test('toString shows the network, node URL and timeout', () {
      final client = VeChainThorClient(VeChainNetwork.testnet);

      expect(
        client.toString(),
        'VeChainThorClient(network: testnet, '
        'nodeUrl: https://testnet.vechain.org, timeout: 10000 ms)',
      );
      client.close();
    });
  });

  // ---- GET ----

  group('get', () {
    test('sends a JSON GET to the node URL and decodes the body', () async {
      late http.Request sent;
      final client = _client((request) async {
        sent = request;
        return _json({'number': 1});
      });

      final result = await client.get('/blocks/best');

      expect(sent.method, 'GET');
      expect(sent.url.toString(), 'https://testnet.vechain.org/blocks/best');
      expect(sent.headers['accept'], 'application/json');
      expect(result, {'number': 1});
    });

    test('adds query parameters to the URL', () async {
      late Uri url;
      final client = _client((request) async {
        url = request.url;
        return _json(<String, Object>{});
      });

      await client.get('/blocks/best', query: {'expanded': 'true'});

      expect(
        url.toString(),
        'https://testnet.vechain.org/blocks/best?expanded=true',
      );
    });

    test('keeps a path prefix of the node URL', () async {
      late Uri url;
      final network = VeChainNetwork.custom(
        name: 'gateway',
        genesisId: _testnetGenesisId,
        nodeUrl: 'https://gateway.example.com/thor/',
      );
      final client = _client(
        (request) async {
          url = request.url;
          return _json(<String, Object>{});
        },
        network: network,
      );

      await client.get('/blocks/best');

      expect(url.toString(), 'https://gateway.example.com/thor/blocks/best');
    });

    test('returns null when the node answers null (missing block)', () async {
      final client = _client((_) async => _json(null));

      expect(await client.get('/blocks/999999999'), isNull);
    });

    test('rejects a path that does not start with /', () {
      final client = _client((_) async => _json(null));

      expect(() => client.get('blocks/best'), throwsArgumentError);
    });
  });

  // ---- POST ----

  group('post', () {
    test('sends the body as JSON and decodes the answer', () async {
      late http.Request sent;
      final client = _client((request) async {
        sent = request;
        return _json([
          {'reverted': false},
        ]);
      });

      final result = await client.post(
        '/accounts/*',
        body: {'clauses': <Object>[]},
        query: {'revision': 'next'},
      );

      expect(sent.method, 'POST');
      expect(
        sent.url.toString(),
        'https://testnet.vechain.org/accounts/*?revision=next',
      );
      expect(sent.headers['content-type'], 'application/json');
      expect(jsonDecode(sent.body), {'clauses': <Object>[]});
      expect(result, [
        {'reverted': false},
      ]);
    });
  });

  // ---- Errors ----

  group('errors', () {
    test('an HTTP error includes the status and the node text', () async {
      final client = _client(
        (_) async => http.Response('revision: invalid format', 400),
      );

      await expectLater(
        client.get('/blocks/xyz'),
        throwsA(
          isA<VeChainThorException>()
              .having((e) => e.type, 'type', VeChainThorErrorType.http)
              .having((e) => e.statusCode, 'statusCode', 400)
              .having(
                (e) => e.message,
                'message',
                'Node error: HTTP 400 (GET /blocks/xyz): '
                    'revision: invalid format',
              ),
        ),
      );
    });

    test('an HTML error page is left out of the message', () async {
      final client = _client(
        (_) async =>
            http.Response('<html><body>Bad Gateway</body></html>', 502),
      );

      await expectLater(
        client.get('/blocks/best'),
        throwsA(
          isA<VeChainThorException>().having(
            (e) => e.message,
            'message',
            'Node error: HTTP 502 (GET /blocks/best)',
          ),
        ),
      );
    });

    test('a long error text is shortened to 200 characters', () async {
      final client = _client((_) async => http.Response('x' * 500, 500));

      await expectLater(
        client.get('/blocks/best'),
        throwsA(
          isA<VeChainThorException>().having(
            (e) => e.message,
            'message',
            endsWith(': ${'x' * 200}...'),
          ),
        ),
      );
    });

    test('a body that is not JSON is an invalid response', () async {
      final client = _client((_) async => http.Response('not json', 200));

      await expectLater(
        client.get('/blocks/best'),
        throwsA(
          isA<VeChainThorException>()
              .having(
                (e) => e.type,
                'type',
                VeChainThorErrorType.invalidResponse,
              )
              .having((e) => e.statusCode, 'statusCode', 200),
        ),
      );
    });

    test('a connection failure is a network error without status', () async {
      final client = _client(
        (_) async => throw http.ClientException('Connection refused'),
      );

      await expectLater(
        client.get('/blocks/best'),
        throwsA(
          isA<VeChainThorException>()
              .having((e) => e.type, 'type', VeChainThorErrorType.network)
              .having((e) => e.statusCode, 'statusCode', isNull)
              .having(
                (e) => e.message,
                'message',
                contains('Connection refused'),
              ),
        ),
      );
    });

    test('a node slower than the timeout is a timeout error', () async {
      final client = _client(
        (_) async {
          await Future<void>.delayed(const Duration(seconds: 2));
          return _json(null);
        },
        timeout: const Duration(milliseconds: 50),
      );

      await expectLater(
        client.get('/blocks/best'),
        _throwsThor(VeChainThorErrorType.timeout, 'within 50 ms'),
      );
    });
  });

  // ---- verifyNetwork ----

  group('verifyNetwork', () {
    test('passes when the genesis ID matches, in any letter case', () async {
      late Uri url;
      final client = _client((request) async {
        url = request.url;
        return _json({'number': 0, 'id': _testnetGenesisId.toUpperCase()});
      });

      await expectLater(client.verifyNetwork(), completes);
      expect(url.path, '/blocks/0');
    });

    test('throws wrongNetwork when the genesis ID differs', () async {
      final client = _client(
        (_) async => _json({'number': 0, 'id': '0x${'0' * 64}'}),
      );

      await expectLater(
        client.verifyNetwork(),
        _throwsThor(VeChainThorErrorType.wrongNetwork, 'testnet expects'),
      );
    });

    test('throws invalidResponse when the node has no genesis block', () async {
      final client = _client((_) async => _json(null));

      await expectLater(
        client.verifyNetwork(),
        _throwsThor(VeChainThorErrorType.invalidResponse, 'no "id"'),
      );
    });
  });

  // ---- close ----

  group('close', () {
    test('leaves an injected HTTP client open', () {
      final httpClient = _TrackingClient();

      VeChainThorClient(VeChainNetwork.testnet, httpClient: httpClient).close();

      expect(httpClient.closed, isFalse);
    });

    test('requests after closing its own client fail as network', () async {
      final client = VeChainThorClient(VeChainNetwork.testnet)..close();

      await expectLater(
        client.get('/blocks/best'),
        _throwsThor(VeChainThorErrorType.network),
      );
    });
  });
}
