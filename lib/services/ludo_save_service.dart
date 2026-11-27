import 'dart:convert';

import 'package:flutter_ludo/flutter_ludo.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ludo_match_history_service.dart';

class LudoSavedGame {
  const LudoSavedGame({
    required this.state,
    required this.botPlayers,
    required this.rewarded,
    required this.matchId,
    this.autoPlay = false,
    this.paused = false,
  });

  final LudoGameState state;
  final Set<int> botPlayers;
  final bool rewarded;
  final String matchId;
  final bool autoPlay;
  final bool paused;
}

class LudoSaveService {
  static const saveKey = 'ludo_saved_game_v1';

  static Future<void> save(
    LudoController controller, {
    required bool rewarded,
    String? matchId,
    Set<int>? botPlayers,
    bool autoPlay = false,
    bool paused = false,
  }) async {
    final snapshot = jsonEncode({
      'state': controller.state.toJson(),
      'bots': (botPlayers ?? controller.botPlayers).toList()..sort(),
      'rewarded': rewarded,
      'matchId': matchId ?? LudoMatchHistoryService.createMatchId(),
      'autoPlay': autoPlay,
      'paused': paused,
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(saveKey, snapshot);
  }

  static Future<LudoSavedGame?> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(saveKey);
    if (raw == null) return null;
    try {
      final data = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      final state = LudoGameState.fromJson(
        Map<String, dynamic>.from(data['state'] as Map),
      );
      final bots = Set<int>.from(data['bots'] as List);
      if (state.players.length < 2 ||
          state.players.length > 4 ||
          bots.any((seat) => seat < 0 || seat >= state.players.length)) {
        return null;
      }
      return LudoSavedGame(
        state: state,
        botPlayers: bots,
        rewarded: data['rewarded'] as bool,
        matchId:
            data['matchId'] as String? ??
            LudoMatchHistoryService.createMatchId(),
        autoPlay: data['autoPlay'] as bool? ?? false,
        paused: data['paused'] as bool? ?? false,
      );
    } catch (_) {
      return null;
    }
  }
}
