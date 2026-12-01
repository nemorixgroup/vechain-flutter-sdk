/// Exception thrown when a keystore cannot be created, parsed or
/// decrypted: a malformed or unsupported keystore, unsafe KDF
/// parameters, a non-ASCII password, or a wrong password.
///
/// Why this exists: a keystore guards a private key with a password. A
/// malformed file, a wrong password or a keystore that decrypts to a
/// different account must stop the operation with a clear message,
/// never return a key the user did not expect.
///
/// Messages never include the password, the derived key or the private
/// key.
///
/// Example:
/// ```dart
/// try {
///   await keystore.decrypt('wrong password');
/// } on VeChainKeystoreException catch (e) {
///   print(e.message); // Decryption failed: wrong password ...
/// }
/// ```
class VeChainKeystoreException implements Exception {
  /// Creates a new [VeChainKeystoreException] with the given [message].
  const VeChainKeystoreException(this.message);

  /// A human-readable description of what went wrong.
  final String message;

  @override
  String toString() => 'VeChainKeystoreException: $message';
}
