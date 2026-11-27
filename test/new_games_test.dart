import 'dart:math';

import 'package:devops_quiz/screens/cloud_2048_screen.dart';
import 'package:devops_quiz/screens/games_screen.dart';
import 'package:devops_quiz/screens/pipeline_connect_screen.dart';
import 'package:devops_quiz/services/cloud_2048_service.dart';
import 'package:devops_quiz/services/pipeline_connect_service.dart';
import 'package:devops_quiz/services/point_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('PipelineConnectService generates 100 solvable unsolved levels', () async {
    expect(PipelineConnectService.levelCount, 100);
    expect(PipelineConnectService.gridSizeFor(1), 4);
    expect(PipelineConnectService.gridSizeFor(21), 5);
    expect(PipelineConnectService.gridSizeFor(61), 6);

    for (var level = 1; level <= PipelineConnectService.levelCount; level++) {
      var board = PipelineConnectService.generateLevel(level);
      expect(PipelineConnectService.isSolved(board), isFalse, reason: 'L$level');

      // Applying hints repeatedly solves the level.
      var guard = 0;
      while (!PipelineConnectService.isSolved(board) && guard < 40) {
        final next = PipelineConnectService.applyHint(board);
        if (next == null) break;
        board = next;
        guard++;
      }
      expect(PipelineConnectService.isSolved(board), isTrue, reason: 'L$level');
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
  });

  test('Cloud2048Service merges tiles, detects end, and awards milestones', () async {
    final grid = [
      2, 2, 4, 0,
      0, 0, 0, 0,
      0, 0, 0, 0,
      0, 0, 0, 0,
    ];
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

    final fullBoard = [
      2, 4, 2, 4,
      4, 2, 4, 2,
      2, 4, 2, 4,
      4, 2, 4, 2,
    ];
    expect(Cloud2048Service.hasAvailableMoves(fullBoard), isFalse);

    expect(await Cloud2048Service.claimMilestones([256, 512]), 75);
    expect(await Cloud2048Service.claimMilestones([256]), 0);
    expect(await PointService.getTotalPoints(), 75);
  });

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
}
