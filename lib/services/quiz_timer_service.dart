import 'package:shared_preferences/shared_preferences.dart';

import 'certificate_service.dart';
import 'entitlement_service.dart';
import 'point_service.dart';

class QuizTimerService {
  static const String preferenceKey = 'quiz_timer_seconds';
  static const int defaultSeconds = 25;
  static const int disabled = 0;

  static const List<int> choices = <int>[10, 15, 25, 30, 45, 60, disabled];

  static bool isChoiceUnlockedWith({
    required int seconds,
    required int totalPoints,
    required int certificateCount,
  }) {
    if (seconds == disabled) {
      return EntitlementService.timerOffUnlocked;
    }
    if (seconds <= 30) {
      return choices.contains(seconds);
    }
    if (EntitlementService.extendedTimerUnlocked) {
      return true;
    }
    if (seconds == 45) {
      return certificateCount >= 5 || totalPoints >= 500000;
    }
    if (seconds == 60) {
      return certificateCount >= 10 || totalPoints >= 750000;
    }
    return false;
  }

  static Future<bool> isChoiceUnlocked(int seconds) async {
    if (seconds == disabled) return EntitlementService.timerOffUnlocked;
    if (seconds <= 30) return choices.contains(seconds);
    if (EntitlementService.extendedTimerUnlocked) return true;
    final totalPoints = await PointService.getTotalPoints();
    final certificateCount = await CertificateService.certificateCount();
    return isChoiceUnlockedWith(
      seconds: seconds,
      totalPoints: totalPoints,
      certificateCount: certificateCount,
    );
  }

  static Future<int> getSeconds() async {
    final prefs = await SharedPreferences.getInstance();
    final value = prefs.getInt(preferenceKey);
    if (value == null || !choices.contains(value)) {
      return defaultSeconds;
    }
    if (!await isChoiceUnlocked(value)) {
      return defaultSeconds;
    }
    return value;
  }

  static Future<void> setSeconds(int seconds) async {
    if (!choices.contains(seconds)) {
      throw ArgumentError.value(
        seconds,
        'seconds',
        'Quiz timer must be one of $choices',
      );
    }
    if (!await isChoiceUnlocked(seconds)) {
      throw StateError('Quiz timer option $seconds is locked');
    }
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setInt(preferenceKey, seconds)) {
      throw StateError('Unable to persist the quiz timer setting');
    }
  }
}
