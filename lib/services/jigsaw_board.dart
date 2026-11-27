import 'dart:ui';

/// Pure state of a free-form jigsaw: which pieces are joined into groups and
/// where each group lies. Lengths are in units of the finished picture's
/// width, so the model does not depend on screen size.
///
/// A piece is solved relative to its neighbours when their groups share the
/// same offset; dropping a group close to a matching neighbour joins them.
class JigsawBoardModel {
  JigsawBoardModel({
    required this.cols,
    required this.rows,
    required this.aspect,
  }) : cellWidth = 1 / cols,
       cellHeight = 1 / aspect / rows,
       _groupOf = List.generate(cols * rows, (index) => index),
       _offsets = {
         for (var index = 0; index < cols * rows; index++) index: Offset.zero,
       },
       _members = {
         for (var index = 0; index < cols * rows; index++) index: {index},
       };

  final int cols;
  final int rows;

  /// Picture width divided by height.
  final double aspect;
  final double cellWidth;
  final double cellHeight;

  final List<int> _groupOf;
  final Map<int, Offset> _offsets;
  final Map<int, Set<int>> _members;

  int get pieceCount => cols * rows;

  Iterable<int> get groupIds => _members.keys;

  bool get isSolved => _members.length == 1;

  int groupOf(int piece) => _groupOf[piece];

  Set<int> membersOf(int group) => _members[group]!;

  Offset offsetOf(int group) => _offsets[group]!;

  /// Top-left corner of the piece's cell where the picture is solved.
  Offset solvedCell(int piece) =>
      Offset((piece % cols) * cellWidth, (piece ~/ cols) * cellHeight);

  /// Top-left corner of the piece's cell where it currently lies.
  Offset cellPosition(int piece) =>
      solvedCell(piece) + _offsets[_groupOf[piece]]!;

  Rect groupRect(int group) {
    Rect? bounds;
    for (final piece in _members[group]!) {
      final cell = cellPosition(piece) & Size(cellWidth, cellHeight);
      bounds = bounds == null ? cell : bounds.expandToInclude(cell);
    }
    return bounds!;
  }

  /// Moves [piece]'s whole group so the piece's cell starts at [position].
  void placePiece(int piece, Offset position) {
    _offsets[_groupOf[piece]] = position - solvedCell(piece);
  }

  void moveGroup(int group, Offset delta) {
    _offsets[group] = _offsets[group]! + delta;
  }

  void setGroupOffset(int group, Offset offset) {
    _offsets[group] = offset;
  }

  Iterable<int> _neighbours(int piece) sync* {
    final row = piece ~/ cols;
    final column = piece % cols;
    if (row > 0) yield piece - cols;
    if (row < rows - 1) yield piece + cols;
    if (column > 0) yield piece - 1;
    if (column < cols - 1) yield piece + 1;
  }

  /// Joins [group] to every neighbouring group it was dropped within
  /// [tolerance] of, snapping it onto them. Returns the surviving group id
  /// and whether anything joined.
  ({int group, bool joined}) drop(int group, {required double tolerance}) {
    var joined = false;
    var current = group;
    var searching = true;
    while (searching) {
      searching = false;
      for (final piece in _members[current]!.toList()) {
        for (final neighbour in _neighbours(piece)) {
          final other = _groupOf[neighbour];
          if (other == current) continue;
          if ((_offsets[current]! - _offsets[other]!).distance > tolerance) {
            continue;
          }
          _members[other]!.addAll(_members[current]!);
          for (final member in _members[current]!) {
            _groupOf[member] = other;
          }
          _members.remove(current);
          _offsets.remove(current);
          current = other;
          joined = true;
          searching = true;
          break;
        }
        if (searching) break;
      }
    }
    return (group: current, joined: joined);
  }
}
