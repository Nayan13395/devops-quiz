import 'package:devops_quiz/l10n/app_localizations.dart';
import 'package:devops_quiz/models/question.dart';
import 'package:devops_quiz/services/report_question_service.dart';
import 'package:devops_quiz/widgets/report_question_button.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('report button offers an unsent email draft when reporting is not configured', (tester) async {
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: Scaffold(body: ReportQuestionButton(
        category: 'Docker',
        question: Question(id: 'Docker:1:1', category: 'Docker', set: 1,
            question: 'Question?', options: ['A', 'B'], answer: 'A'),
      )),
    ));
    final labels = AppLocalizations.of(tester.element(find.byType(ReportQuestionButton)))!;
    await tester.tap(find.text(labels.reportQuestion));
    await tester.pumpAndSettle();
    await tester.tap(find.text(labels.reportUnclearQuestion));
    await tester.pumpAndSettle();
    expect(find.text('Open email draft'), findsOneWidget);
    expect(find.text('Copy report'), findsNothing);
    expect(find.textContaining('Automatic submission was not confirmed'), findsNothing);
    expect(find.textContaining('Docker:1:1'), findsOneWidget);
    expect(find.text(labels.reportQuestionSubmitted), findsNothing);
  }, skip: const String.fromEnvironment('QUESTION_REPORT_URL').isNotEmpty);

  test('submit follows the Apps Script receipt and rejects unsuccessful receipts', () async {
    var accepted = true;
    final service = ReportQuestionService(endpoint: 'https://script.google.com/macros/s/test/exec', client: MockClient((request) async {
      if (request.method == 'POST') {
        expect(request.body, contains('Docker:3:7'));
        return http.Response('', 302, headers: {'location': 'https://script.googleusercontent.com/macros/echo'});
      }
      return http.Response('{"accepted":$accepted}', 200);
    }));
    final payload = service.buildPayload(questionId: 'Docker:3:7', questionText: 'Question?', category: 'Docker', locale: const Locale('en'), reportCategory: 'other');
    expect(await service.submit(payload), isTrue);
    accepted = false;
    await expectLater(service.submit(payload), throwsStateError);
  });
  test('email draft preserves report text without treating it as mail headers', () {
    const report = ReportQuestionPayload(questionId: 'Linux:1:3', questionText: 'A & B? #3 + 5', category: 'Linux', language: 'en', reportCategory: 'other');
    expect(report.emailDraft.path, 'devopsquizs@gmail.com');
    expect(report.emailDraft.queryParameters, {'subject': report.subject, 'body': report.body});
  });
  test('report payload carries question identity category and language', () {
    final payload = ReportQuestionService().buildPayload(
      questionId: 'Docker:3:7',
      questionText: 'Which command builds an image?',
      category: 'Docker',
      locale: const Locale('hi'),
      reportCategory: 'incorrect_options',
    );

    expect(payload.questionId, 'Docker:3:7');
    expect(payload.questionText, 'Which command builds an image?');
    expect(payload.category, 'Docker');
    expect(payload.language, 'hi');
    expect(payload.reportCategory, 'incorrect_options');
  });

  test('report payload rejects missing identity and invalid metadata', () {
    expect(
      () => ReportQuestionService().buildPayload(
        questionId: null,
        questionText: 'Question',
        category: 'Docker',
        locale: const Locale('en'),
        reportCategory: 'other',
      ),
      throwsArgumentError,
    );

    expect(
      () => ReportQuestionService().buildPayload(
        questionId: 'Docker:1:1',
        questionText: 'Question',
        category: 'Docker',
        locale: const Locale('en'),
        reportCategory: 'invalid',
      ),
      throwsArgumentError,
    );
  });
}
