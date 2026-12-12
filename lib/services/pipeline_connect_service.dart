import 'dart:collection';
import 'dart:math';

import 'account_preferences.dart';
import 'entitlement_service.dart';

import 'game_rewards.dart';
import 'point_service.dart';

enum PipeShape { empty, blocked, straight, corner, tee, cross, end }

class PipeCell {
  const PipeCell({
    required this.row,
    required this.col,
    required this.shape,
    required this.solutionRotation,
    required this.rotation,
    this.isStart = false,
    this.isEnd = false,
    this.isSolutionPath = false,
    this.locked = false,
  });

  final int row;
  final int col;
  final PipeShape shape;
  final int solutionRotation;
  final int rotation;
  final bool isStart;
  final bool isEnd;
  final bool isSolutionPath;
  final bool locked;

  bool get isInteractive =>
      shape != PipeShape.empty && shape != PipeShape.blocked && !locked;

  PipeCell copyWith({int? rotation, bool? locked}) => PipeCell(
    row: row,
    col: col,
    shape: shape,
    solutionRotation: solutionRotation,
    rotation: rotation ?? this.rotation,
    isStart: isStart,
    isEnd: isEnd,
    isSolutionPath: isSolutionPath,
    locked: locked ?? this.locked,
  );
}

class PipelineLevel {
  const PipelineLevel({
    required this.level,
    required this.gridSize,
    required this.cells,
  });

  final int level;
  final int gridSize;
  final List<PipeCell> cells;

  PipeCell cellAt(int row, int col) => cells[row * gridSize + col];
}

class PipelineConnectService {
  PipelineConnectService._();

  static const int levelCount = 100;
  static const int rewardPerLevel = GameRewards.levelCompletion;
  static const String _completedKey = 'pipeline_completed_levels_v1';
  static const String _selectedKey = 'pipeline_selected_level_v1';

  // Bitmask directions: 0=North, 1=East, 2=South, 3=West.
  static const int _north = 1;
  static const int _east = 2;
  static const int _south = 4;
  static const int _west = 8;

  static const List<({int dr, int dc, int bit, int opp})> _dirs = [
    (dr: -1, dc: 0, bit: _north, opp: _south),
    (dr: 0, dc: 1, bit: _east, opp: _west),
    (dr: 1, dc: 0, bit: _south, opp: _north),
    (dr: 0, dc: -1, bit: _west, opp: _east),
  ];

  static int gridSizeFor(int level) {
    if (level < 1 || level > levelCount) {
      throw RangeError.range(level, 1, levelCount, 'level');
    }
    if (level <= 20) return 4;
    if (level <= 60) return 5;
    return 6;
  }

  static int baseMaskFor(PipeShape shape) => switch (shape) {
    PipeShape.empty || PipeShape.blocked => 0,
    PipeShape.straight => _north | _south,
    PipeShape.corner => _north | _east,
    PipeShape.tee => _north | _east | _south,
    PipeShape.cross => _north | _east | _south | _west,
    PipeShape.end => _east,
  };

  static int rotateMask(int mask, int rotation) {
    final steps = ((rotation % 4) + 4) % 4;
    var current = mask;
    for (var i = 0; i < steps; i++) {
      var next = 0;
      if ((current & _north) != 0) next |= _east;
      if ((current & _east) != 0) next |= _south;
      if ((current & _south) != 0) next |= _west;
      if ((current & _west) != 0) next |= _north;
      current = next;
    }
    return current;
  }

  static int openSides(PipeCell cell) =>
      rotateMask(baseMaskFor(cell.shape), cell.rotation);

  static ({PipeShape shape, int rotation}) _shapeFromMask(int mask) {
    for (final shape in [
      PipeShape.end,
      PipeShape.straight,
      PipeShape.corner,
      PipeShape.tee,
      PipeShape.cross,
    ]) {
      final base = baseMaskFor(shape);
      for (var r = 0; r < 4; r++) {
        if (rotateMask(base, r) == mask) {
          return (shape: shape, rotation: r);
        }
      }
    }
    return (shape: PipeShape.empty, rotation: 0);
  }

  static PipelineLevel generateLevel(int level) {
    final size = gridSizeFor(level);
    final rng = Random(0x5019E + level * 104729);
    final path = _buildPath(size, rng);

    final pathMasks = List<int>.filled(size * size, 0);
    final onPath = List<bool>.filled(size * size, false);
    for (var i = 0; i < path.length; i++) {
      final (r, c) = path[i];
      onPath[r * size + c] = true;
      if (i > 0) {
        final (pr, pc) = path[i - 1];
        pathMasks[r * size + c] |= _directionBit(r, c, pr, pc);
      }
      if (i + 1 < path.length) {
        final (nr, nc) = path[i + 1];
        pathMasks[r * size + c] |= _directionBit(r, c, nr, nc);
      }
    }

    final cells = <PipeCell>[];
    for (var r = 0; r < size; r++) {
      for (var c = 0; c < size; c++) {
        final idx = r * size + c;
        final isStart = r == 0 && c == 0;
        final isEnd = r == size - 1 && c == size - 1;
        if (onPath[idx]) {
          final solved = _shapeFromMask(pathMasks[idx]);
          // Rotate away from solution so the level starts unsolved (except cross).
          final offset = solved.shape == PipeShape.cross
              ? 0
              : 1 + rng.nextInt(3);
          cells.add(
            PipeCell(
              row: r,
              col: c,
              shape: solved.shape,
              solutionRotation: solved.rotation,
              rotation: (solved.rotation + offset) % 4,
              isStart: isStart,
              isEnd: isEnd,
              isSolutionPath: true,
            ),
          );
        } else {
          final roll = rng.nextDouble();
          if (level >= 10 && roll < 0.22) {
            cells.add(
              PipeCell(
                row: r,
                col: c,
                shape: PipeShape.blocked,
                solutionRotation: 0,
                rotation: 0,
                locked: true,
              ),
            );
          } else {
            const distractors = [
              PipeShape.straight,
              PipeShape.corner,
              PipeShape.tee,
            ];
            final shape = distractors[rng.nextInt(distractors.length)];
            final rot = rng.nextInt(4);
            cells.add(
              PipeCell(
                row: r,
                col: c,
                shape: shape,
                solutionRotation: rot,
                rotation: rot,
              ),
            );
          }
        }
      }
    }

    var built = PipelineLevel(level: level, gridSize: size, cells: cells);
    // Guarantee the generated board does not accidentally start solved.
    if (isSolved(built)) {
      final idx = built.cells.indexWhere(
        (c) => c.isSolutionPath && c.shape != PipeShape.cross,
      );
      if (idx != -1) {
        final updated = List<PipeCell>.from(built.cells);
        updated[idx] = updated[idx].copyWith(
          rotation: (updated[idx].rotation + 1) % 4,
        );
        built = PipelineLevel(level: level, gridSize: size, cells: updated);
      }
    }
    return built;
  }

  static List<(int, int)> _buildPath(int size, Random rng) {
    // Randomized DFS from (0,0) to (size-1, size-1) with preference for winding paths.
    for (var attempt = 0; attempt < 20; attempt++) {
      final visited = List<bool>.filled(size * size, false);
      final path = <(int, int)>[];
      if (_dfs(0, 0, size, visited, path, rng)) {
        if (path.length >= size * 2 - 1) return path;
      }
    }
    // Fallback Manhattan L-path.
    return [
      for (var c = 0; c < size; c++) (0, c),
      for (var r = 1; r < size; r++) (r, size - 1),
    ];
  }

  static bool _dfs(
    int r,
    int c,
    int size,
    List<bool> visited,
    List<(int, int)> path,
    Random rng,
  ) {
    visited[r * size + c] = true;
    path.add((r, c));
    if (r == size - 1 && c == size - 1) return true;

    final neighbors = <(int, int)>[];
    for (final d in _dirs) {
      final nr = r + d.dr;
      final nc = c + d.dc;
      if (nr >= 0 &&
          nr < size &&
          nc >= 0 &&
          nc < size &&
          !visited[nr * size + nc]) {
        neighbors.add((nr, nc));
      }
    }
    neighbors.shuffle(rng);
    for (final (nr, nc) in neighbors) {
      if (_dfs(nr, nc, size, visited, path, rng)) return true;
    }
    path.removeLast();
    return false;
  }

  static int _directionBit(int r, int c, int nr, int nc) {
    if (nr == r - 1) return _north;
    if (nc == c + 1) return _east;
    if (nr == r + 1) return _south;
    return _west;
  }

  static Set<int> connectedIndices(PipelineLevel level) {
    final size = level.gridSize;
    final visited = <int>{0};
    final queue = Queue<int>()..add(0);

    while (queue.isNotEmpty) {
      final idx = queue.removeFirst();
      final cell = level.cells[idx];
      final mask = openSides(cell);
      for (final d in _dirs) {
        if ((mask & d.bit) == 0) continue;
        final nr = cell.row + d.dr;
        final nc = cell.col + d.dc;
        if (nr < 0 || nr >= size || nc < 0 || nc >= size) continue;
        final nIdx = nr * size + nc;
        if (visited.contains(nIdx)) continue;
        final neighbor = level.cells[nIdx];
        if ((openSides(neighbor) & d.opp) != 0) {
          visited.add(nIdx);
          queue.add(nIdx);
        }
      }
    }
    return visited;
  }

  static bool isSolved(PipelineLevel level) =>
      connectedIndices(level).contains(level.gridSize * level.gridSize - 1);

  static PipelineLevel rotateCell(PipelineLevel level, int index) {
    final cell = level.cells[index];
    if (!cell.isInteractive) return level;
    final updated = List<PipeCell>.from(level.cells);
    updated[index] = cell.copyWith(rotation: (cell.rotation + 1) % 4);
    return PipelineLevel(
      level: level.level,
      gridSize: level.gridSize,
      cells: updated,
    );
  }

  static PipelineLevel? applyHint(PipelineLevel level) {
    final idx = level.cells.indexWhere(
      (c) =>
          c.isSolutionPath &&
          !c.locked &&
          c.rotation != c.solutionRotation &&
          c.shape != PipeShape.cross,
    );
    if (idx == -1) return null;
    final updated = List<PipeCell>.from(level.cells);
    updated[idx] = updated[idx].copyWith(
      rotation: updated[idx].solutionRotation,
      locked: true,
    );
    return PipelineLevel(
      level: level.level,
      gridSize: level.gridSize,
      cells: updated,
    );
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

  static Future<int> loadSelectedLevel() async {
    final prefs = await AccountPreferences.getInstance();
    final level = prefs.getInt(_selectedKey) ?? 1;
    return level.clamp(1, levelCount);
  }

  static Future<void> saveSelectedLevel(int level) async {
    if (level < 1 || level > levelCount) return;
    final prefs = await AccountPreferences.getInstance();
    await prefs.setInt(_selectedKey, level);
  }

  static bool isUnlocked(int level, Set<int> completed) =>
      EntitlementService.gameLevelUnlocked('pipeline', level) ||
      level == 1 ||
      completed.contains(level - 1);

  static Future<bool> completeLevel(PipelineLevel level) async {
    if (!isSolved(level)) return false;
    final prefs = await AccountPreferences.getInstance();
    final completed = <int>{
      for (final value in prefs.getStringList(_completedKey) ?? const [])
        if (int.tryParse(value) case final int parsed)
          if (parsed >= 1 && parsed <= levelCount) parsed,
    };
    if (!isUnlocked(level.level, completed) || !completed.add(level.level)) {
      return false;
    }
    await prefs.setStringList(
      _completedKey,
      (completed.toList()..sort()).map((v) => v.toString()).toList(),
    );
    await PointService.addPoints(rewardPerLevel, source: PointSource.game);
    return true;
  }
}
