import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'festival_calendar_service.dart';

class FestivalLauncherService {
  static const _channel = MethodChannel('devops_quiz/festival_launcher');
  static (int, String?)? _synced;

  static Future<void> refresh(String? country) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    final year = DateTime.now().year;
    final key = (year, country);
    if (_synced == key) return;
    try {
      final changes = <String, String>{};
      String? previous;
      for (var date = DateTime.utc(year); date.year <= year + 1;
          date = date.add(const Duration(days: 1))) {
        final icon = FestivalCalendarService.launcherIconOn(date, countryCode: country);
        if (icon != previous) {
          changes[date.toIso8601String().substring(0, 10)] = icon ?? 'default';
          previous = icon;
        }
      }
      changes['${year + 2}-01-01'] = 'default';
      await _channel.invokeMethod<void>('schedule', changes);
      _synced = key;
    } catch (error) {
      debugPrint('Festival launcher schedule unavailable: $error');
    }
  }
}