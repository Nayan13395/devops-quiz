import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'account_preferences.dart';
import 'leaderboard_service.dart';

enum PointSource { quiz, game, other }

String formatPointValue(int points) {
  if (points < 0) {
    final formatted = formatPointValue(-points);
    return '-$formatted';
  }
  if (points > 10000000) {
    if (points >= 1000000000000) {
      return _formatCompactPoint(points / 1000000000000, 'T');
    }
    if (points >= 1000000000) {
      return _formatCompactPoint(points / 1000000000, 'B');
    }
    return _formatCompactPoint(points / 1000000, 'M');
  }

  final text = points.toString();
  if (text.length <= 3) return text;
  final lastThree = text.substring(text.length - 3);
  final prefix = text.substring(0, text.length - 3);
  final buffer = StringBuffer();
  for (var i = 0; i < prefix.length; i++) {
    if (i > 0 && (prefix.length - i) % 2 == 0) {
      buffer.write(',');
    }
    buffer.write(prefix[i]);
  }
  return '$buffer,$lastThree';
}

String _formatCompactPoint(double value, String suffix) {
  final rounded = (value * 10).round() / 10;
  final text = rounded == rounded.roundToDouble()
      ? rounded.toInt().toString()
      : rounded.toStringAsFixed(1);
  return '$text$suffix';
}

class PointService {
  static String formatPoints(int points) => formatPointValue(points);
  static final changes = ValueNotifier<int>(0);
  static const String _pointsKey = "total_points";
  static const String _quizPointsKey = 'quiz_points_earned';
  static const String _gamePointsKey = 'game_points_earned';
  static const String _leaderboardRewardsKey = 'leaderboard_rewards_applied';
  static final Map<String, Future<void>> _pendingReferralRewards = {};
  static Future<void>? _balanceOperation;

  static Future<T> _mutateBalance<T>(Future<T> Function() action) =>
      AccountPreferences.forCurrentAccount(() {
        final next =
            _balanceOperation?.then((_) => action()) ?? Future<T>.sync(action);
        late final Future<void> tail;
        tail = next.then<void>(
          (_) {
            if (identical(_balanceOperation, tail)) _balanceOperation = null;
          },
          onError: (Object error, StackTrace stack) {
            debugPrint('Point balance update failed: $error\n$stack');
            if (identical(_balanceOperation, tail)) _balanceOperation = null;
          },
        );
        _balanceOperation = tail;
        return next;
      });

  static Future<bool> spendPoints(int points) {
    if (points <= 0) {
      throw ArgumentError.value(points, 'points', 'Must be positive');
    }
    return _mutateBalance(() async {
      final prefs = await AccountPreferences.getInstance();
      if (await getTotalPoints() < points) return false;
      // Leaderboard rewards remain in their receipt ledger; debit the wallet.
      final balance = (prefs.getInt(_pointsKey) ?? 0) - points;
      try {
        if (!await prefs.setInt(_pointsKey, balance)) {
          throw StateError('Could not save point balance');
        }
      } catch (_) {
        await prefs.reload();
        rethrow;
      }
      changes.value++;
      return true;
    });
  }

  static Future<int> getTotalPoints() async {
    final prefs = await AccountPreferences.getInstance();
    final points = prefs.getInt(_pointsKey) ?? 0;
    final rawRewards = prefs.getString(_leaderboardRewardsKey);
    if (rawRewards == null) return points;

    final rewards = Map<String, dynamic>.from(jsonDecode(rawRewards));
    return points +
        rewards.values.whereType<num>().fold<int>(
          0,
          (sum, reward) => sum + reward.toInt(),
        );
  }

  static Future<Map<PointSource, int>> getEarnedPoints() async {
    final prefs = await AccountPreferences.getInstance();
    return {
      PointSource.quiz: prefs.getInt(_quizPointsKey) ?? 0,
      PointSource.game: prefs.getInt(_gamePointsKey) ?? 0,
    };
  }

  static Future<void> _recordSource(
    AccountPreferences prefs,
    int points,
    PointSource source,
  ) async {
    if (points <= 0 || source == PointSource.other) return;
    final key = source == PointSource.quiz ? _quizPointsKey : _gamePointsKey;
    await prefs.setInt(key, (prefs.getInt(key) ?? 0) + points);
  }

  static Future<void> addPoints(
    int points, {
    PointSource source = PointSource.other,
  }) => _mutateBalance(() async {
    final prefs = await AccountPreferences.getInstance();

    final total = (prefs.getInt(_pointsKey) ?? 0) + points;

    await prefs.setInt(_pointsKey, total);
    await _recordSource(prefs, points, source);
    changes.value++;

    final leaderboard = LeaderboardService();
    await leaderboard.saveScore(points);
    if (!prefs.belongsToActiveAccount) return;
    unawaited(
      leaderboard.submitDailyPoints(points).catchError((Object error) {
        debugPrint('Universal leaderboard update failed: $error');
      }),
    );
  });

  static Future<void> addLocalPoints(
    int points, {
    PointSource source = PointSource.other,
  }) => _mutateBalance(() async {
    if (points <= 0) return;

    final prefs = await AccountPreferences.getInstance();
    final total = (prefs.getInt(_pointsKey) ?? 0) + points;
    await prefs.setInt(_pointsKey, total);
    await _recordSource(prefs, points, source);
    changes.value++;
    await LeaderboardService().saveScore(points);
  });

  static Future<void> applyReferralReward(String uid, int cumulativePoints) {
    if (AccountPreferences.currentUid != null &&
        AccountPreferences.currentUid!() != uid) {
      return Future.value();
    }
    if (uid.isEmpty || cumulativePoints < 0) return Future.value();
    final pending = _pendingReferralRewards[uid];
    if (pending != null) {
      return pending.then((_) => applyReferralReward(uid, cumulativePoints));
    }
    final operation =
        AccountPreferences.forCurrentAccount(
          () => _creditReferralDifference(uid, cumulativePoints),
        ).whenComplete(() {
          _pendingReferralRewards.remove(uid);
        });
    _pendingReferralRewards[uid] = operation;
    return operation;
  }

  static Future<void> _creditReferralDifference(
    String uid,
    int cumulativePoints,
  ) async {
    final prefs = await AccountPreferences.getInstance();
    final receiptKey = 'referral_reward_applied_$uid';
    final applied = prefs.getInt(receiptKey) ?? 0;
    if (cumulativePoints <= applied) return;
    await addLocalPoints(cumulativePoints - applied);
    await prefs.setInt(receiptKey, cumulativePoints);
  }

  static Future<void> applyLeaderboardReward(String date, int points) async {
    if (date.isEmpty || points <= 0) return;

    final prefs = await AccountPreferences.getInstance();
    final rawRewards = prefs.getString(_leaderboardRewardsKey);
    final rewards = rawRewards == null
        ? <String, dynamic>{}
        : Map<String, dynamic>.from(jsonDecode(rawRewards));

    if (rewards.containsKey(date)) return;

    rewards[date] = points;
    await prefs.setString(_leaderboardRewardsKey, jsonEncode(rewards));
    changes.value++;
  }

  static Future<void> resetPoints() async {
    final prefs = await AccountPreferences.getInstance();
    await prefs.remove(_pointsKey);
    await prefs.remove(_quizPointsKey);
    await prefs.remove(_gamePointsKey);
    await prefs.remove(_leaderboardRewardsKey);
    changes.value++;
  }
}
