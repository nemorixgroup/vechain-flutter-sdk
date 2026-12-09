/// The kind of failure behind a [VeChainThorException].
///
/// Apps can `switch` on it to react differently, for example to show
/// "no connection" for [network] and "the node rejected the request"
/// for [http].
enum VeChainThorErrorType {
  /// The node could not be reached: no connection, DNS failure, refused
  /// connection, or a closed client.
  network,

  /// The node did not answer within the client timeout.
  timeout,

  /// The node answered with an HTTP error status (4xx or 5xx). The
  /// node's own error text is included in the message.
  http,

  /// The node answered with a body that is not valid JSON, or not the
  /// shape the SDK expected.
  invalidResponse,

  /// The node belongs to a different network than the one the client
  /// was configured for (its genesis block ID does not match).
  wrongNetwork,
}

/// Exception thrown when a request to a VeChainThor node fails.
///
/// Why this exists: network code fails for reasons an app must tell
/// apart: no connection, a slow node, a request the node rejected, a
/// response that cannot be read, or a node on the wrong network. A
/// single exception with a [type] lets the app handle each case with a
/// `switch`, without parsing messages.
///
/// The node returns its errors as plain text with an HTTP status (for
/// example `400` for invalid input or `503` with `request timed out`);
/// that text is part of [message], and the status is in [statusCode].
///
/// Example:
/// ```dart
/// try {
///   await client.verifyNetwork();
/// } on VeChainThorException catch (e) {
///   switch (e.type) {
///     case VeChainThorErrorType.network:
///     case VeChainThorErrorType.timeout:
///       print('Check your connection and try again.');
///     case VeChainThorErrorType.wrongNetwork:
///       print('This node is on another network.');
///     case VeChainThorErrorType.http:
///     case VeChainThorErrorType.invalidResponse:
///       print('Node error: ${e.message}');
///   }
/// }
/// ```
class VeChainThorException implements Exception {
  /// Creates a new [VeChainThorException] with the given [message] and
  /// [type], and the HTTP [statusCode] if the node answered.
  const VeChainThorException(
    this.message, {
    required this.type,
    this.statusCode,
  });

  /// A human-readable description of what went wrong.
  final String message;

  /// The kind of failure.
  final VeChainThorErrorType type;

  /// The HTTP status code of the node's answer, or null if the node did
  /// not answer (network errors and timeouts).
  final int? statusCode;

  @override
  String toString() => 'VeChainThorException: $message';
}
