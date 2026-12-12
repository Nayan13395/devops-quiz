import 'package:devops_quiz/models/question.dart';
import 'package:devops_quiz/widgets/category_button.dart';
import 'package:devops_quiz/widgets/quiz/option_button.dart';
import 'package:devops_quiz/widgets/quiz/question_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(
  Widget child, {
  Size size = const Size(390, 844),
  double textScale = 1,
  TextDirection textDirection = TextDirection.ltr,
}) {
  return MaterialApp(
    builder: (context, page) => MediaQuery(
      data: MediaQueryData(
        size: size,
        textScaler: TextScaler.linear(textScale),
      ),
      child: Directionality(textDirection: textDirection, child: page!),
    ),
    home: Scaffold(
      body: SizedBox(width: size.width, child: child),
    ),
  );
}

void main() {
  testWidgets('compact category button keeps a tappable full label in RTL', (
    tester,
  ) async {
    var tapped = false;
    await tester.pumpWidget(
      _host(
        SizedBox(
          width: 180,
          height: 132,
          child: CategoryButton(
            title: 'A long localized category name',
            onTap: () => tapped = true,
          ),
        ),
        textScale: 2,
        textDirection: TextDirection.rtl,
      ),
    );

    await tester.tap(find.text('A long localized category name'));
    await tester.pump();
    expect(tapped, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('long question and option wrap at narrow width and large text', (
    tester,
  ) async {
    final question = Question(
      category: 'Linux',
      set: 1,
      question:
          'A deliberately long localized question about command-line behavior '
          'that must remain readable on a narrow screen, including detailed '
          'conditions, command arguments, and explanations that should wrap '
          'without hiding the available answer options.',
      options: const [
        'A deliberately long answer option that wraps instead of clipping',
        'Another answer',
      ],
      answer:
          'A deliberately long answer option that wraps instead of clipping',
    );

    await tester.pumpWidget(
      _host(
        SingleChildScrollView(
          child: Column(
            children: [
              QuestionCard(
                question: question,
                currentQuestion: 1,
                totalQuestions: 1,
                category: 'Linux',
                isChallenge: false,
              ),
              OptionButton(
                text: question.options.first,
                backgroundColor: Colors.blueGrey.shade50,
                isLocked: false,
                isCorrectAnswer: false,
                isSelectedAnswer: false,
                onPressed: () {},
              ),
              OptionButton(
                text: question.options.last,
                backgroundColor: Colors.blueGrey.shade50,
                isLocked: false,
                isCorrectAnswer: false,
                isSelectedAnswer: false,
                onPressed: () {},
              ),
            ],
          ),
        ),
        size: const Size(320, 700),
        textScale: 2,
      ),
    );

    expect(find.text(question.question), findsOneWidget);
    expect(find.text(question.options.first), findsOneWidget);
    expect(
      tester.widget<Text>(find.text(question.question)).style!.fontSize,
      lessThan(20),
    );
    expect(
      tester.widget<Text>(find.text(question.options.first)).style!.fontSize,
      lessThan(16),
    );
    expect(tester.takeException(), isNull);
  });
}
