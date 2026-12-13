import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../models/app_theme.dart';
import '../models/challenge.dart';
import '../models/question.dart';
import '../theme_provider.dart';
import '../services/achievement_service.dart';
import '../services/certificate_service.dart';
import '../services/daily_quiz_service.dart';
import '../services/entitlement_service.dart';
import '../services/game_sound_service.dart';
import '../services/game_vibration_service.dart';
import '../services/point_service.dart';
import '../services/question_service.dart';
import '../services/quiz_timer_service.dart';
import '../widgets/app_drawer.dart';
import '../widgets/report_question_button.dart';
import '../widgets/save_question_button.dart';
import '../widgets/quiz/challenge_banner.dart';
import '../widgets/quiz/navigation_buttons.dart';
import '../widgets/quiz/option_button.dart';
import '../widgets/quiz/question_card.dart';
import '../widgets/quiz/quiz_header.dart';
import 'result_screen.dart';

class QuizScreen extends StatefulWidget {
  final String category;
  final int setNumber;
  final Challenge? challenge;

  const QuizScreen({
    super.key,
    required this.category,
    required this.setNumber,
    this.challenge,
  });

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> with WidgetsBindingObserver {
  bool get isChallenge => widget.challenge != null;

  bool get isSpeedChallenge => widget.challenge?.id == 'speed';

  bool get isSurvivalMode => widget.challenge?.survival ?? false;

  List<Question> questions = [];

  int currentQuestion = 0;

  bool loading = true;

  int points = 0;

  int score = 0;

  String? selectedAnswer;

  bool answered = false;

  final Map<int, String> userAnswers = {};

  final Map<int, List<String>> displayedOptions = {};

  final Set<int> timedOutQuestions = {};

  Timer? timer;

  int timeLeft = QuizTimerService.defaultSeconds;

  int _questionTimerSeconds = QuizTimerService.defaultSeconds;

  bool _appPaused = false;

  bool _quizFinished = false;

  bool _exitDialogOpen = false;

  // =========================================================
  // FINAL POINTS
  // =========================================================

  int getFinalPoints() {
    int finalPoints = points;

    if (widget.category == 'DailyQuiz') {
      if (score == questions.length) {
        finalPoints += 500;
      } else {
        finalPoints += points;
      }
    }

    return finalPoints;
  }

  // =========================================================
  // INIT
  // =========================================================

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      loadQuestions();
    });
  }

  // =========================================================
  // LOAD QUESTIONS
  // =========================================================

  Future<void> loadQuestions() async {
    try {
      _questionTimerSeconds = await QuizTimerService.getSeconds();
      if (!mounted) return;
      final locale = Localizations.localeOf(context);

      List<Question> allQuestions = await QuestionService().loadQuestions(
        locale,
        widget.category,
      );

      if (!mounted) return;

      if (widget.challenge?.id == 'ironman' ||
          widget.category == QuestionService.ironmanQuizCategory) {
        questions = QuestionService.buildIronmanQuiz(allQuestions);
      } else if (widget.category == 'DailyQuiz') {
        // One balanced set drawn from every category.
        questions = QuestionService.buildDailyQuiz(allQuestions);
      } else if (widget.category == 'DevOps') {
        questions = {
          for (final q in allQuestions) q.question: q,
        }.values.toList();

        questions.shuffle();

        if (isChallenge) {
          questions = questions.take(widget.challenge!.questionCount).toList();
        } else {
          questions = questions.take(25).toList();
        }
      } else {
        questions = QuestionService.buildSetQuiz(
          allQuestions,
          widget.setNumber,
        );

        if (isChallenge) {
          questions = questions.take(widget.challenge!.questionCount).toList();
        }
      }

      displayedOptions.clear();

      for (int i = 0; i < questions.length; i++) {
        displayedOptions[i] = List<String>.from(questions[i].shuffledOptions);
      }

      if (!mounted) return;

      setState(() {
        loading = false;
      });

      if (questions.isNotEmpty) {
        startTimer();
      }
    } catch (e) {
      debugPrint('Question loading error: $e');

      if (!mounted) return;

      setState(() {
        loading = false;
      });
    }
  }

  // =========================================================
  // TIMER
  // =========================================================

  void startTimer() {
    timer?.cancel();

    if (_quizFinished) {
      return;
    }

    // =======================================================
    // SPEED CHALLENGE
    // =======================================================

    if (isSpeedChallenge) {
      timeLeft = 60;

      timer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted || _quizFinished) {
          t.cancel();
          return;
        }

        if (timeLeft > 0) {
          setState(() {
            timeLeft--;
          });
        } else {
          t.cancel();
          finishQuiz();
        }
      });

      return;
    }

    // =======================================================
    // NORMAL QUIZ
    // =======================================================

    timeLeft = _questionTimerSeconds;
    resumeTimer();
  }

  void resumeTimer() {
    timer?.cancel();

    if (_quizFinished || _appPaused || _exitDialogOpen || isSpeedChallenge) {
      return;
    }

    if (_questionTimerSeconds == QuizTimerService.disabled) {
      timeLeft = 0;
      return;
    }

    if (timeLeft <= 0) {
      autoSubmit();
      return;
    }

    timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted || _quizFinished) {
        t.cancel();
        return;
      }

      setState(() {
        timeLeft--;
      });
      if (timeLeft <= 0) {
        t.cancel();
        autoSubmit();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (isSpeedChallenge) {
      return;
    }

    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden) {
      if (!_appPaused) {
        _appPaused = true;
        timer?.cancel();
      }
    } else if (state == AppLifecycleState.resumed) {
      if (_appPaused) {
        _appPaused = false;
        if (!answered && !_quizFinished) {
          resumeTimer();
        }
      }
    }
  }

  // =========================================================
  // AUTO SUBMIT
  // =========================================================

  void autoSubmit() {
    if (_quizFinished) return;

    if (userAnswers.containsKey(currentQuestion) ||
        timedOutQuestions.contains(currentQuestion)) {
      return;
    }

    setState(() {
      timedOutQuestions.add(currentQuestion);

      answered = true;
    });

    if (isSurvivalMode) {
      Future.delayed(const Duration(milliseconds: 400), () async {
        if (!mounted) return;

        await finishQuiz();
      });

      return;
    }

    Future.delayed(const Duration(milliseconds: 400), () async {
      if (!mounted || _quizFinished) {
        return;
      }

      if (currentQuestion < questions.length - 1) {
        setState(() {
          currentQuestion++;

          selectedAnswer = userAnswers[currentQuestion];

          answered =
              userAnswers.containsKey(currentQuestion) ||
              timedOutQuestions.contains(currentQuestion);
        });

        if (!answered && !isSpeedChallenge) {
          startTimer();
        }
      } else {
        await finishQuiz();
      }
    });
  }

  // =========================================================
  // FINISH QUIZ
  // =========================================================

  Future<void> finishQuiz() async {
    if (_quizFinished) return;

    _quizFinished = true;

    timer?.cancel();

    if (widget.category == 'DailyQuiz') {
      await DailyQuizService.markCompleted();
    }

    final int finalPoints = getFinalPoints();
final bool isIronman = widget.challenge?.id == 'ironman' ||
        widget.category == QuestionService.ironmanQuizCategory;
    final bool ironmanPerfect =
        isIronman && questions.isNotEmpty && score == questions.length;

    // Finished sets count towards the category certificate, and a perfect
    // Ironman Challenge awards its own certificate + coupon + achievement.
    final CertificateInfo? newCertificate = ironmanPerfect
        ? await CertificateService.recordIronmanCertificate(
            score: score,
            totalQuestions: questions.length,
          )
        : isChallenge
        ? null
        : await CertificateService.recordSetCompletion(
            category: widget.category,
            setNumber: widget.setNumber,
            score: score,
            totalQuestions: questions.length,
          );

    await AchievementService.checkAchievements(
      score: score,
      totalQuestions: questions.length,
      ironmanPerfect: ironmanPerfect,
    );

    if (!mounted) return;

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => ResultScreen(
          score: score,
          totalQuestions: questions.length,
          points: finalPoints,
          category: widget.category,
          setNumber: widget.setNumber,
          questions: List<Question>.from(questions),
          userAnswers: Map<int, String>.from(userAnswers),
          displayedOptions: displayedOptions.map(
            (key, value) => MapEntry(key, List<String>.from(value)),
          ),
          timedOutQuestions: Set<int>.from(timedOutQuestions),
          newCertificate: newCertificate,
          earnedCouponCode:
              ironmanPerfect ? EntitlementService.ironmanRewardCode : null,
        ),
      ),
    );
  }

  // =========================================================
  // SELECT ANSWER
  // =========================================================
  // =========================================================
  // SELECT ANSWER
  // =========================================================

  Future<void> selectAnswer(String text) async {
    if (_quizFinished) return;

    if (userAnswers.containsKey(currentQuestion) ||
        timedOutQuestions.contains(currentQuestion)) {
      return;
    }

    final bool isCorrect = text == questions[currentQuestion].answer;
    unawaited(
      GameSoundService.play(
        isCorrect ? GameSoundEffect.correct : GameSoundEffect.incorrect,
      ),
    );
    if (isCorrect) {
      unawaited(GameVibrationService.vibrateCorrectAnswer());
    }

    if (!isSpeedChallenge) {
      timer?.cancel();
    }

    setState(() {
      userAnswers[currentQuestion] = text;

      selectedAnswer = text;

      answered = true;

      if (isCorrect) {
        score++;
        points += 10;
      }
    });

    // =======================================================
    // SURVIVAL MODE - WRONG ANSWER
    // Wait 3 seconds so the user can see:
    // Red   = selected wrong answer
    // Green = correct answer
    // =======================================================

    if (isSurvivalMode && !isCorrect) {
      await Future.delayed(const Duration(seconds: 3));

      if (!mounted || _quizFinished) {
        return;
      }

      await finishQuiz();

      return;
    }

    // =======================================================
    // ANSWER DISPLAY DELAY
    //
    // Correct answers leave enough time to see the success feedback.
    // Wrong answer   = 3 seconds
    // =======================================================

    final bool reduceMotion =
        MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.accessibleNavigationOf(context);
    final Duration answerDelay = isCorrect
        ? Duration(milliseconds: reduceMotion ? 200 : 1100)
        : const Duration(seconds: 3);

    await Future.delayed(answerDelay);

    if (!mounted || _quizFinished) {
      return;
    }

    // =======================================================
    // NEXT QUESTION
    // =======================================================

    if (currentQuestion < questions.length - 1) {
      setState(() {
        currentQuestion++;

        selectedAnswer = userAnswers[currentQuestion];

        answered =
            userAnswers.containsKey(currentQuestion) ||
            timedOutQuestions.contains(currentQuestion);
      });

      if (!answered && !isSpeedChallenge) {
        startTimer();
      }
    } else {
      await finishQuiz();
    }
  }

  // =========================================================
  // OPTION COLOR
  // =========================================================

  Color getOptionColor(String text) {
    final colorScheme = Theme.of(context).colorScheme;

    final bool timedOut = timedOutQuestions.contains(currentQuestion);

    final bool locked = userAnswers.containsKey(currentQuestion) || timedOut;

    if (!locked) {
      return colorScheme.surfaceContainerHighest;
    }

    if (text == questions[currentQuestion].answer) {
      return Colors.green.shade600;
    }

    if (text == userAnswers[currentQuestion] &&
        text != questions[currentQuestion].answer) {
      return Colors.red.shade600;
    }

    return colorScheme.surfaceContainerHighest;
  }

  // =========================================================
  // PREVIOUS QUESTION
  // =========================================================

  void goToPreviousQuestion() {
    if (currentQuestion <= 0 || _quizFinished) {
      return;
    }

    if (!isSpeedChallenge) {
      timer?.cancel();
    }

    setState(() {
      currentQuestion--;

      selectedAnswer = userAnswers[currentQuestion];

      answered =
          userAnswers.containsKey(currentQuestion) ||
          timedOutQuestions.contains(currentQuestion);
    });

    if (!answered && !isSpeedChallenge) {
      startTimer();
    }
  }

  // =========================================================
  // NEXT QUESTION
  // =========================================================

  Future<void> goToNextQuestion() async {
    if (_quizFinished) return;

    if (currentQuestion == questions.length - 1) {
      await finishQuiz();

      return;
    }

    if (!isSpeedChallenge) {
      timer?.cancel();
    }

    setState(() {
      currentQuestion++;

      selectedAnswer = userAnswers[currentQuestion];

      answered =
          userAnswers.containsKey(currentQuestion) ||
          timedOutQuestions.contains(currentQuestion);
    });

    if (!answered && !isSpeedChallenge) {
      startTimer();
    }
  }

  // =========================================================
  // EXIT CONFIRMATION
  // =========================================================

  Future<bool> _showExitConfirmation() async {
    // Quiz has already finished.
    // Allow normal navigation.
    if (_quizFinished) {
      return true;
    }

    // Prevent multiple dialogs.
    if (_exitDialogOpen) {
      return false;
    }

    _exitDialogOpen = true;

    // Pause normal question timer while
    // the confirmation popup is visible.
    //
    // For speed challenge we keep the timer
    // running because it is a timed challenge.
    if (!isSpeedChallenge) {
      timer?.cancel();
    }

    final bool? shouldExit = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        final colorScheme = Theme.of(dialogContext).colorScheme;

        return AlertDialog(
          icon: Icon(
            Icons.warning_amber_rounded,
            size: 46,
            color: colorScheme.error,
          ),

          title: const Text('Exit Quiz?', textAlign: TextAlign.center),

          content: const Text(
            'Are you sure you want to exit the quiz?\n\n'
            'Your current progress will be lost.',
            textAlign: TextAlign.center,
          ),

          actionsAlignment: MainAxisAlignment.spaceEvenly,

          actions: [
            // ===============================================
            // CONTINUE QUIZ
            // ===============================================
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(false);
              },
              child: const Text('Continue Quiz'),
            ),

            // ===============================================
            // EXIT
            // ===============================================
            FilledButton.icon(
              onPressed: () {
                Navigator.of(dialogContext).pop(true);
              },
              style: FilledButton.styleFrom(
                backgroundColor: colorScheme.error,
                foregroundColor: colorScheme.onError,
              ),
              icon: const Icon(Icons.exit_to_app_rounded),
              label: const Text('Exit'),
            ),
          ],
        );
      },
    );

    _exitDialogOpen = false;

    if (!mounted) {
      return shouldExit ?? false;
    }

    // User selected Continue Quiz.
    if (shouldExit != true) {
      // Restart the timer only for normal quiz.
      //
      // Resume from the remaining configured duration.
      if (!isSpeedChallenge && !_quizFinished && !answered) {
        resumeTimer();
      }

      return false;
    }

    // User selected Exit.
    timer?.cancel();

    return true;
  }

  // =========================================================
  // HANDLE SYSTEM BACK
  // =========================================================

  Future<void> _handleBackAttempt() async {
    final bool shouldExit = await _showExitConfirmation();

    if (!mounted || !shouldExit) {
      return;
    }

    timer?.cancel();

    Navigator.of(context).pop();
  }

  // =========================================================
  // DISPOSE
  // =========================================================

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    timer?.cancel();

    super.dispose();
  }

  // =========================================================
  // BUILD
  // =========================================================

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final horizontalPadding = screenWidth < 400 ? 12.0 : 20.0;

    // =======================================================
    // LOADING
    // =======================================================

    if (loading) {
      return Scaffold(
        drawer: const AppDrawer(),
        body: Center(
          child: CircularProgressIndicator(color: colorScheme.primary),
        ),
      );
    }

    // =======================================================
    // EMPTY QUESTIONS
    // =======================================================

    if (questions.isEmpty) {
      return Scaffold(
        drawer: const AppDrawer(),
        appBar: AppBar(title: Text(widget.category)),
        body: Center(
          child: Text(
            'No questions available.',
            style: theme.textTheme.titleMedium?.copyWith(
              color: colorScheme.onSurface,
            ),
          ),
        ),
      );
    }

    // =======================================================
    // QUIZ
    // =======================================================

    ThemeProvider? themeProvider;
    try {
      themeProvider = context.watch<ThemeProvider>();
    } on ProviderNotFoundException {
      themeProvider = null;
    }
    final combinationGradient = themeProvider == null
        ? null
        : AppThemes.backgroundGradient(themeProvider.currentTheme);

    return PopScope(
      // Prevent Flutter from immediately leaving.
      // We decide after showing the confirmation.
      canPop: _quizFinished,

      onPopInvokedWithResult: (bool didPop, Object? result) async {
        if (didPop) {
          return;
        }

        await _handleBackAttempt();
      },

      child: Scaffold(
        drawer: const AppDrawer(),

        appBar: AppBar(
          title: Text(
            isChallenge
                ? widget.challenge!.localizedTitle(AppLocalizations.of(context)!)
                : widget.category == 'DailyQuiz'
                ? '📅 ${AppLocalizations.of(context)!.dailyQuiz}'
                : widget.category == 'DevOps'
                ? '🚀 ${AppLocalizations.of(context)!.appName}'
                : '${widget.category} - ${AppLocalizations.of(context)!.set} ${widget.setNumber}',
          ),
        ),

        body: SafeArea(
          child: Container(
            width: double.infinity,
            height: double.infinity,

            // ===============================================
            // THEME-AWARE BACKGROUND
            // ===============================================
            decoration: BoxDecoration(
              gradient:
                  combinationGradient ??
                  LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      colorScheme.surface,
                      theme.scaffoldBackgroundColor,
                    ],
                  ),
            ),

            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: horizontalPadding,
                vertical: 16,
              ),
              child: Column(
                children: [
                  // =========================================
                  // CHALLENGE
                  // =========================================
                  // =========================================
                  // HEADER
                  // =========================================
                  QuizHeader(
                    timeLeft: timeLeft,
                    timerEnabled:
                        isSpeedChallenge ||
                        _questionTimerSeconds != QuizTimerService.disabled,
                    points: points,
                    currentQuestion: currentQuestion + 1,
                    totalQuestions: questions.length,
                  ),

                  const SizedBox(height: 14),

                  // =========================================
                  // QUESTION
                  // =========================================
                  Expanded(
                    child: ListView(
                      physics: const BouncingScrollPhysics(),
                      children: [
                        if (isChallenge)
                          ChallengeBanner(challenge: widget.challenge!),
                        QuestionCard(
                          question: questions[currentQuestion],
                          currentQuestion: currentQuestion + 1,
                          totalQuestions: questions.length,
                          category: widget.category,
                          isChallenge: isChallenge,
                          challenge: widget.challenge,
                        ),
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          textDirection: TextDirection.ltr,
                          spacing: 4,
                          children: [
                            ReportQuestionButton(
                              question: questions[currentQuestion],
                              category: widget.category,
                            ),
                            SaveQuestionButton(question: questions[currentQuestion]),
                          ],
                        ),
                        const SizedBox(height: 14),
                        ...(displayedOptions[currentQuestion] ?? <String>[])
                            .map((option) {
                              final bool isLocked =
                                  userAnswers.containsKey(currentQuestion) ||
                                  timedOutQuestions.contains(currentQuestion);

                              return OptionButton(
                                text: option,
                                backgroundColor: getOptionColor(option),
                                isLocked: isLocked,
                                isCorrectAnswer:
                                    isLocked &&
                                    option == questions[currentQuestion].answer,
                                isSelectedAnswer:
                                    option == userAnswers[currentQuestion],
                                onPressed: () {
                                  selectAnswer(option);
                                },
                              );
                            }),
                      ],
                    ),
                  ),

                  const SizedBox(height: 10),

                  // =========================================
                  // NAVIGATION
                  // =========================================
                  NavigationButtons(
                    canGoBack: currentQuestion > 0,
                    isLastQuestion: currentQuestion == questions.length - 1,
                    onBack: goToPreviousQuestion,
                    onNext: () async {
                      await goToNextQuestion();
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
