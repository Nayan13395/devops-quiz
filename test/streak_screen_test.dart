import 'package:devops_quiz/app_localization_delegates.dart';
import 'package:devops_quiz/l10n/app_localizations.dart';
import 'package:devops_quiz/screens/leaderboard_screen.dart';
import 'package:devops_quiz/widgets/streak_card.dart';
import 'package:flutter/material.dart';
import 'package:devops_quiz/services/streak_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'streak card opens a localized ribbon with both counts and next reward',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'current_streak': 3,
        'longest_streak': 8,
      });
      const locale = Locale('es');
      final text = lookupAppLocalizations(locale);
      await tester.pumpWidget(
        const MaterialApp(
          locale: locale,
          localizationsDelegates: appLocalizationDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: StreakCard()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('3 ${text.days}'));
      await tester.pumpAndSettle();
      expect(find.text(text.streakCurrent), findsOneWidget);
      expect(find.text('3 ${text.days}'), findsOneWidget);
      expect(find.text(text.streakLongest), findsOneWidget);
      expect(find.text('8 ${text.days}'), findsOneWidget);
      expect(find.byIcon(Icons.flag_rounded), findsNWidgets(2));
      expect(find.text('400 ${text.points}'), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.byType(StreakCard), findsOneWidget);
      await tester.tap(find.text(text.points));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(LeaderboardScreen), findsOneWidget);
    },
  );

  test('legacy streak survives a break as the personal best', () async {
    SharedPreferences.setMockInitialValues({
      'current_streak': 9,
      'last_open_date': DateTime.now()
          .subtract(const Duration(days: 4))
          .toIso8601String(),
    });
    await StreakService.checkDailyReward();
    expect(await StreakService.getStats(), (current: 1, longest: 9));
  });

  test(
    'longest streak advances only when a new day extends the record',
    () async {
      final now = DateTime.now();
      SharedPreferences.setMockInitialValues({
        'current_streak': 8,
        'longest_streak': 8,
        'last_open_date': DateTime(
          now.year,
          now.month,
          now.day - 1,
        ).toIso8601String(),
      });
      await StreakService.checkDailyReward();
      await StreakService.checkDailyReward();
      expect(await StreakService.getStats(), (current: 9, longest: 9));
    },
  );
}
