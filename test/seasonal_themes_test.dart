import 'package:devops_quiz/models/app_theme.dart';
import 'package:devops_quiz/theme_provider.dart';
import 'package:devops_quiz/services/theme_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Sky Orange unlocks at 175000 points with readable contrast', () {
    final theme = AppThemes.getTheme(AppThemeType.skyOrange);
    expect(theme.name, 'Sky Orange');
    expect(theme.requiredPoints, 175000);
    expect(theme.category, ThemeCategory.points);
    expect(AppThemes.isUnlocked(theme, 174999), isFalse);
    expect(AppThemes.isUnlocked(theme, 175000), isTrue);
    expect(theme.primaryColor, const Color(0xFF0277BD));
    expect(theme.secondaryColor, const Color(0xFFF57C00));

    double contrast(Color first, Color second) {
      final firstLuminance = first.computeLuminance();
      final secondLuminance = second.computeLuminance();
      final light = firstLuminance > secondLuminance
          ? firstLuminance
          : secondLuminance;
      final dark = firstLuminance > secondLuminance
          ? secondLuminance
          : firstLuminance;
      return (light + 0.05) / (dark + 0.05);
    }

    expect(
      contrast(theme.primaryColor, Colors.white),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      contrast(theme.secondaryColor, Colors.black),
      greaterThanOrEqualTo(4.5),
    );

    final ordered = AppThemes.sortedByUnlock.map((item) => item.type).toList();
    expect(
      ordered.indexOf(AppThemeType.aurora),
      lessThan(ordered.indexOf(AppThemeType.skyOrange)),
    );
    expect(
      ordered.indexOf(AppThemeType.skyOrange),
      lessThan(ordered.indexOf(AppThemeType.matrix)),
    );
  });

  group('special themes', () {
    test('theme catalog is ordered by unlock points with stable ties', () {
      final ordered = AppThemes.sortedByUnlock;
      expect(ordered.take(2).map((theme) => theme.type), [
        AppThemeType.light,
        AppThemeType.dark,
      ]);
      for (int index = 1; index < ordered.length; index++) {
        expect(
          ordered[index - 1].requiredPoints,
          lessThanOrEqualTo(ordered[index].requiredPoints),
        );
      }
      final types = ordered.map((theme) => theme.type).toList();
      expect(
        types.indexOf(AppThemeType.valentineDay),
        lessThan(types.indexOf(AppThemeType.ocean)),
      );
      expect(AppThemes.getTheme(AppThemeType.barbee).primaryColor, isNotNull);
      expect(
        AppThemes.getTheme(AppThemeType.dqSpecial).tertiaryColor,
        isNotNull,
      );
    });

    test('Valentine Day is free February 7 through 14 every year', () {
      final theme = AppThemes.getTheme(AppThemeType.valentineDay);
      for (final year in [2026, 2027]) {
        expect(
          AppThemes.isUnlocked(theme, 0, now: DateTime(year, 2, 6)),
          isFalse,
        );
        expect(
          AppThemes.isUnlocked(theme, 0, now: DateTime(year, 2, 7)),
          isTrue,
        );
        expect(
          AppThemes.isUnlocked(theme, 0, now: DateTime(year, 2, 14)),
          isTrue,
        );
        expect(
          AppThemes.isUnlocked(theme, 0, now: DateTime(year, 2, 15)),
          isFalse,
        );
      }
      expect(theme.requiredPoints, 0);
      expect(
        AppThemes.isUnlocked(theme, 40000, now: DateTime(2026, 11, 13)),
        isFalse,
      );
    });

    test('Barbee and Valentine are special and not point unlocks', () {
      for (final type in [AppThemeType.barbee, AppThemeType.valentineDay]) {
        final theme = AppThemes.getTheme(type);
        expect(theme.category, ThemeCategory.special);
        expect(theme.requiredPoints, 0);
      }
      expect(
        AppThemes.isUnlocked(AppThemes.getTheme(AppThemeType.barbee), 1000000),
        isFalse,
      );
    });

    test('DQ Special is free March 8 through 15 every year', () {
      final theme = AppThemes.getTheme(AppThemeType.dqSpecial);
      for (final year in [2026, 2027]) {
        expect(
          AppThemes.isUnlocked(theme, 0, now: DateTime(year, 3, 7)),
          isFalse,
        );
        expect(
          AppThemes.isUnlocked(theme, 0, now: DateTime(year, 3, 8)),
          isTrue,
        );
        expect(
          AppThemes.isUnlocked(theme, 0, now: DateTime(year, 3, 15)),
          isTrue,
        );
        expect(
          AppThemes.isUnlocked(theme, 0, now: DateTime(year, 3, 16)),
          isFalse,
        );
      }
    });

    test('movie release themes use exactly 15 days and cite sources', () {
      final releaseThemes = [
        (AppThemeType.king, DateTime(2026, 12, 24)),
        (AppThemeType.dunePartThree, DateTime(2026, 12, 18)),
        (AppThemeType.golmaalFive, DateTime(2027, 1, 8)),
        (AppThemeType.loveAndWar, DateTime(2027, 1, 21)),
        (AppThemeType.prideOfBharat, DateTime(2027, 1, 21)),
        (AppThemeType.naagzilla, DateTime(2027, 2, 12)),
        (AppThemeType.lagJaGale, DateTime(2027, 5, 14)),
        (AppThemeType.spiderManBeyondTheSpiderVerse, DateTime(2027, 6, 18)),
        (AppThemeType.supermanManOfTomorrow, DateTime(2027, 7, 9)),
        (AppThemeType.frozenThree, DateTime(2027, 11, 24)),
        (AppThemeType.tumbbadTwo, DateTime(2027, 12, 3)),
        (AppThemeType.avengersSecretWars, DateTime(2027, 12, 17)),
      ];

      for (final entry in releaseThemes) {
        final theme = AppThemes.getTheme(entry.$1);
        expect(theme.category, ThemeCategory.special);
        expect(theme.requiredPoints, 0);
        expect(theme.releaseDate?.date, entry.$2);
        expect(theme.releaseSourceUrl, isNotEmpty);
        expect(theme.releaseDateChecked, '2026-12-12');

        final release = entry.$2;
        final start = DateTime(release.year, release.month, release.day - 7);
        final end = DateTime(release.year, release.month, release.day + 7);
        expect(
          AppThemes.freeUntil(
            theme,
            now: DateTime(start.year, start.month, start.day),
          ),
          end,
        );
        expect(
          AppThemes.freeUntil(
            theme,
            now: DateTime(end.year, end.month, end.day + 1),
          ),
          isNull,
        );
        expect(
          AppThemes.isUnlocked(
            theme,
            0,
            now: DateTime(start.year, start.month, start.day, 23, 59, 59),
          ),
          isTrue,
        );
        expect(
          AppThemes.isUnlocked(
            theme,
            0,
            now: DateTime(end.year, end.month, end.day, 23, 59, 59),
          ),
          isTrue,
        );
        expect(
          AppThemes.isUnlocked(
            theme,
            0,
            now: DateTime(start.year, start.month, start.day - 1, 23, 59, 59),
          ),
          isFalse,
        );
        expect(
          AppThemes.isUnlocked(
            theme,
            0,
            now: DateTime(end.year, end.month, end.day + 1),
          ),
          isFalse,
        );
      }
    });

    test('expired movie release selection falls back safely', () async {
      SharedPreferences.setMockInitialValues({
        'selected_app_theme': AppThemeType.king.name,
      });
      expect(
        await ThemeService.loadAvailableTheme(0, now: DateTime(2027, 1, 1)),
        AppThemeType.light,
      );

      SharedPreferences.setMockInitialValues({
        'selected_app_theme': AppThemeType.king.name,
        'previous_app_theme_v1': AppThemeType.ocean.name,
      });
      expect(
        await ThemeService.loadAvailableTheme(50000, now: DateTime(2027, 1, 1)),
        AppThemeType.ocean,
      );
    });

    test('Avengers Doomsday is visible only December 16 through 31, 2026', () {
      final theme = AppThemes.getTheme(AppThemeType.avengersDoomsday);
      expect(theme.category, ThemeCategory.special);
      expect(theme.requiredPoints, 0);
      expect(theme.name, 'Avengers Doomsday');

      expect(
        AppThemes.isUnlocked(theme, 0, now: DateTime(2026, 12, 15, 23, 59, 59)),
        isFalse,
      );
      expect(
        AppThemes.isUnlocked(theme, 0, now: DateTime(2026, 12, 16)),
        isTrue,
      );
      expect(
        AppThemes.isUnlocked(theme, 0, now: DateTime(2026, 12, 31, 23, 59, 59)),
        isTrue,
      );
      expect(
        AppThemes.isUnlocked(theme, 0, now: DateTime(2027, 12, 16)),
        isFalse,
      );
    });

    test('expired Avengers Doomsday selection falls back safely', () async {
      SharedPreferences.setMockInitialValues({
        'selected_app_theme': AppThemeType.avengersDoomsday.name,
      });
      expect(
        await ThemeService.loadAvailableTheme(0, now: DateTime(2026, 12, 15)),
        AppThemeType.light,
      );

      SharedPreferences.setMockInitialValues({
        'selected_app_theme': AppThemeType.avengersDoomsday.name,
        'previous_app_theme_v1': AppThemeType.ocean.name,
      });
      expect(
        await ThemeService.loadAvailableTheme(50000, now: DateTime(2027, 1, 1)),
        AppThemeType.ocean,
      );

      SharedPreferences.setMockInitialValues({
        'selected_app_theme': AppThemeType.avengersDoomsday.name,
      });
      final provider = ThemeProvider();
      await provider.loadTheme(totalPoints: 0, now: DateTime(2027, 1, 1));
      expect(provider.selectedTheme, AppThemeType.light);
      provider.dispose();
    });

    test(
      'saved Barbee and Valentine selections survive availability changes',
      () async {
        for (final type in [AppThemeType.barbee, AppThemeType.valentineDay]) {
          SharedPreferences.setMockInitialValues({
            'selected_app_theme': type.name,
          });
          expect(
            await ThemeService.loadAvailableTheme(
              0,
              now: DateTime(2026, 11, 13),
            ),
            type,
          );
        }
      },
    );

    test(
      'a seasonal selection is unavailable outside its free window',
      () async {
        SharedPreferences.setMockInitialValues({});
        final provider = ThemeProvider();
        expect(
          await provider.setTheme(
            theme: AppThemeType.dqSpecial,
            totalPoints: 0,
            now: DateTime(2026, 3, 8),
          ),
          isTrue,
        );

        await provider.loadTheme(totalPoints: 0, now: DateTime(2026, 3, 16));
        expect(provider.selectedTheme, AppThemeType.light);

        await provider.loadTheme(totalPoints: 0, now: DateTime(2027, 3, 8));
        expect(provider.selectedTheme, AppThemeType.dqSpecial);
        provider.dispose();
      },
    );
  });
}
