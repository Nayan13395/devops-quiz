import 'package:flutter/material.dart';

import '../../models/challenge.dart';
import '../../models/question.dart';

class QuestionCard extends StatelessWidget {
  final Question question;
  final int currentQuestion;
  final int totalQuestions;
  final String category;
  final bool isChallenge;
  final Challenge? challenge;

  const QuestionCard({
    super.key,
    required this.question,
    required this.currentQuestion,
    required this.totalQuestions,
    required this.category,
    required this.isChallenge,
    this.challenge,
  });

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final horizontalPadding = screenWidth < 400 ? 16.0 : 22.0;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: horizontalPadding,
        vertical: 22,
      ),
      decoration: BoxDecoration(
        // Uses the currently selected theme.
        color: colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(20),

        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.45),
        ),

        boxShadow: [
          BoxShadow(
            blurRadius: 10,
            offset: const Offset(0, 3),
            color: colorScheme.shadow.withValues(alpha: 0.10),
          ),
        ],
      ),
      child: _buildQuestion(context),
    );
  }

  // =========================================================
  // QUESTION
  // =========================================================

  Widget _buildQuestion(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    final ColorScheme colorScheme = theme.colorScheme;
    final length =
        question.question.length +
        ((category == 'DevOps' || category == 'DailyQuiz')
            ? question.category.length + 5
            : 0);
    final fontSize = length > 200
        ? 16.0
        : length > 120
        ? 18.0
        : 20.0;

    final TextStyle questionStyle =
        theme.textTheme.titleLarge?.copyWith(
          fontSize: fontSize,
          fontWeight: FontWeight.bold,

          // IMPORTANT:
          // Automatically adapts to every theme.
          color: colorScheme.onSurface,

          height: 1.35,
        ) ??
        TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.bold,
          color: colorScheme.onSurface,
          height: 1.35,
        );

    // =======================================================
    // DEVOPS / DAILY QUIZ
    // =======================================================

    if (category == 'DevOps' || category == 'DailyQuiz') {
      return RichText(
        textScaler: MediaQuery.textScalerOf(context),
        textAlign: TextAlign.start,
        textDirection: Directionality.of(context),
        text: TextSpan(
          style: questionStyle,
          children: [
            // ===============================================
            // CATEGORY PREFIX
            // ===============================================
            TextSpan(
              text: 'In ${question.category}, ',
              style: questionStyle.copyWith(
                color: colorScheme.primary,
                fontWeight: FontWeight.bold,
              ),
            ),

            // ===============================================
            // QUESTION
            // ===============================================
            TextSpan(
              text: question.question,
              style: questionStyle.copyWith(color: colorScheme.onSurface),
            ),
          ],
        ),
      );
    }

    // =======================================================
    // NORMAL CATEGORY QUESTION
    // =======================================================

    return Text(
      question.question,
      textAlign: TextAlign.start,
      textDirection: Directionality.of(context),
      style: questionStyle,
    );
  }
}
