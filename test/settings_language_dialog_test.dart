import 'package:devops_quiz/app_localization_delegates.dart';
import 'package:devops_quiz/font_provider.dart';
import 'package:devops_quiz/l10n/app_localizations.dart';
import 'package:devops_quiz/language_provider.dart';
import 'package:devops_quiz/screens/settings_screen.dart';
import 'package:devops_quiz/theme_provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:devops_quiz/services/entitlement_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();
  setUpAll(() async {
    await Firebase.initializeApp();
  });
  setUp(() {
    SharedPreferences.setMockInitialValues({'user_login_type': 'guest'});
  });

  testWidgets('language dialog selects one language and closes', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(430, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => FontProvider()),
          ChangeNotifierProvider(create: (_) => ThemeProvider()),
          ChangeNotifierProvider(create: (_) => LanguageProvider()),
        ],
        child: const MaterialApp(
          locale: Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: appLocalizationDelegates,
          home: SettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Language'));
    await tester.pumpAndSettle();
    expect(find.text('Select Language'), findsOneWidget);
    expect(find.byType(RadioListTile<String>), findsWidgets);
    expect(
      tester
          .widget<RadioGroup<String>>(find.byType(RadioGroup<String>))
          .groupValue,
      'en',
    );

    final hindi = find.text('हिन्दी');
    await tester.scrollUntilVisible(
      hindi,
      120,
      scrollable: find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.tap(hindi);
    await tester.pumpAndSettle();

    expect(find.text('Select Language'), findsNothing);
    final language = Provider.of<LanguageProvider>(
      tester.element(find.byType(SettingsScreen)),
      listen: false,
    );
    expect(language.locale.languageCode, 'hi');
  });

  test('coupon entitlements persist and scope only their unlock', () async {
    SharedPreferences.setMockInitialValues({
      'coupon_entitlements_v1': ['all_themes'],
      'coupon_redeemed_v1': ['redeemed-theme'],
    });
    await EntitlementService.load();

    expect(EntitlementService.allThemesUnlocked, isTrue);
    expect(EntitlementService.allQuizzesUnlocked, isFalse);
    expect(EntitlementService.allCertificatesUnlocked, isFalse);
    expect(EntitlementService.allAchievementsUnlocked, isFalse);
    expect(EntitlementService.allGameLevelsUnlocked, isFalse);
  });

  test(
    'master entitlement unlocks every scope and invalid attempts throttle',
    () async {
      SharedPreferences.setMockInitialValues({
        'coupon_entitlements_v1': ['master'],
        'coupon_redeemed_v1': ['master'],
      });
      await EntitlementService.load();

      expect(EntitlementService.masterUnlocked, isTrue);
      expect(EntitlementService.allThemesUnlocked, isTrue);
      expect(EntitlementService.allQuizzesUnlocked, isTrue);
      expect(EntitlementService.allCertificatesUnlocked, isTrue);
      expect(EntitlementService.allAchievementsUnlocked, isTrue);
      expect(EntitlementService.allGameLevelsUnlocked, isTrue);

      SharedPreferences.setMockInitialValues({});
      await EntitlementService.load();
      final invalid = await EntitlementService.redeem('NOT-A-REAL-CODE');
      expect(invalid, CouponRedeemResult.invalid);
      final repeated = await EntitlementService.redeem('ANOTHER-BAD-CODE');
      expect(repeated, CouponRedeemResult.throttled);
    },
  );
}
