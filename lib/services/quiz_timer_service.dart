import 'package:shared_preferences/shared_preferences.dart';

class QuizTimerService {
  static const String preferenceKey = 'quiz_timer_seconds';
  static const int defaultSeconds = 25;
  static const int disabled = 0;

  static const List<int> choices = <int>[10, 15, 25, 30, 45, 60, disabled];

  static Future<int> getSeconds() async {
    final prefs = await SharedPreferences.getInstance();
    final value = prefs.getInt(preferenceKey);
    if (value == null || !choices.contains(value)) {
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
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setInt(preferenceKey, seconds)) {
      throw StateError('Unable to persist the quiz timer setting');
    }
  }
}
