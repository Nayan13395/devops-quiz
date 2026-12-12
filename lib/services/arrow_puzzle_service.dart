import 'dart:math';

import 'account_preferences.dart';
import 'entitlement_service.dart';

import 'game_rewards.dart';
import 'point_service.dart';

typedef ArrowCell = (int row, int col);

/// A bent arrow on the dot grid. [cells] run from the tail to the head, and
/// the head points away from the body along the last segment.
class ArrowStick {
  const ArrowStick({required this.id, required this.cells});

  final int id;
  final List<ArrowCell> cells;

  ArrowCell get head => cells.last;

  ArrowCell get direction {
    final before = cells[cells.length - 2];
    return (head.$1 - before.$1, head.$2 - before.$2);
  }
}

class ArrowPuzzleLevel {
  const ArrowPuzzleLevel({
    required this.level,
    required this.rows,
    required this.cols,
    required this.sticks,
  });

  final int level;
  final int rows;
  final int cols;
  final List<ArrowStick> sticks;
}

class ArrowPuzzleService {
  ArrowPuzzleService._();

  static const int levelCount = 500;
  static const int hintsPerLevel = 5;
  static const int rewardPerLevel = GameRewards.levelCompletion;
  static const String _completedKey = 'arrow_puzzle_completed_levels_v1';
  static const String _selectedKey = 'arrow_puzzle_selected_level_v1';

  static const shapeNames = [
    'square',
    'heart',
    'circle',
    'diamond',
    'triangle',
    'plus',
    'octagon',
    'hourglass',
    'ring',
  ];

  static int livesFor(int level) => 3 + min(2, level ~/ 40);

  static int colsFor(int level) {
    if (level >= 201) {
      // Keep later boards compact enough for comfortable mobile play.
      return min(30, 26 + (level - 201) ~/ 50);
    }
    if (level > 100) return 16 + (level - 101) ~/ 20;
    if (level <= 4) return 6 + level;
    return 10 + min(5, (level - 5) ~/ 16);
  }

  static int rowsFor(int level) => (colsFor(level) * 1.35).round();

  static int maxLengthFor(int level) {
    if (level >= 201) return min(24, 18 + (level - 201) ~/ 50);
    return level > 100 ? 13 + (level - 101) ~/ 20 : min(12, 6 + level ~/ 12);
  }

  /// The outline the arrows are packed into. The first levels are plain
  /// squares to teach the rules, then the outlines cycle through the shapes.
  static String shapeFor(int level) =>
      shapeNames[level <= 4 ? 0 : (level - 5) % shapeNames.length];

  static bool _inShape(String shape, int row, int col, int rows, int cols) {
    final x = (2 * col + 1) / cols - 1;
    final y = (2 * row + 1) / rows - 1;
    switch (shape) {
      case 'heart':
        for (final centre in [-0.5, 0.5]) {
          final dy = y + 0.4;
          if ((x - centre) * (x - centre) + dy * dy <= 0.58 * 0.58) {
            return true;
          }
        }
        return y >= -0.4 && x.abs() <= 1.08 * (1 - y) / 1.4;
      case 'circle':
        return x * x + y * y <= 1;
      case 'diamond':
        return x.abs() + y.abs() <= 1.05;
      case 'triangle':
        return x.abs() <= (y + 1) / 2 + 0.08;
      case 'plus':
        return x.abs() <= 0.42 || y.abs() <= 0.42;
      case 'octagon':
        return x.abs() + y.abs() <= 1.45;
      case 'hourglass':
        return x.abs() <= y.abs() * 0.85 + 0.2;
      case 'ring':
        final radius = x * x + y * y;
        return radius <= 1 && radius >= 0.16;
      default:
        return true;
    }
  }

  /// Sticks are placed one at a time, and a placement is only kept if no two
  /// sticks end up waiting on each other, so every level is solvable.
  static ArrowPuzzleLevel generateLevel(int level) {
    final rng = Random(level * 7919 + 17);
    final rows = rowsFor(level);
    final cols = colsFor(level);
    final maxLength = maxLengthFor(level);
    final shape = shapeFor(level);
    final occupied = <ArrowCell>{};
    final sticks = <ArrowStick>[];
    const steps = [(-1, 0), (1, 0), (0, -1), (0, 1)];

    bool inside(ArrowCell cell) =>
        cell.$1 >= 0 && cell.$1 < rows && cell.$2 >= 0 && cell.$2 < cols;

    bool placeable(ArrowCell cell) =>
        inside(cell) &&
        !occupied.contains(cell) &&
        _inShape(shape, cell.$1, cell.$2, rows, cols);

    List<ArrowCell> walk(ArrowCell start, int length) {
      final cells = [start];
      final used = {start};
      ArrowCell? heading;
      while (cells.length < length) {
        final here = cells.last;
        final options = [
          for (final step in steps)
            if (placeable((here.$1 + step.$1, here.$2 + step.$2)) &&
                !used.contains((here.$1 + step.$1, here.$2 + step.$2)))
              step,
        ];
        if (options.isEmpty) break;
        final step =
            heading != null &&
                options.contains(heading) &&
                rng.nextDouble() < 0.55
            ? heading
            : options[rng.nextInt(options.length)];
        heading = step;
        final next = (here.$1 + step.$1, here.$2 + step.$2);
        cells.add(next);
        used.add(next);
      }
      return cells;
    }

    final occupant = <ArrowCell, int>{};
    final rayCover = <ArrowCell, List<int>>{};
    final blockers = <int, Set<int>>{};

    List<ArrowCell> rayOf(List<ArrowCell> cells) {
      final head = cells.last;
      final before = cells[cells.length - 2];
      final step = (head.$1 - before.$1, head.$2 - before.$2);
      final ray = <ArrowCell>[];
      var cell = (head.$1 + step.$1, head.$2 + step.$2);
      while (inside(cell)) {
        ray.add(cell);
        cell = (cell.$1 + step.$1, cell.$2 + step.$2);
      }
      return ray;
    }

    bool reaches(Iterable<int> from, Set<int> targets) {
      final visited = <int>{};
      final pending = [...from];
      while (pending.isNotEmpty) {
        final next = pending.removeLast();
        if (targets.contains(next)) return true;
        if (!visited.add(next)) continue;
        pending.addAll(blockers[next]!);
      }
      return false;
    }

    // A stick may go anywhere as long as the "must leave before" relation
    // between sticks stays free of cycles, which keeps the level solvable.
    bool tryPlace(List<ArrowCell> cells) {
      final ray = rayOf(cells);
      final own = cells.toSet();
      final mine = <int>{};
      for (final cell in ray) {
        if (own.contains(cell)) return false;
        final other = occupant[cell];
        if (other != null) mine.add(other);
      }
      final blocked = <int>{for (final cell in cells) ...?rayCover[cell]};
      if (reaches(mine, blocked)) return false;
      final id = sticks.length;
      sticks.add(ArrowStick(id: id, cells: cells));
      blockers[id] = mine;
      for (final other in blocked) {
        blockers[other]!.add(id);
      }
      for (final cell in cells) {
        occupant[cell] = id;
        occupied.add(cell);
      }
      for (final cell in ray) {
        rayCover.putIfAbsent(cell, () => []).add(id);
      }
      return true;
    }

    // Grows a stick from its tail into an empty neighbouring cell.
    bool tryExtend(int id, ArrowCell cell) {
      if (!placeable(cell)) return false;
      final blocked = <int>{...?rayCover[cell]};
      if (blocked.contains(id) || reaches(blockers[id]!, blocked)) {
        return false;
      }
      sticks[id] = ArrowStick(id: id, cells: [cell, ...sticks[id].cells]);
      for (final other in blocked) {
        blockers[other]!.add(id);
      }
      occupant[cell] = id;
      occupied.add(cell);
      return true;
    }

    final seeds = [
      for (var row = 0; row < rows; row++)
        for (var col = 0; col < cols; col++)
          if (_inShape(shape, row, col, rows, cols)) (row, col),
    ];

    // Cut the outline into long winding tracks that hug walls and each other
    // (always stepping toward the cell with the fewest free neighbours).
    final free = seeds.toSet();
    int freeNeighbours(ArrowCell cell, Set<ArrowCell> taken) => [
      for (final step in steps)
        if (free.contains((cell.$1 + step.$1, cell.$2 + step.$2)) &&
            !taken.contains((cell.$1 + step.$1, cell.$2 + step.$2)))
          1,
    ].length;
    final tracks = <List<ArrowCell>>[];
    while (free.isNotEmpty) {
      final candidates = free.toList()..shuffle(rng);
      candidates.sort(
        (a, b) => freeNeighbours(a, {}).compareTo(freeNeighbours(b, {})),
      );
      final track = [candidates.first];
      final taken = {candidates.first};
      final target =
          maxLength ~/ 2 + 1 + rng.nextInt(maxLength - maxLength ~/ 2);
      while (track.length < target) {
        final here = track.last;
        final options = [
          for (final step in steps)
            if (free.contains((here.$1 + step.$1, here.$2 + step.$2)) &&
                !taken.contains((here.$1 + step.$1, here.$2 + step.$2)))
              (here.$1 + step.$1, here.$2 + step.$2),
        ]..shuffle(rng);
        if (options.isEmpty) break;
        if (rng.nextDouble() > 0.2) {
          options.sort(
            (a, b) =>
                freeNeighbours(a, taken).compareTo(freeNeighbours(b, taken)),
          );
        }
        track.add(options.first);
        taken.add(options.first);
      }
      free.removeAll(track);
      if (track.length >= 2) tracks.add(track);
    }
    tracks.shuffle(rng);
    while (tracks.isNotEmpty) {
      final track = tracks.removeLast();
      if (tryPlace(track) || tryPlace(track.reversed.toList())) continue;
      if (track.length >= 4) {
        final cut = 2 + rng.nextInt(track.length - 3);
        tracks
          ..add(track.sublist(0, cut))
          ..add(track.sublist(cut));
      }
    }
    for (var pass = 0; pass < 8; pass++) {
      seeds.shuffle(rng);
      final longest = pass < 3 ? maxLength : min(maxLength, 5);
      for (final seed in seeds) {
        if (occupied.contains(seed)) continue;
        for (var attempt = 0; attempt < 12; attempt++) {
          final cells = walk(seed, 2 + rng.nextInt(longest - 1));
          if (cells.length < 2) continue;
          if (tryPlace(cells) || tryPlace(cells.reversed.toList())) break;
        }
      }
    }
    for (var round = 0; round < 4; round++) {
      var grew = false;
      final order = [for (var id = 0; id < sticks.length; id++) id]
        ..shuffle(rng);
      for (final id in order) {
        while (sticks[id].cells.length < maxLength * 2) {
          final tail = sticks[id].cells.first;
          final options = [
            for (final step in steps) (tail.$1 + step.$1, tail.$2 + step.$2),
          ]..shuffle(rng);
          if (!options.any((cell) => tryExtend(id, cell))) break;
          grew = true;
        }
      }
      if (!grew) break;
    }
    return ArrowPuzzleLevel(
      level: level,
      rows: rows,
      cols: cols,
      sticks: sticks,
    );
  }

  /// Whether another remaining stick (or the stick itself) sits on the line
  /// the head would travel along to leave the board.
  static bool isBlocked(
    ArrowPuzzleLevel level,
    Set<int> removed,
    ArrowStick stick,
  ) {
    final taken = <ArrowCell>{
      for (final other in level.sticks)
        if (!removed.contains(other.id)) ...other.cells,
    };
    final step = stick.direction;
    var cell = (stick.head.$1 + step.$1, stick.head.$2 + step.$2);
    while (cell.$1 >= 0 &&
        cell.$1 < level.rows &&
        cell.$2 >= 0 &&
        cell.$2 < level.cols) {
      if (taken.contains(cell)) return true;
      cell = (cell.$1 + step.$1, cell.$2 + step.$2);
    }
    return false;
  }

  /// Cells between the head and the board edge, nearest first.
  static int exitDistance(ArrowPuzzleLevel level, ArrowStick stick) {
    final step = stick.direction;
    var cell = (stick.head.$1 + step.$1, stick.head.$2 + step.$2);
    var distance = 0;
    while (cell.$1 >= 0 &&
        cell.$1 < level.rows &&
        cell.$2 >= 0 &&
        cell.$2 < level.cols) {
      distance++;
      cell = (cell.$1 + step.$1, cell.$2 + step.$2);
    }
    return distance;
  }

  static ArrowStick? freeStick(
    ArrowPuzzleLevel level,
    Set<int> removed, {
    Set<int> alreadyHinted = const {},
  }) {
    for (final stick in level.sticks.reversed) {
      if (!removed.contains(stick.id) &&
          !alreadyHinted.contains(stick.id) &&
          !isBlocked(level, removed, stick)) {
        return stick;
      }
    }
    return null;
  }

  static bool isSolvable(ArrowPuzzleLevel level) {
    final removed = <int>{};
    while (removed.length < level.sticks.length) {
      final next = freeStick(level, removed);
      if (next == null) return false;
      removed.add(next.id);
    }
    return true;
  }

  static Future<Set<int>> loadCompletedLevels() async {
    final prefs = await AccountPreferences.getInstance();
    final completed = <int>{};
    for (final value in prefs.getStringList(_completedKey) ?? const []) {
      final level = int.tryParse(value);
      if (level != null && level >= 1 && level <= levelCount) {
        completed.add(level);
      }
    }
    return completed;
  }

  static Future<Map<int, Set<int>>> loadHints() async {
    final prefs = await AccountPreferences.getInstance();
    return {
      for (var level = 1; level <= levelCount; level++)
        if (prefs.getStringList('arrow_puzzle_hints_v1_$level')
            case final values?)
          level: values
              .map(int.tryParse)
              .whereType<int>()
              .take(hintsPerLevel)
              .toSet(),
    };
  }

  static Future<void> saveHints(int level, Set<int> hints) async {
    final prefs = await AccountPreferences.getInstance();
    await prefs.setStringList(
      'arrow_puzzle_hints_v1_$level',
      hints.map((id) => id.toString()).toList(),
    );
  }

  static Future<int> loadSelectedLevel() async {
    final prefs = await AccountPreferences.getInstance();
    return (prefs.getInt(_selectedKey) ?? 1).clamp(1, levelCount);
  }

  static Future<void> saveSelectedLevel(int level) async {
    if (level < 1 || level > levelCount) return;
    final prefs = await AccountPreferences.getInstance();
    await prefs.setInt(_selectedKey, level);
  }

  static bool isUnlocked(int level, Set<int> completed) =>
      EntitlementService.gameLevelUnlocked('arrow_puzzle', level) ||
      level == 1 ||
      completed.contains(level - 1);

  /// Records a finished level and awards points the first time only.
  static Future<bool> completeLevel(int level) async {
    final completed = await loadCompletedLevels();
    if (level < 1 ||
        level > levelCount ||
        !isUnlocked(level, completed) ||
        !completed.add(level)) {
      return false;
    }
    final prefs = await AccountPreferences.getInstance();
    await prefs.setStringList(
      _completedKey,
      (completed.toList()..sort()).map((v) => v.toString()).toList(),
    );
    await PointService.addPoints(rewardPerLevel, source: PointSource.game);
    return true;
  }
}
