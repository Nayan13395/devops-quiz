import 'package:devops_quiz/app_localization_delegates.dart';
import 'package:devops_quiz/l10n/app_localizations.dart';
import 'package:devops_quiz/models/challenge.dart';
import 'package:devops_quiz/screens/quiz_screen.dart';
import 'package:devops_quiz/widgets/quiz/option_button.dart';
import 'package:devops_quiz/widgets/quiz/question_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _waitForOptions(WidgetTester tester) async {
  for (
    int attempt = 0;
    attempt < 150 && find.byType(OptionButton).evaluate().isEmpty;
    attempt++
  ) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
  expect(find.byType(OptionButton), findsWidgets);
}

Widget _host({
  required bool reduceMotion,
  required bool isLocked,
  required bool isCorrectAnswer,
  required bool isSelectedAnswer,
  required VoidCallback onPressed,
  String text = 'Answer option',
  TextDirection textDirection = TextDirection.ltr,
}) {
  return MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(
        size: const Size(300, 700),
        disableAnimations: reduceMotion,
      ),
      child: Directionality(
        textDirection: textDirection,
        child: Scaffold(
          body: Center(
            child: OptionButton(
              text: text,
              backgroundColor: Colors.blueGrey.shade50,
              isLocked: isLocked,
              isCorrectAnswer: isCorrectAnswer,
              isSelectedAnswer: isSelectedAnswer,
              onPressed: onPressed,
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({'game_sound_enabled': false});
  });

  testWidgets('correct selected answer animates and disposes cleanly', (
    tester,
  ) async {
    bool locked = false;
    bool selected = false;
    bool correct = false;

    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            body: OptionButton(
              text: 'Correct answer',
              backgroundColor: Colors.blueGrey.shade50,
              isLocked: locked,
              isCorrectAnswer: correct,
              isSelectedAnswer: selected,
              onPressed: () => setState(() {
                locked = true;
                selected = true;
                correct = true;
              }),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Correct answer'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    final Opacity checkOpacity = tester.widget<Opacity>(
      find.byKey(const ValueKey<String>('success-check-opacity')),
    );
    expect(checkOpacity.opacity, greaterThan(0));
    expect(checkOpacity.opacity, lessThan(1));
    expect(
      find.byKey(const ValueKey<String>('answer-confetti')),
      findsOneWidget,
    );

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('reduced motion shows a static check in narrow RTL layout', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        reduceMotion: true,
        isLocked: true,
        isCorrectAnswer: true,
        isSelectedAnswer: true,
        text: 'A long answer that wraps on a narrow screen',
        textDirection: TextDirection.rtl,
        onPressed: () {},
      ),
    );

    expect(find.byIcon(Icons.check_circle), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('answer-confetti')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('locked options do not invoke their answer callback', (
    tester,
  ) async {
    int presses = 0;
    await tester.pumpWidget(
      _host(
        reduceMotion: false,
        isLocked: true,
        isCorrectAnswer: false,
        isSelectedAnswer: false,
        onPressed: () => presses++,
      ),
    );

    await tester.tap(find.text('Answer option'));
    await tester.pump();

    expect(presses, 0);
  });

  testWidgets('correct answer scores once, locks options, and advances', (
    tester,
  ) async {
    rootBundle.clear();
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: appLocalizationDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: QuizScreen(
          category: 'AWS',
          setNumber: 1,
          challenge: const Challenge(
            id: 'feedback-test',
            title: 'Feedback test',
            description: 'Answer feedback test',
            icon: Icons.quiz,
            reward: 0,
            questionCount: 2,
          ),
        ),
      ),
    );
    await _waitForOptions(tester);

    final QuestionCard card = tester.widget<QuestionCard>(
      find.byType(QuestionCard),
    );
    final String correctAnswer = card.question.answer;
    await tester.scrollUntilVisible(
      find.text(correctAnswer),
      100,
      scrollable: find.byType(Scrollable),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text(correctAnswer));
    await tester.pump();

    expect(find.text('10'), findsOneWidget);
    final otherOption = tester
        .widgetList<OptionButton>(find.byType(OptionButton))
        .firstWhere((option) => option.text != correctAnswer);
    otherOption.onPressed();
    await tester.pump();
    expect(find.text('10'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('1 / 2'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 900));
    expect(find.text('2 / 2'), findsOneWidget);
    expect(find.text('10'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });
}
