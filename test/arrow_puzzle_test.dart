import 'package:devops_quiz/screens/arrow_puzzle_screen.dart';
import 'package:devops_quiz/services/arrow_puzzle_service.dart';
import 'package:devops_quiz/services/point_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('all 500 levels are well formed, solvable and not already trivial', () {
    expect(ArrowPuzzleService.levelCount, 500);
    expect(
      ArrowPuzzleService.colsFor(101),
      greaterThan(ArrowPuzzleService.colsFor(100)),
    );
    expect(ArrowPuzzleService.colsFor(500), lessThanOrEqualTo(30));
    expect(ArrowPuzzleService.rowsFor(500), lessThanOrEqualTo(42));
    expect(
      ArrowPuzzleService.maxLengthFor(500),
      greaterThan(ArrowPuzzleService.maxLengthFor(200)),
    );
    for (var level = 1; level <= ArrowPuzzleService.levelCount; level++) {
      final board = ArrowPuzzleService.generateLevel(level);
      final seen = <ArrowCell>{};
      expect(board.sticks.length, greaterThanOrEqualTo(3), reason: 'L$level');
      for (final stick in board.sticks) {
        expect(stick.cells.length, greaterThanOrEqualTo(2));
        for (var i = 0; i < stick.cells.length; i++) {
          final cell = stick.cells[i];
          expect(cell.$1, inInclusiveRange(0, board.rows - 1));
          expect(cell.$2, inInclusiveRange(0, board.cols - 1));
          expect(seen.add(cell), isTrue, reason: 'L$level overlap at $cell');
          if (i > 0) {
            final before = stick.cells[i - 1];
            expect(
              (cell.$1 - before.$1).abs() + (cell.$2 - before.$2).abs(),
              1,
            );
          }
        }
      }
      expect(ArrowPuzzleService.isSolvable(board), isTrue, reason: 'L$level');
      final free = board.sticks
          .where((s) => !ArrowPuzzleService.isBlocked(board, {}, s))
          .length;
      expect(free, lessThan(board.sticks.length), reason: 'L$level');
    }
  });

  test('every level is a different layout and the shapes cycle', () {
    final signatures = <String>{};
    final shapes = <String>{};
    for (var level = 1; level <= ArrowPuzzleService.levelCount; level++) {
      final board = ArrowPuzzleService.generateLevel(level);
      shapes.add(ArrowPuzzleService.shapeFor(level));
      signatures.add(
        '${board.rows}x${board.cols}|'
        '${[for (final s in board.sticks) s.cells.join('>')].join(';')}',
      );
    }
    expect(signatures, hasLength(ArrowPuzzleService.levelCount));
    expect(shapes, hasLength(ArrowPuzzleService.shapeNames.length));
    expect(ArrowPuzzleService.livesFor(1), 3);
    expect(ArrowPuzzleService.livesFor(100), 5);
  });

  test('shaped levels keep arrows inside the outline', () {
    final board = ArrowPuzzleService.generateLevel(6);
    expect(ArrowPuzzleService.shapeFor(6), 'heart');
    final corner = (0, 0);
    expect(board.sticks.any((s) => s.cells.contains(corner)), isFalse);
  });

  test('levels 1-200 remain compatible with existing progress keys', () async {
    for (var level = 1; level <= 200; level++) {
      expect(ArrowPuzzleService.shapeFor(level), isNotEmpty);
      expect(ArrowPuzzleService.generateLevel(level).level, level);
    }
    SharedPreferences.setMockInitialValues({
      'arrow_puzzle_completed_levels_v1': ['1', '2', '200'],
      'arrow_puzzle_selected_level_v1': 200,
      'arrow_puzzle_hints_v1_200': ['0', '1'],
    });
    final completed = await ArrowPuzzleService.loadCompletedLevels();
    expect(completed, {1, 2, 200});
    expect(await ArrowPuzzleService.loadSelectedLevel(), 200);
    expect((await ArrowPuzzleService.loadHints())[200], isNotEmpty);
    await ArrowPuzzleService.saveSelectedLevel(500);
    expect(await ArrowPuzzleService.loadSelectedLevel(), 500);
    await ArrowPuzzleService.saveSelectedLevel(501);
    expect(await ArrowPuzzleService.loadSelectedLevel(), 500);
  });

  test('a stick is blocked until the stick in front of it is removed', () {
    final board = ArrowPuzzleService.generateLevel(1);
    final blocked = board.sticks.firstWhere(
      (s) => ArrowPuzzleService.isBlocked(board, {}, s),
    );
    final removed = <int>{};
    while (ArrowPuzzleService.isBlocked(board, removed, blocked)) {
      removed.add(ArrowPuzzleService.freeStick(board, removed)!.id);
    }
    expect(removed, isNotEmpty);
    expect(removed, isNot(contains(blocked.id)));
  });

  test('completing a level rewards once and unlocks the next level', () async {
    expect(await ArrowPuzzleService.completeLevel(2), isFalse);
    expect(await ArrowPuzzleService.completeLevel(1), isTrue);
    expect(await ArrowPuzzleService.completeLevel(1), isFalse);
    expect(
      await PointService.getTotalPoints(),
      ArrowPuzzleService.rewardPerLevel,
    );
    final completed = await ArrowPuzzleService.loadCompletedLevels();
    expect(ArrowPuzzleService.isUnlocked(2, completed), isTrue);
    expect(ArrowPuzzleService.isUnlocked(3, completed), isFalse);
  });

  Future<void> tapHead(WidgetTester tester, ArrowStick stick, int cols) async {
    final board = tester.getRect(
      find.byKey(const ValueKey('arrow-puzzle-board')),
    );
    final cell = board.width / (cols - 1 + 1.2);
    await tester.tapAt(
      board.topLeft +
          Offset((stick.head.$2 + 0.6) * cell, (stick.head.$1 + 0.6) * cell),
    );
  }

  testWidgets('blocked taps cost lives, free taps clear the level', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: ArrowPuzzleScreen()));
    await tester.pumpAndSettle();
    final board = ArrowPuzzleService.generateLevel(1);
    final blocked = board.sticks.firstWhere(
      (s) => ArrowPuzzleService.isBlocked(board, {}, s),
    );

    await tapHead(tester, blocked, board.cols);
    await tester.pump();
    expect(find.byIcon(Icons.favorite_rounded), findsNWidgets(2));
    expect(find.byIcon(Icons.favorite_border_rounded), findsOneWidget);
    await tester.pumpAndSettle();

    final removed = <int>{};
    while (removed.length < board.sticks.length) {
      final next = ArrowPuzzleService.freeStick(board, removed)!;
      await tapHead(tester, next, board.cols);
      removed.add(next.id);
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
    }
    await tester.pumpAndSettle();
    expect(find.text('Level 1 complete!'), findsOneWidget);
    expect(
      await PointService.getTotalPoints(),
      ArrowPuzzleService.rewardPerLevel,
    );
    expect(find.byIcon(Icons.favorite_rounded), findsNWidgets(2));

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Level 2/500'), findsOneWidget);
    expect(find.byIcon(Icons.favorite_rounded), findsNWidgets(3));
  });

  testWidgets('running out of lives offers a retry of the same level', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: ArrowPuzzleScreen()));
    await tester.pumpAndSettle();
    final board = ArrowPuzzleService.generateLevel(1);
    final blocked = board.sticks.firstWhere(
      (s) => ArrowPuzzleService.isBlocked(board, {}, s),
    );
    for (var i = 0; i < ArrowPuzzleService.livesFor(1); i++) {
      await tapHead(tester, blocked, board.cols);
      await tester.pump(const Duration(milliseconds: 500));
    }
    await tester.pumpAndSettle();
    expect(find.text('Out of Lives'), findsOneWidget);
    await tester.tap(find.text('Try Again'));
    await tester.pumpAndSettle();
    expect(find.text('Level 1/500'), findsOneWidget);
    expect(find.byIcon(Icons.favorite_rounded), findsNWidgets(3));
  });

  testWidgets(
    'hints highlight distinct free arrows and charge at most five times per level',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'total_points': 120,
        'arrow_puzzle_selected_level_v1': 101,
        'arrow_puzzle_completed_levels_v1': ['100'],
      });
      await tester.pumpWidget(const MaterialApp(home: ArrowPuzzleScreen()));
      await tester.pumpAndSettle();
      final board = ArrowPuzzleService.generateLevel(101);
      final removed = <int>{};
      final hinted = <int>{};
      final bulb = find.widgetWithIcon(
        IconButton,
        Icons.lightbulb_outline_rounded,
      );
      for (var used = 1; used <= 5; used++) {
        var free = ArrowPuzzleService.freeStick(
          board,
          removed,
          alreadyHinted: hinted,
        );
        while (free == null) {
          final played = ArrowPuzzleService.freeStick(board, removed)!;
          await tapHead(tester, played, board.cols);
          removed.add(played.id);
          await tester.pumpAndSettle();
          free = ArrowPuzzleService.freeStick(
            board,
            removed,
            alreadyHinted: hinted,
          );
        }
        await tester.tap(bulb);
        await tester.pumpAndSettle();
        hinted.add(free.id);
        expect((await ArrowPuzzleService.loadHints())[101], hinted);
        expect(await PointService.getTotalPoints(), 120 - used * 20);
        final art = find.descendant(
          of: find.byKey(const ValueKey('arrow-puzzle-board')),
          matching: find.byType(CustomPaint),
        );
        expect(
          art,
          paints..something(
            (method, arguments) =>
                method == #drawPath &&
                (arguments.last as Paint).color.toARGB32() == 0xFFFFD54F,
          ),
        );
      }
      expect(tester.widget<IconButton>(bulb).onPressed, isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(const MaterialApp(home: ArrowPuzzleScreen()));
      await tester.pumpAndSettle();
      expect(tester.widget<IconButton>(bulb).onPressed, isNull);
      expect(await PointService.getTotalPoints(), 20);
    },
  );

  testWidgets('failed hint costs nothing and the board can zoom in and out', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: ArrowPuzzleScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.lightbulb_outline_rounded));
    await tester.pumpAndSettle();
    expect(await ArrowPuzzleService.loadHints(), isEmpty);
    expect(await PointService.getTotalPoints(), 0);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    final viewer = tester.widget<InteractiveViewer>(
      find.byType(InteractiveViewer),
    );
    await tester.tap(find.byIcon(Icons.zoom_in));
    await tester.pumpAndSettle();
    expect(viewer.transformationController!.value.getMaxScaleOnAxis(), 1.5);
    await tester.tap(find.byIcon(Icons.zoom_out));
    await tester.pumpAndSettle();
    expect(viewer.transformationController!.value, Matrix4.identity());
  });
}
