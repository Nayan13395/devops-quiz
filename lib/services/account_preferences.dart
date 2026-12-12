import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class AccountPreferences {
  AccountPreferences._(this._store, this._prefix);

  final SharedPreferences _store;
  final String _prefix;
  static String? Function()? currentUid;
  static final _operationStore = Object();

  static T forCurrentAccount<T>(T Function() action) => runZoned(action,
      zoneValues: {_operationStore: getInstance()});

  bool get belongsToActiveAccount => _prefix == _activePrefix();

  static String _activePrefix() {
    final resolve = currentUid;
    final uid = resolve?.call();
    return resolve == null ? '' : uid == null ? 'progress.guest.' : 'progress.uid.${base64Url.encode(utf8.encode(uid))}.';
  }

  static Future<AccountPreferences> getInstance() async {
    final inherited = Zone.current[_operationStore] as Future<AccountPreferences>?;
    if (inherited != null) return inherited;
    final prefix = _activePrefix();
    return AccountPreferences._(await SharedPreferences.getInstance(), prefix);
  }

  int? getInt(String key) => _store.getInt('$_prefix$key');
  double? getDouble(String key) => _store.getDouble('$_prefix$key');
  bool? getBool(String key) => _store.getBool('$_prefix$key');
  String? getString(String key) => _store.getString('$_prefix$key');
  List<String>? getStringList(String key) => _store.getStringList('$_prefix$key');
  bool containsKey(String key) => _store.containsKey('$_prefix$key');
  Future<bool> setInt(String key, int value) => _store.setInt('$_prefix$key', value);
  Future<bool> setDouble(String key, double value) => _store.setDouble('$_prefix$key', value);
  Future<bool> setBool(String key, bool value) => _store.setBool('$_prefix$key', value);
  Future<bool> setString(String key, String value) => _store.setString('$_prefix$key', value);
  Future<bool> setStringList(String key, List<String> value) => _store.setStringList('$_prefix$key', value);
  Future<bool> remove(String key) => _store.remove('$_prefix$key');
  Future<void> reload() => _store.reload();

  static const _ownerKey = 'migration.legacyProgress.owner';
  static const _journalKey = 'migration.legacyProgress.plan';
  static const _doneKey = 'migration.legacyProgress.complete';
  static bool _recovering = false;
  static const _legacyKeys = {
    'total_points', 'game_points_earned', 'quiz_points_earned', 'quiz_count', 'achievements',
    'saved_quiz_questions', 'saved_learning_cards', 'completed_sets_v1', 'certificates_v1',
    'certificate_holder_name', 'current_streak', 'longest_streak', 'last_open_date',
    'daily_quiz_completed', 'daily_quiz_total_completed', 'leaderboard', 'leaderboard_rewards_applied',
    'daily_login_bonus_last_date', 'daily_login_bonus_last_amount', 'find_words_completed_levels_v1',
    'word_guess_completed_levels_v2', 'arrow_puzzle_completed_levels_v1', 'arrow_puzzle_selected_level_v1',
    'cloud_2048_best_score_v1', 'cloud_2048_awarded_milestones_v1', 'jigsaw_completed_levels_v3',
    'jigsaw_selected_level_v3', 'pipeline_completed_levels_v1', 'pipeline_selected_level_v1',
    'chess_saved_game_v1', 'ludo_saved_game_v1', 'ludo_match_history_v1', 'snake_ladders_saved_game_v1',
    'tic_tac_toe_saved_game_v1', 'acknowledged_unlock_notices_v1',
    'maze_completed_v1', 'maze_selected_v1', 'memory_match_highest_unlocked_level_v1',
    'memory_match_all_levels_done_v1', 'spot_difference_completed_assets_v3',
    'lucky_slot_last_play_date', 'lucky_slot_last_reward', 'scratch_card_last_scratch_date',
    'spin_wheel_last_spin_date', 'higher_lower_last_played', 'mystery_deal_completed_date',
    'mystery_deal_last_reward', 'mystery_deal_last_won',
  };

  bool _eligible(String uid) {
    if (uid.isEmpty || currentUid?.call() != uid || !belongsToActiveAccount || _store.getBool(_doneKey) == true) return false;
    final owner = _store.getString(_ownerKey);
    if (owner != null) return owner == uid;
    return _store.getKeys().any(_legacyKeys.contains);
  }

  bool hasLegacyProgress(String uid) => _eligible(uid);

  Object _merged(String key, Object old, Object? current) {
    if (current == null) return old;
    if (old is int && current is int) {
      if (const {'total_points', 'game_points_earned', 'quiz_points_earned', 'quiz_count', 'daily_quiz_total_completed'}.contains(key)) return old + current;
      if (const {'longest_streak', 'cloud_2048_best_score_v1', 'maze_completed_v1', 'memory_match_highest_unlocked_level_v1'}.contains(key)) return old > current ? old : current;
    }
    if (key == 'memory_match_all_levels_done_v1' && old is bool && current is bool) return old || current;
    if (old is List<String> && current is List<String>) return {...current, ...old}.toList();
    if (old is String && current is String && const {'completed_sets_v1', 'certificates_v1', 'leaderboard_rewards_applied'}.contains(key)) {
      final previous = jsonDecode(old) as Map<String, dynamic>;
      final latest = jsonDecode(current) as Map<String, dynamic>;
      if (key == 'completed_sets_v1') {
        for (final entry in previous.entries) {
          final sets = latest.putIfAbsent(entry.key, () => <String, dynamic>{}) as Map;
          for (final score in (entry.value as Map).entries) {
            if (sets[score.key] == null || (score.value as int) > (sets[score.key] as int)) sets[score.key] = score.value;
          }
        }
      }
      return jsonEncode({...previous, ...latest});
    }
    return current;
  }

  Future<bool> recoverLegacy(String uid) async {
    if (_recovering || !_eligible(uid)) return false;
    _recovering = true;
    try {
      var journal = _store.getString(_journalKey);
      if (journal == null) {
        final plan = <String, dynamic>{};
        for (final key in _store.getKeys()) {
          if (!_legacyKeys.contains(key) && !RegExp(r'^arrow_puzzle_hints_v1_\d+$').hasMatch(key) && key != 'referral_reward_applied_$uid') continue;
          final before = _store.get('$_prefix$key');
          plan[key] = [before, _merged(key, _store.get(key)!, before)];
        }
        journal = jsonEncode(plan);
        if (!await _store.setString(_ownerKey, uid) || !await _store.setString(_journalKey, journal)) throw StateError('Could not save restore plan');
      }
      for (final entry in (jsonDecode(journal) as Map<String, dynamic>).entries) {
        if (!belongsToActiveAccount) throw StateError('Account changed during recovery');
        final key = entry.key;
        final pair = entry.value as List;
        final current = jsonEncode(_store.get('$_prefix$key'));
        if (current != jsonEncode(pair.first) || current == jsonEncode(pair.last)) continue;
        final ok = await switch (pair.last) {
          final int value => setInt(key, value), final String value => setString(key, value),
          final bool value => setBool(key, value), final double value => setDouble(key, value),
          final List value => setStringList(key, value.cast<String>()),
          _ => throw StateError('Unknown progress format'),
        };
        if (!ok) throw StateError('Could not restore progress');
      }
      if (!await _store.setBool(_doneKey, true)) throw StateError('Could not finish recovery');
      return true;
    } finally {
      _recovering = false;
    }
  }

  Future<void> clear() async {
    if (_prefix.isEmpty) throw StateError('Cannot reset an unscoped profile');
    for (final key in _store.getKeys().where((key) => key.startsWith(_prefix)).toList()) {
      await _store.remove(key);
    }
  }
}