import 'package:flutter/material.dart';
import 'quiz_screen.dart';
import '../services/challenge_service.dart';
import '../services/question_service.dart';
import '../widgets/challenge_card.dart';
import '../l10n/app_localizations.dart';

class ChallengeScreen extends StatelessWidget {
  const ChallengeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final challenges = ChallengeService.getChallenges();

    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text('🏆 ${l10n.challengeMode}')),
      body: ListView.builder(
        itemCount: challenges.length,
        itemBuilder: (context, index) {
          final challenge = challenges[index];

          return ChallengeCard(
            challenge: challenge,
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => QuizScreen(
                    category: challenge.id == 'ironman'
                        ? QuestionService.ironmanQuizCategory
                        : "DevOps",
                    setNumber: 1,
                    challenge: challenge,
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
