import 'dart:math';

import 'account_preferences.dart';

class PlinkoChip {
  PlinkoChip({required this.id, required this.x, required this.y});

  final int id;
  double x;
  double y;
  double vx = 0;
  double vy = 0;
  bool settled = false;
  int? slot;
  int steps = 0;
}

class PlinkoResult {
  const PlinkoResult({required this.slot, required this.points});

  final int slot;
  final int points;
}

class PlinkoGameService {
  static const pegRows = 9;
  static const slotCount = 9;
  static const maxSteps = 900;
  static const dropsPerDay = 5;
  static const _dailyDropsDateKey = 'plinko_daily_drops_date';
  static const _dailyDropsCountKey = 'plinko_daily_drops_count';
  static const _dailyPointsKey = 'plinko_daily_points';
  static const slotRewards = <int>[0, 10, 25, 50, 100, 50, 25, 10, 0];

  static Future<bool>? _dropOperation;

  static String localDateKey([DateTime? time]) {
    final now = time ?? DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  static Future<int> getRemainingDrops({DateTime? now}) async {
    final today = localDateKey(now);
    final prefs = await AccountPreferences.getInstance();
    final savedDate = prefs.getString(_dailyDropsDateKey);
    final count = savedDate == today
        ? (prefs.getInt(_dailyDropsCountKey) ?? 0)
        : 0;
    final remaining = dropsPerDay - count;
    return remaining < 0 ? 0 : remaining;
  }

  static Future<int> getDailyPoints(String day) async {
    final prefs = await AccountPreferences.getInstance();
    final saved = prefs.getString(_dailyPointsKey)?.split(':');
    if (saved == null || saved.length != 2 || saved.first != day) return 0;
    return int.tryParse(saved.last) ?? 0;
  }

  static Future<void> saveDailyPoints(String day, int points) async {
    final prefs = await AccountPreferences.getInstance();
    await prefs.setString(_dailyPointsKey, '$day:$points');
  }

  static Future<bool> consumeDrop({DateTime? now}) {
    final operation =
        _dropOperation?.then((_) => _consumeDropOnce(now: now)) ??
        _consumeDropOnce(now: now);
    _dropOperation = operation;
    return operation;
  }

  static Future<bool> _consumeDropOnce({DateTime? now}) async {
    final today = localDateKey(now);
    final prefs = await AccountPreferences.getInstance();
    final savedDate = prefs.getString(_dailyDropsDateKey);
    final count = savedDate == today
        ? (prefs.getInt(_dailyDropsCountKey) ?? 0)
        : 0;
    if (count >= dropsPerDay) return false;

    if (savedDate != today &&
        !await prefs.setString(_dailyDropsDateKey, today)) {
      throw StateError('Could not save Plinko drop date');
    }
    if (!await prefs.setInt(_dailyDropsCountKey, count + 1)) {
      throw StateError('Could not save Plinko drop count');
    }
    return true;
  }

  static int rewardForSlot(int slot) {
    if (slot < 0 || slot >= slotRewards.length) return 0;
    return slotRewards[slot];
  }

  static int slotFromPosition(double x, double width) {
    final normalized = ((x / width) * slotCount).floor();
    return normalized.clamp(0, slotCount - 1);
  }

  static PlinkoChip createChip(int id, double normalizedX) {
    return PlinkoChip(id: id, x: normalizedX.clamp(0.08, 0.92), y: 0.03);
  }

  static bool hasChipOverlap(
    PlinkoChip chip,
    Iterable<PlinkoChip> chips,
    double chipRadius,
  ) {
    for (final other in chips) {
      if (identical(chip, other)) continue;
      if ((chip.x - other.x).abs() < chipRadius * 2 &&
          (chip.y - other.y).abs() < chipRadius * 2) {
        return true;
      }
    }
    return false;
  }

  static PlinkoResult simulateDrop({
    required double release,
    required Random random,
  }) {
    var x = release.clamp(0.08, 0.92);
    var vx = 0.0;
    for (var row = 0; row < pegRows; row++) {
      final pegX = row.isEven ? 0.06 : 0.11;
      x = (x + vx * 0.012).clamp(0.06, 0.94);
      vx =
          (random.nextBool() ? 0.055 : -0.055) +
          (pegX - x).clamp(-0.025, 0.025);
      x = (x + vx).clamp(0.06, 0.94);
    }
    final slot = slotFromPosition(x, 1);
    return PlinkoResult(slot: slot, points: rewardForSlot(slot));
  }

  static void stepChip(
    PlinkoChip chip,
    double width,
    double height,
    Random random,
    List<PlinkoChip> chips,
  ) {
    if (chip.settled) return;
    chip.steps++;
    chip.vy += 0.0018;
    chip.vx *= 0.985;

    for (var row = 0; row < pegRows; row++) {
      final top = 0.13 + row * 0.074;
      final offset = row.isEven ? 0 : width * 0.055;
      for (var column = 0; column < 9; column++) {
        final pegX = 0.11 * width + column * width * 0.0975 + offset;
        final pegY = top * height;
        final dx = chip.x * width - pegX;
        final dy = chip.y * height - pegY;
        final distance = sqrt(dx * dx + dy * dy);
        final radius = width * 0.018;
        if (distance > 0 && distance < radius * 2.2) {
          final nx = dx / distance;
          final ny = dy / distance;
          chip.vx = nx * 0.0055 + (random.nextBool() ? 0.0018 : -0.0018);
          chip.vy = max(0.001, ny.abs() * 0.002);
          chip.x += nx * 0.004;
          chip.y += ny * 0.004;
        }
      }
    }

    for (final other in chips) {
      if (identical(chip, other) || other.settled) continue;
      final dx = (chip.x - other.x) * width;
      final dy = (chip.y - other.y) * height;
      final distance = sqrt(dx * dx + dy * dy);
      if (distance > 0 && distance < width * 0.032) {
        final nx = dx / distance;
        chip.vx += nx * 0.002;
        chip.x += nx * 0.002;
      }
    }

    chip.x += chip.vx;
    chip.y += chip.vy;
    chip.x = chip.x.clamp(0.04, 0.96);

    if (chip.y >= 0.86 || chip.steps >= maxSteps) {
      chip.y = 0.86;
      chip.vx = 0;
      chip.vy = 0;
      chip.settled = true;
      chip.slot = slotFromPosition(chip.x, 1);
    }
  }
}
