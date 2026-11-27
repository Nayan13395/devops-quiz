import 'package:devops_quiz/app_localization_delegates.dart';
import 'package:devops_quiz/l10n/app_localizations.dart';
import 'package:devops_quiz/screens/maze_screen.dart';
import 'package:devops_quiz/services/maze_level.dart';
import 'package:devops_quiz/services/leaderboard_service.dart';
import 'package:devops_quiz/services/point_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test(
    'all 100 mazes are distinct, connected and have reversible passages',
    () {
      final layouts = <String>{};
      var previousLength = 0;
      for (var number = 1; number <= MazeLevel.count; number++) {
        final maze = MazeLevel(number);
        final seen = {maze.start};
        final distance = {maze.start: 0};
        final pending = [maze.start];
        while (pending.isNotEmpty) {
          final cell = pending.removeLast();
          for (final move in MazeMove.values) {
            final next = maze.step(cell, move);
            if (next == null) continue;
            expect(maze.step(next, move.opposite), cell);
            if (seen.add(next)) {
              distance[next] = distance[cell]! + 1;
              pending.add(next);
            }
          }
        }
        expect(seen, contains(maze.goal), reason: 'Level $number');
        expect(distance[maze.goal], greaterThanOrEqualTo(previousLength), reason: 'Level $number');
        previousLength = distance[maze.goal]!;
        expect(seen.length, maze.passages.length);
        expect(layouts.add(maze.passages.toString()), isTrue);
      }
      expect(layouts, hasLength(100));
    },
  );

  testWidgets('reaching the app icon unlocks the next campaign level', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const app = MaterialApp(
      locale: Locale('es'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: appLocalizationDelegates,
      home: MazeScreen(),
    );
    final text = lookupAppLocalizations(const Locale('es'));
    for (final locale in AppLocalizations.supportedLocales) {
      final strings = lookupAppLocalizations(locale);
      expect(strings.gameUiMaze, isNotEmpty);
      expect(strings.gameUiMazeGoal, isNotEmpty);
    }
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
    expect(find.text('Laberinto'), findsOneWidget);
    await tester.tap(find.byTooltip(text.gameUiLevels));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<FilledButton>(find.byKey(const ValueKey('maze-level-2')))
          .onPressed,
      isNull,
    );
    await tester.tap(find.byKey(const ValueKey('maze-level-1')));
    await tester.pumpAndSettle();
    for (final (number, replay) in [(1, false), (1, true), (2, false), (3, false)]) {
      if (replay) {
        await tester.tap(find.byTooltip(text.gameUiLevels));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('maze-level-1')));
        await tester.pumpAndSettle();
      }
      final maze = MazeLevel(number);
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Image &&
              widget.image == const AssetImage('assets/icon/app_icon.png'),
        ),
        findsNWidgets(maze.style == MazeStyle.circular ? 2 : 1),
      );
      final back = <int, MazeMove>{};
      final pending = [maze.start];
      while (pending.isNotEmpty && !back.containsKey(maze.goal)) {
        final cell = pending.removeLast();
        for (final move in MazeMove.values) {
          final next = maze.step(cell, move);
          if (next == null || next == maze.start || back.containsKey(next))
            continue;
          back[next] = move;
          pending.add(next);
        }
      }
      final route = <MazeMove>[];
      for (var cell = maze.goal; cell != maze.start;) {
        final move = back[cell]!;
        route.add(move);
        cell = maze.step(cell, move.opposite)!;
      }
      var cell = maze.start;
      for (final move in route.reversed) {
        cell = maze.step(cell, move)!;
        if (maze.style != MazeStyle.circular) {
          final board = tester.getRect(find.byType(AspectRatio));
          await tester.tapAt(
            board.topLeft +
                Offset(
                  board.width *
                      (.05 + .90 * (cell % maze.columns + .5) / maze.columns),
                  board.height *
                      (.06 + .88 * (cell ~/ maze.columns + .5) / maze.rows),
                ),
          );
        } else {
          await tester.sendKeyEvent(switch (move) {
            MazeMove.left => LogicalKeyboardKey.arrowLeft,
            MazeMove.up => LogicalKeyboardKey.arrowUp,
            MazeMove.down => LogicalKeyboardKey.arrowDown,
            MazeMove.right => LogicalKeyboardKey.arrowRight,
          });
        }
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(find.text(text.gameUiLevelComplete('$number')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text(text.gameUiYouEarnedPoints('100')),
        ),
        replay ? findsNothing : findsOneWidget,
      );
      expect(find.widgetWithIcon(FilledButton, Icons.arrow_forward_rounded), findsOneWidget);
      expect(await PointService.getTotalPoints(), number * 100);
      expect((await LeaderboardService().getLeaderboard()).single['points'], number * 100);
      expect((await PointService.getEarnedPoints())[PointSource.game], number * 100);
      await tester.tap(find.text(text.next));
      await tester.pumpAndSettle();
    }
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
    expect(find.text(text.gameUiLevel('4', '100')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
