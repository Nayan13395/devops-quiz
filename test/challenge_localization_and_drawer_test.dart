import 'package:devops_quiz/l10n/app_localizations.dart';
import 'package:devops_quiz/screens/challenge_screen.dart';
import 'package:devops_quiz/services/challenge_service.dart';
import 'package:devops_quiz/widgets/app_drawer.dart';
import 'package:devops_quiz/widgets/quiz/challenge_banner.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();
  setUpAll(() async => Firebase.initializeApp());

  testWidgets('AppDrawer shows username without points underneath', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'total_points': 1250});
    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: AppDrawer()),
      ),
    );
    await tester.pumpAndSettle();

    final l10n = AppLocalizations.of(tester.element(find.byType(AppDrawer)))!;
    expect(find.text(l10n.accountWelcomeGuest), findsOneWidget);
    expect(find.textContaining('1,250'), findsNothing);
    expect(find.textContaining(l10n.pointsShort), findsNothing);
  });

  testWidgets('AppDrawer localizes guest name in non-English locale', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final mr = lookupAppLocalizations(const Locale('mr'));
    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('mr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: AppDrawer()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(mr.accountWelcomeGuest), findsOneWidget);
    expect(find.text('Guest'), findsNothing);
  });

  testWidgets('ChallengeScreen and ChallengeBanner render localized text', (
    tester,
  ) async {
    final mr = lookupAppLocalizations(const Locale('mr'));
    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('mr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: ChallengeScreen(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('🏆 ${mr.challengeMode}'), findsOneWidget);
    expect(find.text(mr.speedChallenge), findsOneWidget);
    expect(find.text(mr.challengeSpeedDesc), findsOneWidget);
    expect(find.text(mr.challengePerfectTitle), findsOneWidget);
    expect(find.text('Speed Challenge'), findsNothing);
    expect(find.text('Answer 20 questions in 60 seconds.'), findsNothing);

    final speed = ChallengeService.getChallenges().first;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('mr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: ChallengeBanner(challenge: speed)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(mr.speedChallenge), findsOneWidget);
    expect(find.text(mr.challengeSpeedDesc), findsOneWidget);
    expect(find.text('Speed Challenge'), findsNothing);
  });

  test('All challenge descriptions are translated across all locales', () {
    final challenges = ChallengeService.getChallenges();
    final en = lookupAppLocalizations(const Locale('en'));

    for (final locale in AppLocalizations.supportedLocales) {
      if (locale.languageCode == 'en') continue;
      final l10n = lookupAppLocalizations(locale);
      for (final challenge in challenges) {
        expect(
          challenge.localizedTitle(l10n),
          isNotEmpty,
          reason: '$locale title for ${challenge.id}',
        );
        expect(
          challenge.localizedDescription(l10n),
          isNot(challenge.localizedDescription(en)),
          reason: '$locale description for ${challenge.id}',
        );
      }
    }
  });
}
