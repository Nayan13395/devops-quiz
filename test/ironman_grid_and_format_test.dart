import 'package:devops_quiz/l10n/achievement_localizations.dart';
import 'package:devops_quiz/l10n/app_localizations.dart';
import 'package:devops_quiz/models/question.dart';
import 'package:devops_quiz/screens/achievement_screen.dart';
import 'package:devops_quiz/screens/category_screen.dart';
import 'package:devops_quiz/screens/challenge_screen.dart';
import 'package:devops_quiz/screens/cloud_screen.dart';
import 'package:devops_quiz/screens/games_screen.dart';
import 'package:devops_quiz/screens/instruction_screen.dart';
import 'package:devops_quiz/screens/scripting_screen.dart';
import 'package:devops_quiz/services/achievement_service.dart';
import 'package:devops_quiz/services/certificate_service.dart';
import 'package:devops_quiz/services/challenge_service.dart';
import 'package:devops_quiz/services/entitlement_service.dart';
import 'package:devops_quiz/services/point_service.dart';
import 'package:devops_quiz/services/question_service.dart';
import 'package:devops_quiz/widgets/quiz/navigation_buttons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('formatPointValue uses Indian-style comma grouping', () {
    expect(formatPointValue(0), '0');
    expect(formatPointValue(999), '999');
    expect(formatPointValue(1000), '1,000');
    expect(formatPointValue(121953), '1,21,953');
    expect(formatPointValue(500000), '5,00,000');
    expect(formatPointValue(1000000), '10,00,000');
  });

  test('QuestionService.buildIronmanQuiz picks 5 questions per category', () {
    final pool = <Question>[];
    for (final category in QuestionService.categories) {
      for (int i = 0; i < 10; i++) {
        pool.add(
          Question(
            id: '$category:1:$i',
            category: category,
            set: 1,
            question: '$category Question $i',
            options: const ['A', 'B', 'C', 'D'],
            answer: 'A',
          ),
        );
      }
    }

    final picked = QuestionService.buildIronmanQuiz(pool);
    expect(picked.length, QuestionService.categories.length * 5);

    final counts = <String, int>{};
    for (final q in picked) {
      counts[q.category] = (counts[q.category] ?? 0) + 1;
    }
    for (final category in QuestionService.categories) {
      expect(counts[category], 5);
    }
  });

  test('Ironman perfect completion awards coupon, achievement, and certificate',
      () async {
    SharedPreferences.setMockInitialValues({});
    await EntitlementService.load();

    final ironman = ChallengeService.getChallenges()
        .firstWhere((c) => c.id == 'ironman');
    expect(ironman.questionCount, 105);

    // Partial score does not award Ironman certificate or achievement.
    expect(
      await CertificateService.recordIronmanCertificate(
        score: 104,
        totalQuestions: 105,
      ),
      isNull,
    );
    final partialAchievements = await AchievementService.checkAchievements(
      score: 104,
      totalQuestions: 105,
      ironmanPerfect: false,
    );
    expect(
      partialAchievements.any((a) => a.id == 'ironman_champion'),
      isFalse,
    );

    // Perfect score awards all three.
    final cert = await CertificateService.recordIronmanCertificate(
      score: 105,
      totalQuestions: 105,
    );
    expect(cert, isNotNull);
    expect(cert!.category, CertificateService.ironmanCategory);

    final perfectAchievements = await AchievementService.checkAchievements(
      score: 105,
      totalQuestions: 105,
      ironmanPerfect: true,
    );
    expect(
      perfectAchievements.any((a) => a.id == 'ironman_champion'),
      isTrue,
    );

    expect(
      await EntitlementService.redeem(EntitlementService.ironmanRewardCode),
      CouponRedeemResult.success,
    );
    expect(EntitlementService.ironmanChampionUnlocked, isTrue);
    expect(EntitlementService.allThemesUnlocked, isTrue);
  });

  testWidgets('InstructionScreen header and NavigationButtons are localized',
      (tester) async {
    final mr = lookupAppLocalizations(const Locale('mr'));
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('mr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const InstructionScreen(category: 'Docker', setNumber: 2),
      ),
    );
    await tester.pump();
    expect(find.text('Docker - ${mr.set} 2'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('mr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: NavigationButtons(
            canGoBack: true,
            isLastQuestion: false,
            onBack: () {},
            onNext: () {},
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text(mr.back), findsOneWidget);
    expect(find.text(mr.next), findsOneWidget);
  });

  testWidgets('Grid view toggle buttons appear and switch layouts',
      (tester) async {
    SharedPreferences.setMockInitialValues({'app_tour_completed_v1': true});

    for (final (widget, key) in [
      (const CloudScreen(), const ValueKey('cloud-view-toggle')),
      (const ScriptingScreen(), const ValueKey('scripting-view-toggle')),
      (const GamesScreen(), const ValueKey('games-view-toggle')),
      (const AchievementScreen(), const ValueKey('achievements-view-toggle')),
      (const CategoryScreen(), const ValueKey('category-view-toggle')),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: widget,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byKey(key), findsOneWidget);
      await tester.tap(find.byKey(key));
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('ChallengeScreen shows localized Ironman Challenge',
      (tester) async {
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
    await tester.scrollUntilVisible(
      find.text(mr.challengeIronmanTitle),
      200,
    );
    expect(find.text(mr.challengeIronmanTitle), findsOneWidget);
    expect(find.text(mr.challengeIronmanDesc), findsOneWidget);
  });

  test('New localization keys are translated across all locales', () {
    final en = lookupAppLocalizations(const Locale('en'));
    for (final locale in AppLocalizations.supportedLocales) {
      if (locale.languageCode == 'en') continue;
      final l10n = lookupAppLocalizations(locale);
      expect(
        l10n.challengeIronmanTitle,
        isNot(en.challengeIronmanTitle),
        reason: '$locale challengeIronmanTitle',
      );
      expect(
        l10n.achLocIronmanTitle,
        isNot(en.achLocIronmanTitle),
        reason: '$locale achLocIronmanTitle',
      );
      expect(
        l10n.switchToGridView,
        isNot(en.switchToGridView),
        reason: '$locale switchToGridView',
      );
      expect(
        l10n.reportEmailDialogTitle,
        isNot(en.reportEmailDialogTitle),
        reason: '$locale reportEmailDialogTitle',
      );
    }
    expect(achievementText, isNotNull);
  });
}
