import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import 'point_service.dart';

enum Cloud2048Direction { up, down, left, right }

class Cloud2048MoveResult {
  const Cloud2048MoveResult({
    required this.grid,
    required this.gainedScore,
    required this.moved,
    required this.mergedValues,
  });

  final List<int> grid;
  final int gainedScore;
  final bool moved;
  final List<int> mergedValues;
}

class Cloud2048Service {
  Cloud2048Service._();

  static const int gridSize = 4;
  static const String _bestScoreKey = 'cloud_2048_best_score_v1';
  static const String _milestonesKey = 'cloud_2048_awarded_milestones_v1';

  static const Map<int, int> milestoneRewards = {
    256: 25,
    512: 50,
    1024: 100,
    2048: 200,
  };

  static String tierLabel(int value) => switch (value) {
    2 => 'Container',
    4 => 'Pod',
    8 => 'Replica',
    16 => 'Service',
    32 => 'Ingress',
    64 => 'Node',
    128 => 'Cluster',
    256 => 'Region',
    512 => 'Mesh',
    1024 => 'Platform',
    2048 => 'Multi-Cloud',
    _ => 'Cloud ×${value ~/ 2048}',
  };

  static List<int> newGame({Random? random}) {
    final rng = random ?? Random();
    var grid = List<int>.filled(gridSize * gridSize, 0);
    grid = spawnTile(grid, random: rng);
    grid = spawnTile(grid, random: rng);
    return grid;
  }

  static List<int> spawnTile(List<int> grid, {Random? random}) {
    final rng = random ?? Random();
    final empty = <int>[
      for (var i = 0; i < grid.length; i++)
        if (grid[i] == 0) i,
    ];
    if (empty.isEmpty) return List<int>.from(grid);
    final next = List<int>.from(grid);
    final spot = empty[rng.nextInt(empty.length)];
    next[spot] = rng.nextInt(10) == 0 ? 4 : 2;
    return next;
  }

  static Cloud2048MoveResult move(
    List<int> grid,
    Cloud2048Direction direction, {
    Random? random,
  }) {
    final next = List<int>.from(grid);
    var totalGain = 0;
    var anyMoved = false;
    final mergedValues = <int>[];

    for (var lineIndex = 0; lineIndex < gridSize; lineIndex++) {
      final indices = _lineIndices(lineIndex, direction);
      final values = [for (final i in indices) next[i]];
      final collapsed = _collapseLine(values);
      if (!_listEquals(values, collapsed.line)) {
        anyMoved = true;
      }
      for (var i = 0; i < indices.length; i++) {
        next[indices[i]] = collapsed.line[i];
      }
      totalGain += collapsed.gain;
      mergedValues.addAll(collapsed.merged);
    }

    if (!anyMoved) {
      return Cloud2048MoveResult(
        grid: List<int>.unmodifiable(grid),
        gainedScore: 0,
        moved: false,
        mergedValues: const [],
      );
    }

    final spawned = spawnTile(next, random: random);
    return Cloud2048MoveResult(
      grid: List<int>.unmodifiable(spawned),
      gainedScore: totalGain,
      moved: true,
      mergedValues: List<int>.unmodifiable(mergedValues),
    );
  }

  static List<int> _lineIndices(int lineIndex, Cloud2048Direction dir) =>
      switch (dir) {
        Cloud2048Direction.left => [
          for (var c = 0; c < gridSize; c++) lineIndex * gridSize + c,
        ],
        Cloud2048Direction.right => [
          for (var c = gridSize - 1; c >= 0; c--) lineIndex * gridSize + c,
        ],
        Cloud2048Direction.up => [
          for (var r = 0; r < gridSize; r++) r * gridSize + lineIndex,
        ],
        Cloud2048Direction.down => [
          for (var r = gridSize - 1; r >= 0; r--) r * gridSize + lineIndex,
        ],
      };

  static ({List<int> line, int gain, List<int> merged}) _collapseLine(
    List<int> input,
  ) {
    final nonZero = [for (final v in input) if (v != 0) v];
    final out = <int>[];
    final merged = <int>[];
    var gain = 0;
    var i = 0;
    while (i < nonZero.length) {
      if (i + 1 < nonZero.length && nonZero[i] == nonZero[i + 1]) {
        final combined = nonZero[i] * 2;
        out.add(combined);
        merged.add(combined);
        gain += combined;
        i += 2;
      } else {
        out.add(nonZero[i]);
        i += 1;
      }
    }
    while (out.length < gridSize) {
      out.add(0);
    }
    return (line: out, gain: gain, merged: merged);
  }

  static bool hasAvailableMoves(List<int> grid) {
    for (var i = 0; i < grid.length; i++) {
      if (grid[i] == 0) return true;
      final r = i ~/ gridSize;
      final c = i % gridSize;
      if (c + 1 < gridSize && grid[i] == grid[i + 1]) return true;
      if (r + 1 < gridSize && grid[i] == grid[i + gridSize]) return true;
    }
    return false;
  }

  static bool hasReached2048(List<int> grid) => grid.any((v) => v >= 2048);

  static bool _listEquals(List<int> a, List<int> b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  static Future<int> loadBestScore() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_bestScoreKey) ?? 0;
  }

  static Future<void> saveBestScore(int score) async {
    final prefs = await SharedPreferences.getInstance();
    final current = prefs.getInt(_bestScoreKey) ?? 0;
    if (score > current) {
      await prefs.setInt(_bestScoreKey, score);
    }
  }

  static Future<int> claimMilestones(Iterable<int> mergedValues) async {
    final prefs = await SharedPreferences.getInstance();
    final awarded = <int>{
      for (final s in prefs.getStringList(_milestonesKey) ?? const [])
        if (int.tryParse(s) case final int v) v,
    };
    var bonus = 0;
    for (final value in mergedValues) {
      final reward = milestoneRewards[value];
      if (reward != null && awarded.add(value)) {
        bonus += reward;
      }
    }
    if (bonus > 0) {
      await prefs.setStringList(
        _milestonesKey,
        (awarded.toList()..sort()).map((v) => v.toString()).toList(),
      );
      await PointService.addPoints(bonus, source: PointSource.game);
    }
    return bonus;
  }
}
