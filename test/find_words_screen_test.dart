import 'package:devops_quiz/screens/find_words_screen.dart';
import 'package:devops_quiz/services/find_words_level_service.dart';
import 'package:devops_quiz/services/leaderboard_service.dart';
import 'package:devops_quiz/services/point_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('hints cost 20 immediately and cannot overdraw', (tester) async {
    SharedPreferences.setMockInitialValues({
      'total_points': 20,
      'game_sound_enabled': false,
    });
    await tester.pumpWidget(const MaterialApp(home: FindWordsScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Hint · −20 pts'));
    await tester.pumpAndSettle();
    expect(await PointService.getTotalPoints(), 0);
    expect(find.textContaining('Look for '), findsOneWidget);
    expect(find.text('+100 pts'), findsOneWidget);
    await tester.tap(find.byTooltip('Hint · −20 pts'));
    await tester.pumpAndSettle();
    expect(find.text('You need 20 points to use a hint.'), findsOneWidget);
    expect(await PointService.getTotalPoints(), 0);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('dragging across a hidden word finds it', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MaterialApp(home: FindWordsScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Level 1/500'), findsOneWidget);
    final puzzle = FindWordsLevelService.create(1);
    final word = puzzle.words.first;
    final path = puzzle.wordPaths[word]!;
    final start = tester.getCenter(
      find.byKey(ValueKey('find-words-cell-${path.first}')),
    );
    final end = tester.getCenter(
      find.byKey(ValueKey('find-words-cell-${path.last}')),
    );

    final gesture = await tester.startGesture(start);
    await gesture.moveTo(end);
    await gesture.up();
    await tester.pumpAndSettle();

    expect(find.text('Found $word'), findsOneWidget);
  });

  testWidgets('board fits phone, landscape, and desktop viewports', (
    tester,
  ) async {
    for (final size in [
      const Size(320, 568),
      const Size(844, 390),
      const Size(1280, 800),
    ]) {
      SharedPreferences.setMockInitialValues({});
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      await tester.pumpWidget(const MaterialApp(home: FindWordsScreen()));
      await tester.pumpAndSettle();

      expect(find.text('Level 1/500'), findsOneWidget, reason: '$size');
      expect(tester.takeException(), isNull, reason: '$size');
      await tester.pumpWidget(const SizedBox.shrink());
    }
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  testWidgets('first clear adds its reward to points and leaderboard once', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'total_points': 20,
      'game_sound_enabled': false,
    });
    await tester.pumpWidget(const MaterialApp(home: FindWordsScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Hint · −20 pts'));
    await tester.pumpAndSettle();
    expect(await PointService.getTotalPoints(), 0);

    final puzzle = FindWordsLevelService.create(1);
    for (final word in puzzle.words) {
      final path = puzzle.wordPaths[word]!;
      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(ValueKey('find-words-cell-${path.first}'))),
      );
      await gesture.moveTo(
        tester.getCenter(find.byKey(ValueKey('find-words-cell-${path.last}'))),
      );
      await gesture.up();
      await tester.pumpAndSettle();
    }

    expect(find.text('Level 1 complete!'), findsOneWidget);
    const reward = 100;
    expect(await PointService.getTotalPoints(), reward);
    final history = await LeaderboardService().getLeaderboard();
    expect(history, hasLength(1));
    expect(history.single['points'], reward);
    await tester.pumpAndSettle();
    expect(await PointService.getTotalPoints(), reward);
  });

  testWidgets(
    'pantry checkpoint highlights found words and advances to a normal level',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'find_words_completed_levels_v1': 9,
        'game_sound_enabled': false,
      });
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(const MaterialApp(home: FindWordsScreen()));
      await tester.pumpAndSettle();
      final checklist = find.byKey(
        const ValueKey('find-words-pantry-checklist'),
      );
      for (final size in [const Size(844, 390), const Size(320, 568)]) {
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        expect(checklist, findsOneWidget);
        expect(find.text('Level 10/500'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
      final puzzle = FindWordsLevelService.create(10);
      for (final word in puzzle.words) {
        final path = puzzle.wordPaths[word]!;
        final firstCell = find.byKey(ValueKey('find-words-cell-${path.first}'));
        final swipe = await tester.startGesture(tester.getCenter(firstCell));
        await swipe.moveTo(
          tester.getCenter(
            find.byKey(ValueKey('find-words-cell-${path.last}')),
          ),
        );
        await swipe.up();
        await tester.pumpAndSettle();
        if (word == puzzle.words.first) {
          final style =
              tester.widget<DecoratedBox>(firstCell).decoration
                  as ShapeDecoration;
          expect(style.shape, isA<StarBorder>());
          expect(style.color, const Color(0xFF286B36));
          expect(
            find.descendant(
              of: checklist,
              matching: find.byIcon(Icons.pentagon),
            ),
            findsOneWidget,
          );
        }
      }
      expect(find.text('Level 10 complete!'), findsOneWidget);
      expect(await PointService.getTotalPoints(), 100);
      expect(
        (await SharedPreferences.getInstance()).getInt(
          'find_words_completed_levels_v1',
        ),
        10,
      );
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(FilledButton),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Level 11/500'), findsOneWidget);
      expect(checklist, findsNothing);
    },
  );
}
