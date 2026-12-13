import 'package:devops_quiz/l10n/app_localizations.dart';
import 'package:devops_quiz/models/app_theme.dart';
import 'package:devops_quiz/services/entitlement_service.dart';
import 'package:devops_quiz/services/unlock_notice_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('master coupon produces only a single unlock notice', () async {
    SharedPreferences.setMockInitialValues({});
    await EntitlementService.load();
    await UnlockNoticeService.initialize(now: DateTime(2026, 12, 13));

    expect(
      await EntitlementService.redeem('DQ-05122025'),
      CouponRedeemResult.success,
    );
    expect(EntitlementService.extendedTimerUnlocked, isTrue);
    expect(EntitlementService.timerOffUnlocked, isTrue);

    final pending = await UnlockNoticeService.pending(
      now: DateTime(2026, 12, 13),
    );
    expect(pending.length, 1);
    expect(pending.single.isMaster, isTrue);
    expect(pending.single.id, 'master');

    await UnlockNoticeService.acknowledge(pending.single);
    expect(
      await UnlockNoticeService.pending(now: DateTime(2026, 12, 13)),
      isEmpty,
    );
  });

  test('master popup and timer lock messages are translated in all locales', () {
    final en = lookupAppLocalizations(const Locale('en'));
    for (final locale in AppLocalizations.supportedLocales) {
      if (locale.languageCode == 'en') continue;
      final l10n = lookupAppLocalizations(locale);
      expect(
        l10n.masterUnlockedTitle,
        isNot(en.masterUnlockedTitle),
        reason: '$locale masterUnlockedTitle',
      );
      expect(
        l10n.masterUnlockedMessage,
        isNot(en.masterUnlockedMessage),
        reason: '$locale masterUnlockedMessage',
      );
      expect(
        l10n.quizTimerUnlockOff,
        isNot(en.quizTimerUnlockOff),
        reason: '$locale quizTimerUnlockOff',
      );
    }
  });

  test('skyOrange and all combination themes expose vertical gradients', () {
    final skyOrange = AppThemes.getTheme(AppThemeType.skyOrange);
    expect(skyOrange.isCombinationTheme, isTrue);
    expect(skyOrange.primaryColor, const Color(0xFF2196F3));
    expect(skyOrange.secondaryColor, const Color(0xFFFF6D00));

    final gradient = AppThemes.backgroundGradient(skyOrange);
    expect(gradient, isNotNull);
    expect(gradient!.begin, Alignment.topCenter);
    expect(gradient.end, Alignment.bottomCenter);
    expect(gradient.colors, const [Color(0xFF2196F3), Color(0xFFFF6D00)]);

    for (final theme in AppThemes.all.where((t) => t.isCombinationTheme)) {
      final g = AppThemes.backgroundGradient(theme);
      expect(g, isNotNull, reason: theme.name);
      expect(g!.colors.length, greaterThanOrEqualTo(2), reason: theme.name);
    }
  });
}
