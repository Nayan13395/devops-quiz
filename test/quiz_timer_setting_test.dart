import 'package:devops_quiz/services/entitlement_service.dart';
import 'package:devops_quiz/services/quiz_timer_service.dart';
import 'package:devops_quiz/models/challenge.dart';
import 'package:devops_quiz/app_localization_delegates.dart';
import 'package:devops_quiz/l10n/app_localizations.dart';
import 'package:devops_quiz/screens/quiz_screen.dart';
import 'package:devops_quiz/widgets/quiz/quiz_header.dart';
import 'package:devops_quiz/widgets/quiz/question_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _openQuiz(
  WidgetTester tester,
  int seconds, {
  bool speed = false,
  double textScale = 1,
}) async {
  rootBundle.clear();
  SharedPreferences.setMockInitialValues({
    QuizTimerService.preferenceKey: seconds,
    if (seconds == 0) 'coupon_entitlements_v1': ['timer_off'],
    if (seconds > 30) 'coupon_entitlements_v1': ['timer_extended'],
    'game_sound_enabled': false,
    'game_vibration_enabled': false,
  });
  await EntitlementService.load();
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('en'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: appLocalizationDelegates,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: true,
          textScaler: TextScaler.linear(textScale),
        ),
        child: child!,
      ),
      home: QuizScreen(
        category: 'AWS',
        setNumber: 1,
        challenge: Challenge(
          id: speed ? 'speed' : 'timer-test',
          title: 'Timer test',
          description: 'Timer lifecycle test',
          icon: Icons.timer,
          reward: 0,
          questionCount: 2,
        ),
      ),
    ),
  );
  for (
    int attempt = 0;
    attempt < 150 && find.byType(QuizHeader).evaluate().isEmpty;
    attempt++
  ) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
  expect(find.byType(QuizHeader), findsOneWidget);
}

QuizHeader _header(WidgetTester tester) =>
    tester.widget<QuizHeader>(find.byType(QuizHeader));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('quiz timer defaults to 25 seconds', () async {
    expect(await QuizTimerService.getSeconds(), 25);
  });

  testWidgets('Report opens on the left and Save bookmarks on the right', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await _openQuiz(tester, 0);
    final report = find.widgetWithText(TextButton, 'Report');
    final save = find.widgetWithText(TextButton, 'Save');
    await tester.scrollUntilVisible(report, 100, scrollable: find.byType(Scrollable));
    await tester.pumpAndSettle();
    expect(tester.getCenter(report).dy, tester.getCenter(save).dy);
    expect(tester.getTopLeft(save).dx - tester.getTopRight(report).dx, greaterThan(20));
    await tester.tap(report);
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.descendant(of: find.byType(BottomSheet), matching: find.byType(ListTile)), findsNWidgets(4));
    Navigator.of(tester.element(find.byType(BottomSheet))).pop();
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('Remove from saved'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  test('quiz timer locks >30s and Off until unlocked, then persists', () async {
    await EntitlementService.load();
    expect(await QuizTimerService.isChoiceUnlocked(30), isTrue);
    expect(await QuizTimerService.isChoiceUnlocked(45), isFalse);
    expect(await QuizTimerService.isChoiceUnlocked(60), isFalse);
    expect(await QuizTimerService.isChoiceUnlocked(0), isFalse);
    await expectLater(QuizTimerService.setSeconds(45), throwsStateError);
    await expectLater(QuizTimerService.setSeconds(0), throwsStateError);

    // Points unlock 45s (>= 500,000) and 60s (>= 750,000), but never Off.
    expect(
      QuizTimerService.isChoiceUnlockedWith(
        seconds: 45,
        totalPoints: 500000,
        certificateCount: 0,
      ),
      isTrue,
    );
    expect(
      QuizTimerService.isChoiceUnlockedWith(
        seconds: 60,
        totalPoints: 750000,
        certificateCount: 0,
      ),
      isTrue,
    );
    expect(
      QuizTimerService.isChoiceUnlockedWith(
        seconds: 0,
        totalPoints: 10000000,
        certificateCount: 21,
      ),
      isFalse,
    );

    // Certificates unlock 45s (5) and 60s (10).
    expect(
      QuizTimerService.isChoiceUnlockedWith(
        seconds: 45,
        totalPoints: 0,
        certificateCount: 5,
      ),
      isTrue,
    );
    expect(
      QuizTimerService.isChoiceUnlockedWith(
        seconds: 60,
        totalPoints: 0,
        certificateCount: 10,
      ),
      isTrue,
    );

    // Coupon codes unlock extended timers and Off.
    expect(
      await EntitlementService.redeem('DQ-TE-PCSQLK8ZWM'),
      CouponRedeemResult.success,
    );
    await QuizTimerService.setSeconds(45);
    expect(await QuizTimerService.getSeconds(), 45);
    expect(await QuizTimerService.isChoiceUnlocked(0), isFalse);

    expect(
      await EntitlementService.redeem('DQ-TO-XRQ7DY7SFR'),
      CouponRedeemResult.success,
    );
    await QuizTimerService.setSeconds(0);
    expect(await QuizTimerService.getSeconds(), 0);
  });

  test('quiz timer rejects durations outside the bounded choices', () async {
    expect(() => QuizTimerService.setSeconds(7), throwsArgumentError);
  });

  test('invalid persisted quiz timer falls back to 25 seconds', () async {
    SharedPreferences.setMockInitialValues({
      QuizTimerService.preferenceKey: 999,
    });
    expect(await QuizTimerService.getSeconds(), 25);
  });

  testWidgets(
    'disabled countdown never expires and stays off after an answer',
    (tester) async {
      await _openQuiz(tester, 0);
      expect(_header(tester).timerEnabled, isFalse);
      await tester.pump(const Duration(seconds: 60));
      expect(_header(tester).currentQuestion, 1);
      final question = tester
          .widget<QuestionCard>(find.byType(QuestionCard))
          .question;
      await tester.scrollUntilVisible(
        find.text(question.answer),
        120,
        scrollable: find.byType(Scrollable),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(question.answer));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(_header(tester).currentQuestion, 2);
      expect(_header(tester).timerEnabled, isFalse);
      await tester.pump(const Duration(seconds: 60));
      expect(_header(tester).currentQuestion, 2);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'untimed quiz remains usable on a narrow phone with enlarged text',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await _openQuiz(tester, 0, textScale: 2);
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        find.byType(QuestionCard),
        120,
        scrollable: find.byType(Scrollable),
      );
      await tester.pumpAndSettle();
      final question = tester
          .widget<QuestionCard>(find.byType(QuestionCard))
          .question;
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        find.text(question.options.last),
        120,
        scrollable: find.byType(Scrollable),
      );
      await tester.pumpAndSettle();
      expect(find.text(question.options.last).hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'configured duration expires exactly and resets for the next question',
    (tester) async {
      await _openQuiz(tester, 10);
      expect(_header(tester).timeLeft, 10);
      await tester.pump(const Duration(seconds: 9));
      expect(_header(tester).timeLeft, 1);
      await tester.pump(const Duration(seconds: 1));
      expect(_header(tester).timeLeft, 0);
      await tester.pump(const Duration(milliseconds: 400));
      expect(_header(tester).currentQuestion, 2);
      expect(_header(tester).timeLeft, 10);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'countdown pauses, resumes remaining time and stops on disposal',
    (tester) async {
      await _openQuiz(tester, 10);
      await tester.pump(const Duration(seconds: 3));
      expect(_header(tester).timeLeft, 7);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump(const Duration(seconds: 20));
      expect(_header(tester).timeLeft, 7);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump(const Duration(seconds: 2));
      expect(_header(tester).timeLeft, 5);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 20));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('speed challenge remains timed when the normal timer is off', (
    tester,
  ) async {
    await _openQuiz(tester, 0, speed: true);
    expect(_header(tester).timerEnabled, isTrue);
    expect(_header(tester).timeLeft, 60);
    await tester.pump(const Duration(seconds: 1));
    expect(_header(tester).timeLeft, 59);
    await tester.pumpWidget(const SizedBox());
  });
}
