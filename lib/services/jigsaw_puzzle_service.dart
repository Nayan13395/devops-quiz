import 'dart:math';

import 'account_preferences.dart';
import 'entitlement_service.dart';

import 'point_service.dart';
import 'game_rewards.dart';

typedef JigsawPieceEdges = ({int top, int right, int bottom, int left});

class JigsawPuzzleService {
  JigsawPuzzleService._();

  static final int levelCount = artworkAssets.length;
  static const int rewardPerLevel = GameRewards.levelCompletion;
  static const String _completedKey = 'jigsaw_completed_levels_v3';
  static const String _selectedKey = 'jigsaw_selected_level_v3';

  static final List<String> artworkAssets = List.unmodifiable([
    for (var level = 1; level <= 300; level++) 'assets/Jigsaw/$level.webp',
  ]);

  static String artworkFor(int level) {
    if (level < 1 || level > levelCount) {
      throw RangeError.range(level, 1, levelCount, 'level');
    }
    return artworkAssets[level - 1];
  }

  /// Columns and rows of the grid: 6, 12, 20 and 24 pieces. The pictures are
  /// all 3:2, so pieces stay close to square.
  static ({int cols, int rows}) gridFor(int level) {
    if (level < 1 || level > levelCount) {
      throw RangeError.range(level, 1, levelCount, 'level');
    }
    if (level <= 30) return (cols: 3, rows: 2);
    if (level <= 100) return (cols: 4, rows: 3);
    if (level <= 200) return (cols: 5, rows: 4);
    return (cols: 6, rows: 4);
  }

  static int _edgeDirection(int level, int row, int column, int orientation) {
    final seed =
        level * 73856093 ^
        row * 19349663 ^
        column * 83492791 ^
        orientation * 2654435761;
    return Random(seed).nextBool() ? 1 : -1;
  }

  /// For each side: 1 for a knob, -1 for a socket and 0 for a flat border.
  /// Touching sides of neighbouring pieces always have opposite values.
  static JigsawPieceEdges pieceEdgesFor(int level, int piece) {
    final grid = gridFor(level);
    final total = grid.cols * grid.rows;
    if (piece < 0 || piece >= total) {
      throw RangeError.range(piece, 0, total - 1, 'piece');
    }
    final row = piece ~/ grid.cols;
    final column = piece % grid.cols;
    return (
      top: row == 0 ? 0 : -_edgeDirection(level, row - 1, column, 0),
      right: column == grid.cols - 1
          ? 0
          : _edgeDirection(level, row, column, 1),
      bottom: row == grid.rows - 1 ? 0 : _edgeDirection(level, row, column, 0),
      left: column == 0 ? 0 : -_edgeDirection(level, row, column - 1, 1),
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
      EntitlementService.gameLevelUnlocked('jigsaw', level) ||
      level == 1 ||
      completed.contains(level - 1);

  static Future<bool> completeLevel(int level) async {
    if (level < 1 || level > levelCount) return false;

    final prefs = await AccountPreferences.getInstance();
    final completed = <int>{
      for (final value in prefs.getStringList(_completedKey) ?? const [])
        if (int.tryParse(value) case final int parsed)
          if (parsed >= 1 && parsed <= levelCount) parsed,
    };
    if (!isUnlocked(level, completed) || !completed.add(level)) return false;

    await prefs.setStringList(
      _completedKey,
      (completed.toList()..sort()).map((value) => value.toString()).toList(),
    );
    await PointService.addPoints(rewardPerLevel, source: PointSource.game);
    return true;
  }
}
