import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../l10n/app_localizations.dart';
import '../models/question.dart';
import '../services/certificate_service.dart';
import '../services/point_service.dart';
import '../services/question_service.dart';
import '../services/quiz_pdf_service.dart';
import '../services/rate_prompt_service.dart';
import '../services/user_profile_service.dart';
import '../widgets/app_drawer.dart';
import 'category_screen.dart';
import 'certificates_screen.dart';
import 'quiz_screen.dart';

class ResultScreen extends StatelessWidget {
  final int score;
  final int totalQuestions;
  final int points;
  final String category;
  final int setNumber;

  final List<Question> questions;
  final Map<int, String> userAnswers;
  final Map<int, List<String>> displayedOptions;
  final Set<int> timedOutQuestions;

  /// Set when this quiz completed the last missing set of a category.
  final CertificateInfo? newCertificate;

  /// Set when completing Ironman Challenge with 100% accuracy.
  final String? earnedCouponCode;

  const ResultScreen({
    super.key,
    required this.score,
    required this.totalQuestions,
    required this.points,
    required this.category,
    required this.setNumber,
    required this.questions,
    required this.userAnswers,
    required this.displayedOptions,
    required this.timedOutQuestions,
    this.newCertificate,
    this.earnedCouponCode,
  });

  // =========================================================
  // USER
  // =========================================================

  bool get _isGoogleUser => UserProfileService.isGoogleUser;

  String get _firstName => UserProfileService.firstName;

  // =========================================================
  // EXPERT TITLE
  // =========================================================

  String getExpertTitle() {
    switch (category) {
      case 'Linux':
        return '🐧 Linux expert';

      case 'Docker':
        return '🐳 Docker expert';

      case 'Kubernetes':
        return '☸️ Kubernetes expert';

      case 'Networking':
        return '🌐 Networking expert';

      case 'Git':
        return '🌿 Git expert';

      case 'Jenkins':
        return '⚙️ Jenkins expert';

      case 'AWS':
        return '☁️ AWS expert';

      case 'Terraform':
        return '🏗️ Terraform expert';

      case 'Ansible':
        return '🤖 Ansible expert';

      default:
        return '🚀 DevOps expert';
    }
  }

  // =========================================================
  // RESULT EMOJI
  // =========================================================

  String _resultEmoji() {
    final percentage = totalQuestions == 0 ? 0 : (score / totalQuestions) * 100;

    if (percentage >= 80) {
      return '🏆';
    }

    if (percentage >= 60) {
      return '🎉';
    }

    if (percentage >= 40) {
      return '👏';
    }

    if (percentage >= 20) {
      return '💪';
    }

    return '📚';
  }

  // =========================================================
  // RESULT TITLE
  // =========================================================

  String _resultTitle(BuildContext context) {
    final percentage = totalQuestions == 0 ? 0 : (score / totalQuestions) * 100;

    String title;

    if (percentage >= 80) {
      title = AppLocalizations.of(context)!.outstanding;
    } else if (percentage >= 60) {
      title = AppLocalizations.of(context)!.greatJob;
    } else if (percentage >= 40) {
      title = AppLocalizations.of(context)!.goodEffort;
    } else if (percentage >= 20) {
      title = AppLocalizations.of(context)!.keepPracticing;
    } else {
      title = AppLocalizations.of(context)!.dontGiveUp;
    }

    // Add the Google user's first name.
    if (_isGoogleUser) {
      return '$title, $_firstName!';
    }

    return title;
  }

  // =========================================================
  // RESULT MESSAGE
  // =========================================================

  String _resultMessage(BuildContext context) {
    final percentage = totalQuestions == 0 ? 0 : (score / totalQuestions) * 100;

    if (percentage >= 80) {
      return AppLocalizations.of(
        context,
      )!.excellentPerformance(getExpertTitle());
    }

    if (percentage >= 60) {
      return AppLocalizations.of(context)!.greatProgress;
    }

    if (percentage >= 40) {
      return AppLocalizations.of(context)!.practiceMore;
    }

    if (percentage >= 20) {
      return AppLocalizations.of(context)!.keepLearning;
    }

    return AppLocalizations.of(context)!.everyExpertStarted;
  }

  // =========================================================
  // SCORECARD MESSAGE
  // =========================================================

  String get _scorecardMessage {
    if (_isGoogleUser) {
      return '$_firstName, your scorecard is ready!';
    }

    return 'Your scorecard is ready!';
  }

  // =========================================================
  // PDF
  // =========================================================

  Future<void> _downloadPdf(BuildContext context) async {
    try {
      final savedPath = await QuizPdfService.generateQuizReport(
        questions: questions,
        userAnswers: userAnswers,
        displayedOptions: displayedOptions,
        timedOutQuestions: timedOutQuestions,
        score: score,
        points: points,
        category: category,
        setNumber: setNumber,
      );
      if (savedPath == null || !context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('PDF downloaded successfully.')),
      );
    } catch (e) {
      if (!context.mounted) {
        return;
      }

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Unable to generate PDF: $e')));
    }
  }

  // =========================================================
  // RESTART
  // =========================================================

  void _restartQuiz(BuildContext context) {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => QuizScreen(category: category, setNumber: setNumber),
      ),
    );
  }

  // =========================================================
  // BACK TO CATEGORIES
  // =========================================================

  void _backToCategories(BuildContext context) {
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const CategoryScreen()),
      (route) => false,
    );
  }

  // =========================================================
  // BUILD
  // =========================================================

  @override
  Widget build(BuildContext context) {
    final double percentage = totalQuestions == 0
        ? 0
        : (score / totalQuestions) * 100;

    final int earnedPoints = score * 10;

    int bonus = 0;

    if (category == 'DailyQuiz') {
      bonus = score == totalQuestions ? 500 : earnedPoints;
    }

    final ColorScheme colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      drawer: const AppDrawer(),

      appBar: AppBar(title: Text(AppLocalizations.of(context)!.quizResult)),

      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: Column(
                children: [
                  // =========================================
                  // CERTIFICATE / RATING PROMPTS
                  // =========================================
                  _ResultEffects(
                    newCertificate: newCertificate,
                    category: category,
                  ),

                  // =========================================
                  // RESULT EMOJI
                  // =========================================
                  TweenAnimationBuilder<double>(
                    duration: const Duration(milliseconds: 700),
                    tween: Tween(begin: 0, end: 1),
                    curve: Curves.easeOutBack,
                    builder: (context, value, child) {
                      return Transform.scale(
                        scale: value,
                        child: Opacity(
                          opacity: value.clamp(0.0, 1.0),
                          child: child,
                        ),
                      );
                    },
                    child: Text(
                      _resultEmoji(),
                      style: const TextStyle(fontSize: 64),
                    ),
                  ),

                  const SizedBox(height: 8),

                  // =========================================
                  // PERSONALIZED RESULT TITLE
                  // =========================================
                  TweenAnimationBuilder<double>(
                    duration: const Duration(milliseconds: 650),
                    tween: Tween(begin: 0, end: 1),
                    builder: (context, value, child) {
                      return Opacity(
                        opacity: value,
                        child: Transform.translate(
                          offset: Offset(0, 20 * (1 - value)),
                          child: child,
                        ),
                      );
                    },
                    child: Text(
                      _resultTitle(context),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),

                  const SizedBox(height: 8),

                  // =========================================
                  // RESULT MESSAGE
                  // =========================================
                  Text(
                    _resultMessage(context),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 16,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),

                  const SizedBox(height: 10),

                  // =========================================
                  // SCORECARD READY
                  // =========================================
                  Text(
                    _scorecardMessage,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: colorScheme.primary,
                    ),
                  ),

                  const SizedBox(height: 26),

                  // =========================================
                  // RESULT CARD
                  // =========================================
                  TweenAnimationBuilder<double>(
                    duration: const Duration(milliseconds: 800),
                    tween: Tween(begin: 0, end: 1),
                    curve: Curves.easeOutCubic,
                    builder: (context, value, child) {
                      return Opacity(
                        opacity: value,
                        child: Transform.translate(
                          offset: Offset(0, 30 * (1 - value)),
                          child: child,
                        ),
                      );
                    },
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: Theme.of(context).cardColor,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: const [
                          BoxShadow(
                            color: Colors.black12,
                            blurRadius: 16,
                            offset: Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          // =================================
                          // PERCENTAGE
                          // =================================
                          TweenAnimationBuilder<double>(
                            duration: const Duration(milliseconds: 1200),
                            tween: Tween(begin: 0, end: percentage),
                            curve: Curves.easeOut,
                            builder: (context, value, child) {
                              return Text(
                                '${value.toStringAsFixed(0)}%',
                                style: TextStyle(
                                  fontSize: 44,
                                  fontWeight: FontWeight.bold,
                                  color: colorScheme.primary,
                                ),
                              );
                            },
                          ),

                          const SizedBox(height: 6),

                          Text(
                            AppLocalizations.of(context)!.percentage,
                            style: TextStyle(
                              fontSize: 14,
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),

                          const SizedBox(height: 22),

                          const Divider(),

                          const SizedBox(height: 18),

                          // =================================
                          // SCORE + POINTS
                          // =================================
                          Row(
                            children: [
                              Expanded(
                                child: _StatItem(
                                  icon: Icons.quiz_outlined,
                                  title: AppLocalizations.of(context)!.score,
                                  value: '$score / $totalQuestions',
                                ),
                              ),

                              Container(
                                width: 1,
                                height: 55,
                                color: Theme.of(context).dividerColor,
                              ),

                              Expanded(
                                child: _StatItem(
                                  icon: Icons.workspace_premium_outlined,
                                  title: AppLocalizations.of(context)!.points,
                                  value: formatPointValue(earnedPoints),
                                ),
                              ),
                            ],
                          ),

                          // =================================
                          // DAILY QUIZ BONUS
                          // =================================
                          if (category == 'DailyQuiz') ...[
                            const SizedBox(height: 20),

                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: colorScheme.primaryContainer,
                                borderRadius: BorderRadius.circular(30),
                              ),
                              child: Text(
                                score == totalQuestions
                                    ? '🎖 ${AppLocalizations.of(context)!.perfectScoreBonus} +${formatPointValue(500)}'
                                    : '🎖 ${AppLocalizations.of(context)!.bonus} +${formatPointValue(bonus)}',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),

                  // =========================================
                  // DAILY QUIZ MESSAGE
                  // =========================================
                  if (category == 'DailyQuiz') ...[
                    const SizedBox(height: 18),

                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 16,
                      ),
                      decoration: BoxDecoration(
                        color: colorScheme.secondaryContainer,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Column(
                        children: [
                          const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.check_circle_outline, size: 22),

                              SizedBox(width: 8),

                              Flexible(
                                child: Text(
                                  'Daily Quiz Completed!',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 6),

                          Text(
                            _isGoogleUser
                                ? 'Great work, ${UserProfileService.localizeName(_firstName, Localizations.localeOf(context))}! Come back tomorrow for a new challenge!'
                                : 'Come back tomorrow for a new challenge!',
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ],

                  if (earnedCouponCode != null) ...[
                    const SizedBox(height: 18),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: colorScheme.tertiaryContainer,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Column(
                        children: [
                          Text(
                            AppLocalizations.of(context)!.ironmanCouponEarnedTitle,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),
                          SelectableText(
                            earnedCouponCode!,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.2,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            AppLocalizations.of(context)!.ironmanCouponEarnedHint,
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 24),

                  // =========================================
                  // SHARE + PDF
                  // =========================================
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final bool narrow = constraints.maxWidth < 430;

                      final shareButton = _ActionButton(
                        icon: Icons.share,
                        text: AppLocalizations.of(context)!.shareScore,
                        onPressed: () {
                          final int sharePoints = category == 'DailyQuiz'
                              ? score * 10
                              : points;

                          SharePlus.instance.share(
                            ShareParams(
                              text:
                                  '${AppLocalizations.of(context)!.shareMessage(score, totalQuestions, sharePoints, bonus, percentage.toStringAsFixed(0))}\n'
                                  'https://play.google.com/store/apps/details?id=com.nayan.devops',
                            ),
                          );
                        },
                      );

                      final pdfButton = _ActionButton(
                        icon: Icons.download_rounded,
                        text: 'Download PDF',
                        onPressed: () async {
                          await _downloadPdf(context);
                        },
                      );

                      if (narrow) {
                        return Column(
                          children: [
                            shareButton,

                            const SizedBox(height: 12),

                            pdfButton,
                          ],
                        );
                      }

                      return Row(
                        children: [
                          Expanded(child: shareButton),

                          const SizedBox(width: 12),

                          Expanded(child: pdfButton),
                        ],
                      );
                    },
                  ),

                  const SizedBox(height: 14),

                  // =========================================
                  // CERTIFICATE EARNED
                  // =========================================
                  if (newCertificate != null) ...[
                    _CertificateBanner(info: newCertificate!),

                    const SizedBox(height: 14),
                  ],

                  // =========================================
                  // NEXT SET
                  // =========================================
                  if (QuestionService.categoryFiles.containsKey(category) &&
                      setNumber < QuestionService.setsPerCategory) ...[
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: FilledButton.icon(
                        onPressed: () {
                          Navigator.pushReplacement(
                            context,
                            MaterialPageRoute(
                              builder: (_) => QuizScreen(
                                category: category,
                                setNumber: setNumber + 1,
                              ),
                            ),
                          );
                        },
                        icon: const Icon(Icons.skip_next_rounded),
                        label: Text(
                          'Next: Set ${setNumber + 1}',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 12),
                  ],

                  // =========================================
                  // RESTART QUIZ
                  // =========================================
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        _restartQuiz(context);
                      },
                      icon: const Icon(Icons.refresh),
                      label: Text(
                        AppLocalizations.of(context)!.restartQuiz,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  // =========================================
                  // BACK TO CATEGORIES
                  // =========================================
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        _backToCategories(context);
                      },
                      icon: const Icon(Icons.home_outlined),
                      label: Text(
                        AppLocalizations.of(context)!.backToCategories,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================
// POST-RESULT PROMPTS (certificate dialog, then rating request)
// ============================================================

class _ResultEffects extends StatefulWidget {
  final CertificateInfo? newCertificate;
  final String category;

  const _ResultEffects({required this.newCertificate, required this.category});

  @override
  State<_ResultEffects> createState() => _ResultEffectsState();
}

class _ResultEffectsState extends State<_ResultEffects> {
  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) => _run());
  }

  Future<void> _run() async {
    // Let the user see the score before anything pops up.
    await Future<void>.delayed(const Duration(milliseconds: 1500));

    if (!mounted) return;

    final CertificateInfo? certificate = widget.newCertificate;

    if (certificate != null) {
      final bool? view = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          icon: const Text('🎓', style: TextStyle(fontSize: 48)),
          title: const Text('Certificate earned!', textAlign: TextAlign.center),
          content: Text(
            'You completed all ${CertificateService.setsRequired} sets of '
            '${certificate.category}. Your certificate is ready!',
            textAlign: TextAlign.center,
          ),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Later'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(AppLocalizations.of(context)!.certificateView),
            ),
          ],
        ),
      );

      if (!mounted) return;

      if (view == true) {
        final String? name = await resolveCertificateHolderName(context);

        if (name == null || !mounted) return;

        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) =>
                CertificateDetailScreen(info: certificate, holderName: name),
          ),
        );

        return;
      }
    }

    if (!mounted) return;

    await RatePromptService.maybePrompt(context);
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class _CertificateBanner extends StatelessWidget {
  final CertificateInfo info;

  const _CertificateBanner({required this.info});

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.tertiaryContainer,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          Text(
            '🎓 ${info.category} certificate unlocked!',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: () async {
              final String? name = await resolveCertificateHolderName(context);

              if (name == null || !context.mounted) return;

              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      CertificateDetailScreen(info: info, holderName: name),
                ),
              );
            },
            icon: const Icon(Icons.workspace_premium),
            label: Text(AppLocalizations.of(context)!.certificateView),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// STAT ITEM
// ============================================================

class _StatItem extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;

  const _StatItem({
    required this.icon,
    required this.title,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, size: 27, color: Theme.of(context).colorScheme.primary),

        const SizedBox(height: 7),

        Text(
          value,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
        ),

        const SizedBox(height: 3),

        Text(
          title,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

// ============================================================
// ACTION BUTTON
// ============================================================

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String text;
  final VoidCallback onPressed;

  const _ActionButton({
    required this.icon,
    required this.text,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 50,
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, size: 20),
        label: Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}
