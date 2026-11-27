import 'package:devops_quiz/services/festival_calendar_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Ganapati is active for ten local calendar days only', () {
    final start = FestivalCalendarService.windowsForYear(2027)
        .singleWhere((window) => window.kind == FestivalKind.ganapati).startsOn;
    for (var offset = -1; offset <= 10; offset++) {
      final active = FestivalCalendarService.activeWindowsOn(start.add(Duration(days: offset)), countryCode: 'IN');
      expect(active.any((window) => window.kind == FestivalKind.ganapati), offset >= 0 && offset < 10);
    }
  });
  test('launcher uses local festival windows and restores the default', () {
    String? icon(int year, int month, int day, [String country = 'US']) =>
        FestivalCalendarService.launcherIconOn(DateTime(year, month, day), countryCode: country);
    expect(icon(2026, 10, 31), isNull);
    expect(icon(2026, 12, 21), 'basketball');
    expect(icon(2026, 12, 25), 'christmas');
    expect(icon(2026, 12, 27), isNull);
    expect(icon(2026, 12, 31), 'countdown');
    expect(icon(2027, 1, 1), 'countdown');
    expect(icon(2027, 1, 14), 'sankranti');
    expect(icon(2027, 4, 7, 'IN'), 'gudi_padwa');
    expect(icon(2027, 4, 8, 'IN'), isNot('gudi_padwa'));
    expect(icon(2027, 4, 7, 'US'), isNot('gudi_padwa'));
    expect(icon(2027, 9, 21), isNull);
    expect(icon(2027, 10, 2, 'IN'), 'gandhi');
  });
}