import 'package:flutter/material.dart';
import '../../l10n/app_localizations.dart';

class NavigationButtons extends StatelessWidget {
  final bool canGoBack;
  final bool isLastQuestion;
  final VoidCallback onBack;
  final VoidCallback onNext;

  const NavigationButtons({
    super.key,
    required this.canGoBack,
    required this.isLastQuestion,
    required this.onBack,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Row(
      children: [
        Expanded(
          child: ElevatedButton.icon(
            onPressed: canGoBack ? onBack : null,
            icon: const Icon(Icons.arrow_back),
            label: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                l10n.back,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(double.infinity, 55),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
              ),
            ),
          ),
        ),

        const SizedBox(width: 15),

        Expanded(
          child: ElevatedButton.icon(
            onPressed: onNext,
            icon: Icon(
              isLastQuestion ? Icons.check_circle : Icons.arrow_forward,
            ),
            label: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                isLastQuestion ? l10n.submit : l10n.next,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(double.infinity, 55),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
