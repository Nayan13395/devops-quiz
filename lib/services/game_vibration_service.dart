import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

class GameVibrationService {
  GameVibrationService._();

  static const String preferenceKey = 'game_vibration_enabled';
  static const MethodChannel _channel = MethodChannel(
    'devops_quiz/game_vibration',
  );

  @visibleForTesting
  static Future<void> Function() hapticFeedback = _platformFeedback;

  static Future<void> _platformFeedback() async {
    await _channel.invokeMethod<void>('vibrate');
  }

  static bool get isSupported {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  static Future<bool> isEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(preferenceKey) ?? true;
  }

  static Future<void> setEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    try {
      if (!await prefs.setBool(preferenceKey, enabled)) {
        throw StateError('Could not save vibration preference');
      }
    } catch (_) {
      await prefs.reload();
      rethrow;
    }
  }

  static Future<void> vibrateCorrectAnswer() async {
    if (!isSupported) return;
    try {
      if (await isEnabled()) {
        await hapticFeedback();
      }
    } catch (error, stack) {
      debugPrint('Unable to vibrate for correct answer: $error\n$stack');
    }
  }
}
