import 'package:flutter/material.dart';
import '../../l10n/app_localizations.dart';
import '../../services/point_service.dart';

class QuizHeader extends StatelessWidget {
  final int timeLeft;
  final bool timerEnabled;
  final int points;
  final int currentQuestion;
  final int totalQuestions;

  const QuizHeader({
    super.key,
    required this.timeLeft,
    this.timerEnabled = true,
    required this.points,
    required this.currentQuestion,
    required this.totalQuestions,
  });

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.sizeOf(context).width < 400 ||
        MediaQuery.textScalerOf(context).scale(1) > 1.3) {
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        alignment: WrapAlignment.spaceBetween,
        children: [
          _buildTimer(context),
          _buildQuestionCounter(context),
          _buildPoints(context),
        ],
      );
    }
    return Row(
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: _buildTimer(context),
          ),
        ),

        Expanded(flex: 2, child: Center(child: _buildQuestionCounter(context))),

        Expanded(
          child: Align(
            alignment: Alignment.centerRight,
            child: _buildPoints(context),
          ),
        ),
      ],
    );
  }

  Widget _buildTimer(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: Colors.orange.withValues(alpha: 0.25),
            blurRadius: 8,
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.timer_outlined, size: 22),
          const SizedBox(width: 8),
          Text(
            timerEnabled
                ? "${timeLeft}s"
                : AppLocalizations.of(context)!.quizTimerOff,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  Widget _buildQuestionCounter(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.tertiaryContainer,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Text(
        "$currentQuestion / $totalQuestions",
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
      ),
    );
  }

  Widget _buildPoints(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(color: Colors.blue.withValues(alpha: 0.25), blurRadius: 8),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.workspace_premium, size: 22),
          const SizedBox(width: 8),
          Text(
            formatPointValue(points),
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}
