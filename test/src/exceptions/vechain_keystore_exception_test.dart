import 'package:flutter_test/flutter_test.dart';
import 'package:vechain_flutter_sdk/vechain_flutter_sdk.dart';

void main() {
  group('VeChainKeystoreException', () {
    test('exposes its message', () {
      const exception = VeChainKeystoreException('bad keystore');

      expect(exception.message, 'bad keystore');
    });

    test('toString includes the type name and message', () {
      const exception = VeChainKeystoreException('bad keystore');

      expect(exception.toString(), 'VeChainKeystoreException: bad keystore');
    });

    test('is an Exception', () {
      const exception = VeChainKeystoreException('bad keystore');

      expect(exception, isA<Exception>());
    });
  });
}
