import 'dart:math';

enum MazeStyle { hedge, sundae, circular }

enum MazeMove {
  up(-1, 0),
  right(0, 1),
  down(1, 0),
  left(0, -1);

  const MazeMove(this.row, this.column);
  final int row, column;
  MazeMove get opposite => values[(index + 2) % 4];
}

class MazeLevel {
  static const count = 100;
  static const _layoutsByDifficulty = [
    3, 11, 9, 12, 14, 15, 20, 29, 16, 17,
    56, 1, 30, 26, 2, 7, 35, 8, 27, 6,
    24, 13, 4, 53, 21, 66, 10, 5, 68, 90,
    69, 18, 54, 58, 44, 31, 28, 59, 93, 36,
    72, 23, 42, 50, 25, 45, 65, 32, 63, 22,
    19, 39, 41, 91, 33, 48, 49, 47, 57, 77,
    85, 34, 67, 70, 40, 52, 43, 60, 89, 37,
    73, 38, 78, 75, 55, 71, 64, 84, 74, 51,
    97, 46, 62, 98, 83, 86, 76, 100, 95, 88,
    96, 61, 99, 92, 81, 82, 94, 87, 80, 79,
  ];
  int get _layout => _layoutsByDifficulty[number - 1];
  MazeLevel(this.number) {
    RangeError.checkValueInInterval(number, 1, count);
    final random = Random(8911 * _layout);
    final stack = [start];
    passages[start] = 0;
    while (stack.isNotEmpty) {
      final cell = stack.last;
      final choices = [
        for (final move in MazeMove.values)
          if (neighbor(cell, move) case final target?
              when !passages.containsKey(target))
            move,
      ];
      if (choices.isEmpty) {
        stack.removeLast();
        continue;
      }
      final move = choices[random.nextInt(choices.length)];
      final target = neighbor(cell, move)!;
      passages[cell] = passages[cell]! | (1 << move.index);
      passages[target] = 1 << move.opposite.index;
      stack.add(target);
    }
  }

  final int number;
  final passages = <int, int>{};
  MazeStyle get style => MazeStyle.values[(_layout - 1) % 3];
  int get tier => (_layout - 1) ~/ 15;
  int get rows => style == MazeStyle.circular ? 3 + tier : 6 + tier;
  int get columns => style == MazeStyle.circular ? 10 + 2 * tier : 7 + 2 * tier;
  int get start =>
      style == MazeStyle.hedge ? 0 : (rows - 1) * columns + columns ~/ 2;
  int get goal => style == MazeStyle.hedge
      ? rows * columns - 1
      : style == MazeStyle.sundae
      ? columns - 1
      : 0;

  int? neighbor(int cell, MazeMove move) {
    final row = cell ~/ columns + move.row;
    var column = cell % columns + move.column;
    if (style == MazeStyle.circular) column %= columns;
    if (row < 0 || row >= rows || column < 0 || column >= columns) return null;
    final inset = style == MazeStyle.sundae
        ? row * (columns ~/ 4) ~/ (rows - 1)
        : 0;
    if (column < inset || column >= columns - inset) return null;
    return row * columns + column;
  }

  int? step(int cell, MazeMove move) =>
      ((passages[cell] ?? 0) & (1 << move.index)) == 0
      ? null
      : neighbor(cell, move);
}
