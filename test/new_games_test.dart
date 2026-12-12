import 'dart:math';

import 'package:devops_quiz/l10n/app_localizations.dart';
import 'package:devops_quiz/screens/cloud_2048_screen.dart';
import 'package:devops_quiz/screens/games_screen.dart';
import 'package:devops_quiz/screens/pipeline_connect_screen.dart';
import 'package:devops_quiz/services/cloud_2048_service.dart';
import 'package:devops_quiz/services/pipeline_connect_service.dart';
import 'package:devops_quiz/screens/plinko_screen.dart';
import 'package:devops_quiz/services/leaderboard_service.dart';
import 'package:devops_quiz/services/plinko_game_service.dart';
import 'package:devops_quiz/services/point_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('Plinko simulation settles, scores once, and bounds every drop', () {
    expect(PlinkoGameService.slotRewards, [0, 10, 25, 50, 100, 50, 25, 10, 0]);
    final random = Random(7);
    for (var sample = 0; sample < 200; sample++) {
      final result = PlinkoGameService.simulateDrop(
        release: sample / 199,
        random: random,
      );
      expect(result.slot, inInclusiveRange(0, 8));
      expect(result.points, PlinkoGameService.rewardForSlot(result.slot));
    }

    final chip = PlinkoGameService.createChip(1, 0.5);
    final chips = <PlinkoChip>[chip];
    var steps = 0;
    while (!chip.settled && steps < PlinkoGameService.maxSteps) {
      PlinkoGameService.stepChip(chip, 360, 558, random, chips);
      steps++;
    }
    expect(chip.settled, isTrue);
    expect(chip.steps, lessThanOrEqualTo(PlinkoGameService.maxSteps));
    expect(chip.slot, isNotNull);
  });

  test('Plinko drops are limited to five per local day', () async {
    SharedPreferences.setMockInitialValues({});
    final today = DateTime(2026, 12, 12, 12);
    final tomorrow = DateTime(2026, 12, 13, 1);

    for (var drop = 0; drop < 5; drop++) {
      expect(await PlinkoGameService.consumeDrop(now: today), isTrue);
    }
    expect(await PlinkoGameService.consumeDrop(now: today), isFalse);
    expect(await PlinkoGameService.getRemainingDrops(now: today), 0);
    expect(await PlinkoGameService.consumeDrop(now: tomorrow), isTrue);
    expect(await PlinkoGameService.getRemainingDrops(now: tomorrow), 4);
  });

  testWidgets('Plinko shows the daily total once after the final chip settles', (tester) async {
    final today = PlinkoGameService.localDateKey();
    await PlinkoGameService.saveDailyPoints(today, 75);
    expect(await PlinkoGameService.getDailyPoints('another-day'), 0);
    for (var drop = 0; drop < 3; drop++) {
      await PlinkoGameService.consumeDrop();
    }
    await tester.pumpWidget(const MaterialApp(
      locale: Locale('mr'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: PlinkoScreen(),
    ));
    await tester.pump();
    final drop = find.byKey(const ValueKey('plinko-drop'));
    await tester.tap(drop);
    await tester.pump(const Duration(milliseconds: 16));
    expect(find.byType(AlertDialog), findsNothing);
    await tester.tap(drop);
    await tester.pump(const Duration(milliseconds: 16));
    expect(find.byType(AlertDialog), findsNothing);
    for (var frame = 0; frame < PlinkoGameService.maxSteps + 5 && find.byType(AlertDialog).evaluate().isEmpty; frame++) {
      await tester.pump(const Duration(milliseconds: 17));
    }
    final total = await PlinkoGameService.getDailyPoints(today);
    expect(total, greaterThanOrEqualTo(75));
    expect(find.text('तुम्ही $total गुण मिळवले!'), findsOneWidget);
    expect(find.text('आणखी एका फेरीसाठी उद्या परत या.'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('ठीक आहे'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byType(AlertDialog), findsNothing);
  });

  test('Plinko game points are recorded in the local leaderboard', () async {
    SharedPreferences.setMockInitialValues({});
    await PointService.addPoints(100, source: PointSource.game);
    final history = await LeaderboardService().getLeaderboard();
    expect(history, isNotEmpty);
    expect(
      history.fold<int>(
        0,
        (sum, entry) => sum + ((entry['points'] as num).toInt()),
      ),
      100,
    );
  });

  test(
    'PipelineConnectService generates 100 solvable unsolved levels',
    () async {
      expect(PipelineConnectService.levelCount, 100);
      expect(PipelineConnectService.gridSizeFor(1), 4);
      expect(PipelineConnectService.gridSizeFor(21), 5);
      expect(PipelineConnectService.gridSizeFor(61), 6);

      for (var level = 1; level <= PipelineConnectService.levelCount; level++) {
        var board = PipelineConnectService.generateLevel(level);
        expect(
          PipelineConnectService.isSolved(board),
          isFalse,
          reason: 'L$level',
        );

        // Applying hints repeatedly solves the level.
        var guard = 0;
        while (!PipelineConnectService.isSolved(board) && guard < 40) {
          final next = PipelineConnectService.applyHint(board);
          if (next == null) break;
          board = next;
          guard++;
        }
        expect(
          PipelineConnectService.isSolved(board),
          isTrue,
          reason: 'L$level',
        );
      }

      final board1 = PipelineConnectService.generateLevel(1);
      var solved = board1;
      while (!PipelineConnectService.isSolved(solved)) {
        solved = PipelineConnectService.applyHint(solved)!;
      }
      expect(await PipelineConnectService.completeLevel(solved), isTrue);
      expect(await PipelineConnectService.completeLevel(solved), isFalse);
      expect(
        await PointService.getTotalPoints(),
        PipelineConnectService.rewardPerLevel,
      );
    },
  );

  test(
    'Cloud2048Service merges tiles, detects end, and awards milestones',
    () async {
      final grid = [2, 2, 4, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
      final res = Cloud2048Service.move(
        grid,
        Cloud2048Direction.left,
        random: Random(1),
      );
      expect(res.moved, isTrue);
      expect(res.gainedScore, 4);
      expect(res.mergedValues, [4]);
      expect(res.grid[0], 4);
      expect(res.grid[1], 4);

      final fullBoard = [2, 4, 2, 4, 4, 2, 4, 2, 2, 4, 2, 4, 4, 2, 4, 2];
      expect(Cloud2048Service.hasAvailableMoves(fullBoard), isFalse);

      expect(await Cloud2048Service.claimMilestones([256, 512]), 75);
      expect(await Cloud2048Service.claimMilestones([256]), 0);
      expect(await PointService.getTotalPoints(), 75);
    },
  );

  testWidgets('GamesScreen launches Pipeline Connect and rotates pipes', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: GamesScreen()));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('games-search')),
      'pipeline',
    );
    await tester.pumpAndSettle();
    expect(find.text('Pipeline Connect'), findsOneWidget);

    await tester.tap(find.text('Pipeline Connect'));
    await tester.pumpAndSettle();
    expect(find.byType(PipelineConnectScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('pipeline-grid')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('pipeline-cell-0')));
    await tester.pumpAndSettle();
    expect(find.textContaining('1 moves'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('GamesScreen launches Cloud 2048 and responds to moves', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: GamesScreen()));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('games-search')),
      'cloud 2048',
    );
    await tester.pumpAndSettle();
    expect(find.text('Cloud 2048'), findsOneWidget);

    await tester.tap(find.text('Cloud 2048'));
    await tester.pumpAndSettle();
    expect(find.byType(Cloud2048Screen), findsOneWidget);
    expect(find.byKey(const ValueKey('cloud-2048-grid')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('cloud-2048-left')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('GamesScreen launches Plinko and drops a chip once', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('mr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: PlinkoScreen(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('प्लिंको'), findsOneWidget);
    expect(find.text('आजच्या संधी: 5/5'), findsOneWidget);
    expect(find.text('सोंगटी सोडा'), findsOneWidget);
    expect(find.byType(PlinkoScreen), findsOneWidget);
    for (final icon in [Icons.pause_rounded, Icons.play_arrow_rounded, Icons.refresh_rounded]) {
      expect(find.byIcon(icon), findsNothing);
    }
    expect(find.byKey(const ValueKey('plinko-board')), findsOneWidget);
    expect(find.byKey(const ValueKey('plinko-release')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('plinko-drop')));
    await tester.pump(const Duration(milliseconds: 16));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Plinko drop button stays visible on short and landscape screens',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(bottom: 24);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPadding);

      for (final size in [
        const Size(320, 568),
        const Size(390, 844),
        const Size(844, 390),
      ]) {
        tester.view.physicalSize = size;
        SharedPreferences.setMockInitialValues({});
        await tester.pumpWidget(
          const MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: PlinkoScreen(),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));

        final dropButton = find.byKey(const ValueKey('plinko-drop'));
        expect(dropButton.hitTestable(), findsOneWidget, reason: '$size');
        final rect = tester.getRect(dropButton);
        final board = find.byKey(const ValueKey('plinko-board'));
        expect(board.hitTestable(), findsOneWidget, reason: '$size');
        expect(tester.getRect(board).bottom, lessThanOrEqualTo(rect.top), reason: '$size');
        expect(find.byKey(const ValueKey('plinko-release')).hitTestable(), findsOneWidget, reason: '$size');
        expect(rect.top, greaterThanOrEqualTo(0), reason: '$size');
        expect(
          rect.bottom,
          lessThanOrEqualTo(size.height - 24),
          reason: '$size',
        );
        expect(tester.takeException(), isNull, reason: '$size');

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      }
    },
  );

  test('game and settings messages are translated for every app locale', () {
    List<String> messages(AppLocalizations text) => [
      text.gameUiPlinkoDesc,
      text.gameUiDropChip,
      text.plinkoDailyDrops('3/5'),
      text.quizTimerSaveFailed,
      text.vibrationDescription,
      text.vibrationSettingError,
    ];
    final english = messages(lookupAppLocalizations(const Locale('en')));
    for (final locale in AppLocalizations.supportedLocales) {
      if (locale.languageCode == 'en') continue;
      final translated = messages(lookupAppLocalizations(locale));
      for (var index = 0; index < english.length; index++) {
        expect(
          translated[index],
          isNot(english[index]),
          reason: '$locale: ${english[index]}',
        );
      }
    }
  });

  testWidgets('Plinko board fits phone, tablet and landscape sizes', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    for (final size in const [
      Size(320, 568),
      Size(844, 390),
      Size(1280, 720),
    ]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(const MaterialApp(home: PlinkoScreen()));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const ValueKey('plinko-board')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('plinko-drops-remaining')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    }
  });
}
