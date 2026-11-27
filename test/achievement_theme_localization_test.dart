import 'package:devops_quiz/app_localization_delegates.dart';
import 'package:devops_quiz/l10n/achievement_localizations.dart';
import 'package:devops_quiz/l10n/app_localizations.dart';
import 'package:devops_quiz/models/app_theme.dart';
import 'package:devops_quiz/screens/achievement_screen.dart';
import 'package:devops_quiz/services/achievement_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _app(Widget home, String language) => MaterialApp(
  locale: Locale(language),
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: appLocalizationDelegates,
  home: home,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('English text matches the stable source definitions', (
    tester,
  ) async {
    late BuildContext context;
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (c) {
            context = c;
            return const SizedBox();
          },
        ),
        'en',
      ),
    );
    for (final achievement in await AchievementService.getAchievements()) {
      final text = achievementText(context, achievement);
      expect(text.title, achievement.title, reason: achievement.id);
      expect(text.description, achievement.description, reason: achievement.id);
    }
    for (final theme in AppThemes.all) {
      expect(themeDisplayName(context, theme), theme.name);
      expect(
        themeFreePeriodText(context, theme),
        AppThemes.freePeriodLabel(theme),
      );
    }
  });

  testWidgets('every locale resolves every achievement and theme', (
    tester,
  ) async {
    final achievements = await AchievementService.getAchievements();
    for (final locale in AppLocalizations.supportedLocales) {
      late BuildContext context;
      await tester.pumpWidget(
        _app(
          Builder(
            builder: (c) {
              context = c;
              return const SizedBox();
            },
          ),
          locale.languageCode,
        ),
      );
      var translated = 0;
      for (final achievement in achievements) {
        final text = achievementText(context, achievement);
        expect(text.title.trim(), isNotEmpty);
        expect(text.description.trim(), isNotEmpty);
        expect(text.title, isNot(contains('{')));
        expect(text.description, isNot(contains('{')));
        if (text.title != achievement.title) translated++;
      }
      for (final theme in AppThemes.all) {
        expect(themeDisplayName(context, theme).trim(), isNotEmpty);
      }
      if (locale.languageCode != 'en') {
        expect(
          translated,
          greaterThan(achievements.length ~/ 2),
          reason: locale.languageCode,
        );
      }
    }
  });

  testWidgets('achievement list shows localized content; ids stay stable', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const AchievementScreen(), 'es'));
    await tester.pumpAndSettle();
    final l10n = lookupAppLocalizations(const Locale('es'));
    expect(find.text(l10n.achLocFirstQuizTitle), findsNothing);
    await tester.tap(find.byKey(const ValueKey('achievement-category-quiz')));
    await tester.pumpAndSettle();
    expect(find.text(l10n.achLocFirstQuizTitle), findsOneWidget);
    expect(find.text('First Quiz'), findsNothing);
    final achievements = await AchievementService.getAchievements();
    expect(achievements.first.id, 'first_quiz');
    expect(achievements.first.title, 'First Quiz');
  });

  testWidgets('achievement cards follow the active category-page theme', (
    tester,
  ) async {
    await _checkAchievementCardTheme(tester);
  });

  testWidgets('ribbon moves freely across five flags and back', (tester) async {
    await tester.pumpWidget(_app(const AchievementScreen(), 'en'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('achievement-category-streak')));
    await tester.pumpAndSettle();
    final ribbon = find.byType(SingleChildScrollView);
    final firstFlag = find.descendant(
      of: ribbon,
      matching: find.byIcon(Icons.flag_rounded),
    ).first;
    expect(find.text('1 / 26'), findsOneWidget);
    expect(tester.getCenter(firstFlag).dx - tester.getTopLeft(ribbon).dx, 42);
    final scroll = tester
        .state<ScrollableState>(
          find.descendant(of: ribbon, matching: find.byType(Scrollable)),
        )
        .position;
    await tester.timedDrag(
      ribbon,
      const Offset(-490, 0),
      const Duration(seconds: 2),
    );
    await tester.pumpAndSettle();
    final forward = scroll.pixels;
    expect(forward, greaterThan(5 * 84));
    expect(forward % 84, isNot(closeTo(0, .01)));
    expect(find.text('${(forward / 84).round() + 1} / 26'), findsOneWidget);
    await tester.timedDrag(
      ribbon,
      const Offset(205, 0),
      const Duration(seconds: 2),
    );
    await tester.pumpAndSettle();
    expect(scroll.pixels, inExclusiveRange(0, forward));
    expect(
      find.text('${(scroll.pixels / 84).round() + 1} / 26'),
      findsOneWidget,
    );
  });

  testWidgets('every achievement has a uniquely coloured milestone flag', (
    tester,
  ) async {
    final achievements = await AchievementService.getAchievements();
    await tester.pumpWidget(_app(const AchievementScreen(), 'en'));
    await tester.pumpAndSettle();
    final colours = <Color>{};
    final ids = <String>{};
    for (final group
        in achievements
            .map((item) => AchievementService.metricFor(item.id) ?? item.id)
            .toSet()) {
      final category = find.byKey(ValueKey('achievement-category-$group'));
      await tester.ensureVisible(category);
      await tester.tap(category);
      await tester.pumpAndSettle();
      while (true) {
        for (final item in achievements) {
          final flag = find.byKey(ValueKey('milestone-flag-${item.id}'));
          if (flag.hitTestable().evaluate().isEmpty || !ids.add(item.id))
            continue;
          expect(flag, findsOneWidget);
          expect(
            colours.add(tester.widget<Icon>(flag).color!),
            isTrue,
            reason: item.id,
          );
        }
        final next = find.widgetWithIcon(IconButton, Icons.chevron_right);
        if (tester.widget<IconButton>(next).onPressed == null) break;
        await tester.tap(next);
        await tester.pumpAndSettle();
      }
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
    }
    expect(ids, achievements.map((item) => item.id).toSet());
  });
}

Future<void> _checkAchievementCardTheme(WidgetTester tester) async {
  final scheme = ColorScheme.fromSeed(
    seedColor: Colors.deepOrange,
    brightness: Brightness.dark,
  );
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(colorScheme: scheme),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: appLocalizationDelegates,
      home: const AchievementScreen(),
    ),
  );
  await tester.pumpAndSettle();

  final category = find.byKey(const ValueKey('achievement-category-points'));
  final badge = tester.widget<CircleAvatar>(
    find.descendant(of: category, matching: find.byType(CircleAvatar)),
  );
  expect(badge.backgroundColor, scheme.primaryContainer);
  expect(find.text('🏆 Achievements'), findsNothing);
  expect(find.text('Achievements'), findsOneWidget);
}
