import 'package:flutter_test/flutter_test.dart';
import 'package:vechain_flutter_sdk/vechain_flutter_sdk.dart';

void main() {
  group('VeChainThorException', () {
    test('exposes its message, type and status code', () {
      const exception = VeChainThorException(
        'bad request',
        type: VeChainThorErrorType.http,
        statusCode: 400,
      );

      expect(exception.message, 'bad request');
      expect(exception.type, VeChainThorErrorType.http);
      expect(exception.statusCode, 400);
    });

    test('has no status code when the node did not answer', () {
      const exception = VeChainThorException(
        'no connection',
        type: VeChainThorErrorType.network,
      );

      expect(exception.statusCode, isNull);
    });

    test('toString includes the type name and message', () {
      const exception = VeChainThorException(
        'bad request',
        type: VeChainThorErrorType.http,
      );

      expect(exception.toString(), 'VeChainThorException: bad request');
    });

    test('is an Exception', () {
      const exception = VeChainThorException(
        'bad request',
        type: VeChainThorErrorType.http,
      );

      expect(exception, isA<Exception>());
    });
  });
}
