import 'package:flutter/material.dart';
import '../l10n/app_localizations.dart';

class Challenge {
  final String id;
  final String title;
  final String description;
  final IconData icon;
  final int reward;
  final int questionCount;
  final int? timeLimit;
  final bool survival;

  const Challenge({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
    required this.reward,
    required this.questionCount,
    this.timeLimit,
    this.survival = false,
  });

  String localizedTitle(AppLocalizations l10n) {
    switch (id) {
      case 'speed':
        return l10n.speedChallenge;
      case 'perfect':
        return l10n.challengePerfectTitle;
      case 'survival':
        return l10n.survivalMode;
      case 'random':
        return l10n.challengeRandomTitle;
      case 'marathon':
        return l10n.challengeMarathonTitle;
      case 'ironman':
        return l10n.challengeIronmanTitle;
      default:
        return title;
    }
  }

  String localizedDescription(AppLocalizations l10n) {
    switch (id) {
      case 'speed':
        return l10n.challengeSpeedDesc;
      case 'perfect':
        return l10n.challengePerfectDesc;
      case 'survival':
        return l10n.challengeSurvivalDesc;
      case 'random':
        return l10n.challengeRandomDesc;
      case 'marathon':
        return l10n.challengeMarathonDesc;
      case 'ironman':
        return l10n.challengeIronmanDesc;
      default:
        return description;
    }
  }
}
