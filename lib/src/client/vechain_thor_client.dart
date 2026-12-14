import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:vechain_flutter_sdk/src/client/accounts/vechain_accounts_module.dart';
import 'package:vechain_flutter_sdk/src/exceptions/vechain_thor_exception.dart';
import 'package:vechain_flutter_sdk/src/network/vechain_network.dart';

/// A client for the REST API of a VeChainThor node ("Thorest").
///
/// Why this exists: every read from the chain (balances, blocks,
/// transactions, fees) and, later, every transaction sent, goes through
/// a node's REST API. This class owns the HTTP details in one place:
/// the base URL from a [VeChainNetwork], JSON encoding and decoding, a
/// timeout, and one error model ([VeChainThorException]).
///
/// Design decisions:
///
/// - Built on `package:http`, maintained by the Dart team, with few
///   dependencies and support for every platform, including the web.
/// - An `http.Client` can be injected. A Flutter app can pass
///   `cupertino_http` or `cronet_http`, which use the system's network
///   stack (proxies, VPNs), without the SDK depending on them.
/// - Requests time out after [defaultTimeout] (10 seconds, as in the
///   official VeChain SDK) unless another [timeout] is given. On clients
///   that support it, the connection is also aborted.
/// - [get] and [post] are public low-level methods that return the
///   decoded JSON, like the official SDK's `HttpClient`. Typed methods
///   for each endpoint arrive in later versions; these remain an escape
///   hatch for endpoints without one.
/// - [verifyNetwork] checks that the node really belongs to the
///   configured network, so an app never works against the wrong chain
///   because of a mistyped URL.
///
/// Example:
/// ```dart
/// final client = VeChainThorClient(VeChainNetwork.testnet);
/// try {
///   await client.verifyNetwork();
///   final best = await client.get('/blocks/best');
///   print(best);
/// } finally {
///   client.close();
/// }
/// ```
///
/// See:
/// - https://github.com/vechain/thor/blob/master/api/doc/thor.yaml
/// - https://github.com/vechain/vechain-sdk-js/blob/main/packages/network/src/http/SimpleHttpClient.ts
class VeChainThorClient {
  /// Creates a client for [network].
  ///
  /// - [httpClient]: an optional `http.Client` to send the requests. If
  ///   given, the app owns it and must close it; [close] leaves it open.
  /// - [timeout]: how long to wait for each request (default
  ///   [defaultTimeout]). It must be greater than zero.
  ///
  /// Example:
  /// ```dart
  /// final client = VeChainThorClient(
  ///   VeChainNetwork.mainnet,
  ///   timeout: const Duration(seconds: 20),
  /// );
  /// ```
  VeChainThorClient(
    this.network, {
    http.Client? httpClient,
    this.timeout = defaultTimeout,
  })  : _httpClient = httpClient ?? http.Client(),
        _ownsHttpClient = httpClient == null {
    if (timeout <= Duration.zero) {
      throw ArgumentError.value(
        timeout,
        'timeout',
        'must be greater than zero',
      );
    }
  }

  // ---- Constants ----

  /// The default request timeout: 10 seconds, as in the official VeChain
  /// SDK.
  static const Duration defaultTimeout = Duration(seconds: 10);

  /// The most characters of a node's error text kept in a message.
  static const int _maxErrorTextLength = 200;

  // ---- Fields ----

  /// The network this client talks to; requests go to its node URL.
  final VeChainNetwork network;

  /// How long to wait for each request before failing with
  /// [VeChainThorErrorType.timeout].
  final Duration timeout;

  final http.Client _httpClient;
  final bool _ownsHttpClient;

  // ---- Modules ----

  /// Account reads: VET and VTHO balances, contract bytecode and
  /// storage.
  late final VeChainAccountsModule accounts = VeChainAccountsModule(this);

  // ---- Requests ----

  /// Sends a GET request to [path] and returns the decoded JSON body.
  ///
  /// [path] must start with `/`, for example `/blocks/best`. Optional
  /// [query] parameters are added to the URL. The result is `null` when
  /// the node answers `null`, which is how it reports a missing block
  /// or transaction.
  ///
  /// Throws a [VeChainThorException] if the node cannot be reached, does
  /// not answer in time, answers with an HTTP error, or answers with
  /// invalid JSON.
  ///
  /// Example:
  /// ```dart
  /// final block = await client.get('/blocks/best');
  /// ```
  Future<Object?> get(String path, {Map<String, String>? query}) =>
      _send('GET', path, query: query);

  /// Sends a POST request to [path] with [body] encoded as JSON, and
  /// returns the decoded JSON response.
  ///
  /// [path] must start with `/`. Optional [query] parameters are added to
  /// the URL.
  ///
  /// Throws a [VeChainThorException] in the same cases as [get].
  ///
  /// Example:
  /// ```dart
  /// final result = await client.post(
  ///   '/accounts/*',
  ///   body: {'clauses': <Object>[]},
  /// );
  /// ```
  Future<Object?> post(
    String path, {
    Object? body,
    Map<String, String>? query,
  }) =>
      _send('POST', path, body: body, query: query, hasBody: true);

  // ---- Network check ----

  /// Checks that the node belongs to [network], by comparing the ID of
  /// its genesis block (block 0) with [VeChainNetwork.genesisId].
  ///
  /// Call it once after creating the client, before relying on the node,
  /// so a mistyped node URL cannot make the app work on the wrong chain.
  ///
  /// Throws a [VeChainThorException] of type
  /// [VeChainThorErrorType.wrongNetwork] if the IDs differ, and of the
  /// usual types if the request fails.
  ///
  /// Example:
  /// ```dart
  /// await VeChainThorClient(VeChainNetwork.testnet).verifyNetwork();
  /// ```
  Future<void> verifyNetwork() async {
    final genesis = await get('/blocks/0');
    final id = genesis is Map<String, dynamic> ? genesis['id'] : null;
    if (id is! String) {
      throw const VeChainThorException(
        'Invalid response: the genesis block has no "id".',
        type: VeChainThorErrorType.invalidResponse,
      );
    }
    if (id.toLowerCase() != network.genesisId) {
      throw VeChainThorException(
        'Wrong network: the node at ${network.nodeUrl} has genesis ID '
        '$id, but ${network.name} expects ${network.genesisId}.',
        type: VeChainThorErrorType.wrongNetwork,
      );
    }
  }

  // ---- Lifecycle ----

  /// Closes the HTTP client if this client created it.
  ///
  /// An `http.Client` passed to the constructor is left open, because
  /// the app that created it may still use it. Requests after [close]
  /// fail with [VeChainThorErrorType.network].
  void close() {
    if (_ownsHttpClient) _httpClient.close();
  }

  @override
  String toString() => 'VeChainThorClient(network: ${network.name}, '
      'nodeUrl: ${network.nodeUrl}, timeout: ${timeout.inMilliseconds} ms)';

  // ---- Private helpers ----

  Future<Object?> _send(
    String method,
    String path, {
    Map<String, String>? query,
    Object? body,
    bool hasBody = false,
  }) async {
    final uri = _resolve(path, query);

    // The abort trigger lets clients that support it close the
    // connection when the timeout fires.
    final abort = Completer<void>();
    final request =
        http.AbortableRequest(method, uri, abortTrigger: abort.future)
          ..headers['accept'] = 'application/json';
    if (hasBody) {
      request
        ..headers['content-type'] = 'application/json'
        ..body = jsonEncode(body);
    }

    // ---- Exchange ----
    final http.Response response;
    try {
      response = await _exchange(request).timeout(timeout);
    } on TimeoutException {
      abort.complete();
      throw VeChainThorException(
        'Timeout: the node did not answer within '
        '${timeout.inMilliseconds} ms ($method $path).',
        type: VeChainThorErrorType.timeout,
      );
    } on http.ClientException catch (e) {
      throw VeChainThorException(
        'Network error: could not reach the node ($method $path): '
        '${e.message}',
        type: VeChainThorErrorType.network,
      );
    }

    // ---- HTTP errors ----
    final status = response.statusCode;
    if (status < 200 || status >= 300) {
      throw VeChainThorException(
        'Node error: HTTP $status ($method $path)${_errorText(response)}',
        type: VeChainThorErrorType.http,
        statusCode: status,
      );
    }

    // ---- JSON ----
    try {
      return jsonDecode(response.body);
    } on FormatException {
      throw VeChainThorException(
        'Invalid response: the node did not answer with valid JSON '
        '($method $path).',
        type: VeChainThorErrorType.invalidResponse,
        statusCode: status,
      );
    }
  }

  /// Sends [request] and reads the whole response body.
  Future<http.Response> _exchange(http.BaseRequest request) async =>
      await http.Response.fromStream(await _httpClient.send(request));

  /// Builds the full URL for [path] and [query] on the node URL.
  Uri _resolve(String path, Map<String, String>? query) {
    if (!path.startsWith('/')) {
      throw ArgumentError.value(path, 'path', 'must start with "/"');
    }
    final uri = Uri.parse('${network.nodeUrl}$path');
    return query == null || query.isEmpty
        ? uri
        : uri.replace(queryParameters: query);
  }

  /// The node's error text, shortened, or an empty string. HTML pages
  /// (from proxies or gateways) are left out, as the official SDK does.
  static String _errorText(http.Response response) {
    final text = response.body.trim();
    if (text.isEmpty || text.toLowerCase().contains('<html')) return '';
    final short = text.length > _maxErrorTextLength
        ? '${text.substring(0, _maxErrorTextLength)}...'
        : text;
    return ': $short';
  }
}
