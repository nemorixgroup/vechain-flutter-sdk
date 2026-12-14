import 'package:flutter_test/flutter_test.dart';
import 'package:vechain_flutter_sdk/vechain_flutter_sdk.dart';

const _testnetGenesisId =
    '0x000000000b2bce3c70bc649a02749e8687721b09ed2e15997f466536b20bb127';

void main() {
  group('VeChainRevision named revisions', () {
    test('have the values the node expects', () {
      expect(VeChainRevision.best.value, 'best');
      expect(VeChainRevision.justified.value, 'justified');
      expect(VeChainRevision.finalized.value, 'finalized');
      expect(VeChainRevision.next.value, 'next');
    });

    test('only next is next', () {
      expect(VeChainRevision.next.isNext, isTrue);
      expect(VeChainRevision.best.isNext, isFalse);
      expect(VeChainRevision.number(1).isNext, isFalse);
    });
  });

  group('VeChainRevision.number', () {
    test('accepts 0 and 2^32 - 1, the range the node accepts', () {
      expect(VeChainRevision.number(0).value, '0');
      expect(VeChainRevision.number(4294967295).value, '4294967295');
      expect(VeChainRevision.maxBlockNumber, 4294967295);
    });

    test('rejects a negative number', () {
      expect(() => VeChainRevision.number(-1), throwsArgumentError);
    });

    test('rejects a number above 2^32 - 1', () {
      expect(() => VeChainRevision.number(4294967296), throwsArgumentError);
    });
  });

  group('VeChainRevision.id', () {
    test('stores a block ID in lowercase, without surrounding spaces', () {
      final revision =
          VeChainRevision.id(' ${_testnetGenesisId.toUpperCase()} ');

      expect(revision.value, _testnetGenesisId);
    });

    test('rejects an ID without 0x, of the wrong length or not hex', () {
      expect(
        () => VeChainRevision.id(_testnetGenesisId.substring(2)),
        throwsArgumentError,
      );
      expect(() => VeChainRevision.id('0x1234'), throwsArgumentError);
      expect(() => VeChainRevision.id('0x${'z' * 64}'), throwsArgumentError);
    });
  });

  group('VeChainRevision equality', () {
    test('is equal by value', () {
      expect(VeChainRevision.number(5), VeChainRevision.number(5));
      expect(
        VeChainRevision.number(5).hashCode,
        VeChainRevision.number(5).hashCode,
      );
      expect(
        VeChainRevision.id(_testnetGenesisId.toUpperCase()),
        VeChainRevision.id(_testnetGenesisId),
      );
    });

    test('a named revision differs from a number', () {
      expect(VeChainRevision.best, isNot(VeChainRevision.number(0)));
    });

    test('toString shows the value', () {
      expect(
        VeChainRevision.finalized.toString(),
        'VeChainRevision(finalized)',
      );
      expect(VeChainRevision.number(42).toString(), 'VeChainRevision(42)');
    });
  });
}
