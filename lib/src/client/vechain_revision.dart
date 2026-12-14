import 'package:meta/meta.dart';

/// A point in the chain that a query refers to: a named block (`best`,
/// `justified`, `finalized`, `next`), a block number or a block ID.
///
/// Why this exists: most read endpoints of a VeChainThor node accept a
/// `revision` query parameter, so the same balance, code or block can be
/// read as it is now or as it was in the past. A typed revision is
/// validated once, when it is created, instead of failing later as an
/// HTTP 400 from the node.
///
/// The named revisions:
///
/// - [best]: the latest block known to the node (the default when no
///   revision is given).
/// - [justified]: the latest justified block (finality checkpoint).
/// - [finalized]: the latest finalized block, which cannot be reverted.
/// - [next]: the block after `best`, accepted only by the endpoints that
///   simulate execution (`POST /accounts/*`), not by account reads.
///
/// Validation follows the node: a block number must be between 0 and
/// `2^32 - 1`, and a block ID must be `0x` followed by 64 hexadecimal
/// characters (32 bytes).
///
/// Example:
/// ```dart
/// const now = VeChainRevision.best;
/// final past = VeChainRevision.number(1000000);
/// print(past.value); // 1000000, as sent in the query string
/// ```
///
/// See:
/// - https://github.com/vechain/thor/blob/master/api/restutil/revisions.go
/// - https://github.com/vechain/vechain-sdk-js/blob/main/packages/core/src/vcdm/Revision.ts
@immutable
class VeChainRevision {
  const VeChainRevision._(this.value);

  /// The block with the given [number].
  ///
  /// Throws an [ArgumentError] if [number] is outside `[0, 2^32 - 1]`,
  /// the range the node accepts.
  ///
  /// Example:
  /// ```dart
  /// final genesis = VeChainRevision.number(0);
  /// ```
  factory VeChainRevision.number(int number) {
    if (number < 0 || number > maxBlockNumber) {
      throw ArgumentError.value(
        number,
        'number',
        'must be between 0 and $maxBlockNumber',
      );
    }
    return VeChainRevision._('$number');
  }

  /// The block with the given [id]: `0x` followed by 64 hexadecimal
  /// characters, in any letter case. It is stored in lowercase.
  ///
  /// Throws an [ArgumentError] if [id] does not have that format.
  ///
  /// Example:
  /// ```dart
  /// final block = VeChainRevision.id(
  ///   '0x000000000b2bce3c70bc649a02749e8687721b09ed2e15997f466536b20bb127',
  /// );
  /// ```
  factory VeChainRevision.id(String id) {
    final normalized = id.trim().toLowerCase();
    if (!_idPattern.hasMatch(normalized)) {
      throw ArgumentError.value(
        id,
        'id',
        'must be 0x followed by 64 hexadecimal characters (32 bytes)',
      );
    }
    return VeChainRevision._(normalized);
  }

  // ---- Named revisions ----

  /// The latest block known to the node.
  static const VeChainRevision best = VeChainRevision._('best');

  /// The latest justified block.
  static const VeChainRevision justified = VeChainRevision._('justified');

  /// The latest finalized block, which cannot be reverted.
  static const VeChainRevision finalized = VeChainRevision._('finalized');

  /// The block after [best]; only for simulation (`POST /accounts/*`).
  static const VeChainRevision next = VeChainRevision._('next');

  // ---- Constants ----

  /// The highest block number the node accepts (`2^32 - 1`).
  static const int maxBlockNumber = 0xFFFFFFFF;

  /// `0x` followed by exactly 64 lowercase hexadecimal characters.
  static final RegExp _idPattern = RegExp(r'^0x[0-9a-f]{64}$');

  // ---- Fields ----

  /// The revision as sent in the `revision` query parameter: `best`,
  /// `justified`, `finalized`, `next`, a decimal block number or a
  /// lowercase block ID.
  final String value;

  /// Whether this is [next], which only simulation endpoints accept.
  bool get isNext => value == next.value;

  // ---- Equality ----

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is VeChainRevision && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'VeChainRevision($value)';
}
