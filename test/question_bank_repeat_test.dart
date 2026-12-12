import 'package:devops_quiz/services/question_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('DevOps pool excludes scripting categories', () async {
    final service = QuestionService();

    for (final language in ['en', 'hi']) {
      final questions = await service.loadQuestions(Locale(language), 'DevOps');

      expect(
        questions.any(
          (question) =>
              QuestionService.scriptingCategories.contains(question.category),
        ),
        isFalse,
        reason: '$language DevOps pool contains a scripting category',
      );

      expect(
        questions.any(
          (question) => question.question.contains(
            'Which function returns the type of a reference',
          ),
        ),
        isFalse,
        reason: '$language DevOps pool contains the Perl reference question',
      );
    }
  });

  test(
    'Perl remains in Scripting and retains the reference question',
    () async {
      final service = QuestionService();

      for (final language in ['en', 'hi']) {
        final perl = await service.loadQuestions(Locale(language), 'Perl');

        expect(perl, hasLength(125), reason: '$language/Perl');
        expect(
          perl.any(
            (question) =>
                question.category == 'Perl' &&
                question.options.contains(question.answer),
          ),
          isTrue,
          reason: '$language/Perl category and answer alignment',
        );
      }

      final englishPerl = await service.loadQuestions(
        const Locale('en'),
        'Perl',
      );
      final referenceQuestion = englishPerl.singleWhere(
        (question) =>
            question.question ==
            'Which function returns the type of a reference?',
      );
      expect(referenceQuestion.answer, 'ref');
      expect(referenceQuestion.options, contains('ref'));
    },
  );

  test(
    'affected category banks contain no repeated questions across sets',
    () async {
      final service = QuestionService();
      const categories = [
        'Ansible',
        'Docker',
        'Git',
        'Jenkins',
        'Kubernetes',
        'Linux',
        'Networking',
        'Terraform',
      ];

      for (final language in ['en', 'hi', 'mr']) {
        for (final category in categories) {
          final questions = await service.loadQuestions(
            Locale(language),
            category,
          );
          final normalized = questions
              .map(
                (question) => question.question
                    .trim()
                    .replaceAll(RegExp(r'\s+'), ' ')
                    .toLowerCase(),
              )
              .toSet();

          expect(questions, hasLength(125), reason: '$language/$category');
          expect(normalized, hasLength(125), reason: '$language/$category');
        }
      }
    },
  );
}
