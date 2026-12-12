import 'dart:ui' as ui;

import 'package:devops_quiz/screens/games_screen.dart';
import 'package:devops_quiz/screens/jigsaw_puzzle_screen.dart';
import 'package:devops_quiz/services/jigsaw_board.dart';
import 'package:devops_quiz/services/jigsaw_puzzle_service.dart';
import 'package:devops_quiz/services/point_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void setJigsawPreferences([Map<String, Object> values = const {}]) {
  SharedPreferences.setMockInitialValues({
    'game_sound_enabled': false,
    ...values,
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'Jigsaw uses all 300 dedicated source images',
    () async {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      final assets = JigsawPuzzleService.artworkAssets;
      expect(assets, hasLength(300));
      expect(assets.toSet(), hasLength(300));
      expect(
        assets,
        orderedEquals([
          for (var level = 1; level <= 300; level++)
            'assets/Jigsaw/$level.webp',
        ]),
      );
      for (final asset in assets) {
        expect(manifest.listAssets(), contains(asset));
        final data = await rootBundle.load(asset);
        final codec = await ui.instantiateImageCodec(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        );
        final frame = await codec.getNextFrame();
        expect(frame.image.width, 1536, reason: asset);
        expect(frame.image.height, 1024, reason: asset);
        frame.image.dispose();
        codec.dispose();
      }
      for (var level = 1; level <= JigsawPuzzleService.levelCount; level++) {
        expect(JigsawPuzzleService.artworkFor(level), assets[level - 1]);
      }
      expect(() => JigsawPuzzleService.artworkFor(0), throwsRangeError);
      expect(() => JigsawPuzzleService.artworkFor(301), throwsRangeError);
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );

  test('grids grow from easy to medium and neighbouring edges interlock', () {
    expect(JigsawPuzzleService.gridFor(1), (cols: 3, rows: 2));
    expect(JigsawPuzzleService.gridFor(30), (cols: 3, rows: 2));
    expect(JigsawPuzzleService.gridFor(31), (cols: 4, rows: 3));
    expect(JigsawPuzzleService.gridFor(101), (cols: 5, rows: 4));
    expect(JigsawPuzzleService.gridFor(300), (cols: 6, rows: 4));
    for (final level in [1, 40, 150, 250]) {
      final grid = JigsawPuzzleService.gridFor(level);
      for (var piece = 0; piece < grid.cols * grid.rows; piece++) {
        final edges = JigsawPuzzleService.pieceEdgesFor(level, piece);
        final row = piece ~/ grid.cols;
        final column = piece % grid.cols;
        expect(edges.top == 0, row == 0);
        expect(edges.left == 0, column == 0);
        expect(edges.bottom == 0, row == grid.rows - 1);
        expect(edges.right == 0, column == grid.cols - 1);
        if (column < grid.cols - 1) {
          final next = JigsawPuzzleService.pieceEdgesFor(level, piece + 1);
          expect(edges.right, -next.left, reason: 'L$level piece $piece');
        }
        if (row < grid.rows - 1) {
          final below = JigsawPuzzleService.pieceEdgesFor(
            level,
            piece + grid.cols,
          );
          expect(edges.bottom, -below.top, reason: 'L$level piece $piece');
        }
      }
    }
  });

  test('dropping a piece beside its true neighbour joins and snaps them', () {
    final board = JigsawBoardModel(cols: 3, rows: 2, aspect: 1.5);
    board.setGroupOffset(0, const Offset(0.5, 0.4));
    board.setGroupOffset(2, const Offset(0.9, 0.9));
    board.setGroupOffset(4, const Offset(-0.3, 0.2));
    board.setGroupOffset(5, const Offset(0.5, 0.4));

    expect(board.drop(4, tolerance: 0.05).joined, isFalse);
    // Pieces 0 and 5 are not neighbours, so equal offsets alone do not join.
    expect(board.drop(5, tolerance: 0.05).joined, isFalse);

    board.setGroupOffset(1, const Offset(0.52, 0.41));
    board.setGroupOffset(2, const Offset(0.5, 0.4));
    final near = board.drop(1, tolerance: 0.05);
    expect(near.joined, isTrue);
    // Piece 1 snaps onto piece 0, which then also reaches pieces 2 and 5.
    expect(board.membersOf(near.group), {0, 1, 2, 5});
    expect(board.offsetOf(near.group), const Offset(0.5, 0.4));
    expect(board.isSolved, isFalse);
  });

  test('the puzzle is finished once every piece is in one group', () {
    final board = JigsawBoardModel(cols: 3, rows: 2, aspect: 1.5);
    for (var group = 0; group < board.pieceCount; group++) {
      board.setGroupOffset(group, const Offset(0.1, 0.2));
    }
    for (var piece = 0; piece < board.pieceCount; piece++) {
      board.drop(board.groupOf(piece), tolerance: 0.01);
    }
    expect(board.isSolved, isTrue);
    expect(board.membersOf(board.groupOf(0)), hasLength(6));
  });

  test(
    'jigsaw levels unlock in order and reward each completion once',
    () async {
      setJigsawPreferences();
      expect(await JigsawPuzzleService.completeLevel(2), isFalse);
      expect(await JigsawPuzzleService.completeLevel(1), isTrue);
      expect(
        await PointService.getTotalPoints(),
        JigsawPuzzleService.rewardPerLevel,
      );
      expect(await JigsawPuzzleService.completeLevel(1), isFalse);
      expect(await JigsawPuzzleService.completeLevel(2), isTrue);
      expect(
        await PointService.getTotalPoints(),
        2 * JigsawPuzzleService.rewardPerLevel,
      );
      expect(await JigsawPuzzleService.loadCompletedLevels(), {1, 2});
    },
  );

  test('old jigsaw progress is reset for the replacement artwork', () async {
    setJigsawPreferences({
      'jigsaw_completed_levels_v1': [for (var n = 1; n <= 170; n++) '$n'],
      'jigsaw_selected_level_v1': 170,
      'jigsaw_completed_levels_v2': [for (var n = 1; n <= 100; n++) '$n'],
      'jigsaw_selected_level_v2': 100,
      'total_points': 17000,
    });
    expect(await JigsawPuzzleService.loadCompletedLevels(), isEmpty);
    expect(await JigsawPuzzleService.loadSelectedLevel(), 1);
    expect(await PointService.getTotalPoints(), 17000);
  });

  testWidgets('Jigsaw Puzzle is searchable and opens the loose-piece table', (
    tester,
  ) async {
    setJigsawPreferences();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: GamesScreen()));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('games-search')),
      'jigsaw',
    );
    await tester.pumpAndSettle();
    expect(find.text('Jigsaw Puzzle'), findsOneWidget);

    await tester.tap(find.text('Jigsaw Puzzle'));
    await pumpArtwork(tester);
    expect(find.byType(JigsawPuzzleScreen), findsOneWidget);
    expect(find.text('Puzzle 1'), findsOneWidget);
    for (var piece = 0; piece < 6; piece++) {
      expect(find.byKey(ValueKey('jigsaw-piece-$piece')), findsOneWidget);
    }
    expect(find.byKey(const ValueKey('jigsaw-timer')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('dragging every piece onto the picture completes the level', (
    tester,
  ) async {
    setJigsawPreferences();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(412, 760);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(home: JigsawPuzzleScreen()));
    await pumpArtwork(tester);

    const cols = 3;
    const rows = 2;
    final board = tester.getRect(find.byKey(const ValueKey('jigsaw-board')));
    final width = [
      board.width * 0.64,
      board.height * 0.52 * 1.5,
      640.0,
    ].reduce((a, b) => a < b ? a : b);
    final height = width / 1.5;
    final origin =
        board.topLeft +
        Offset((board.width - width) / 2, (board.height - height) / 2);

    expect(find.byKey(const ValueKey('jigsaw-preview')), findsOneWidget);
    for (var piece = 0; piece < cols * rows; piece++) {
      final from = tester.getCenter(
        find.byKey(ValueKey('jigsaw-piece-$piece')),
      );
      final to =
          origin +
          Offset(
            (piece % cols + 0.5) * width / cols,
            (piece ~/ cols + 0.5) * height / rows,
          );
      final gesture = await tester.startGesture(from);
      for (var step = 1; step <= 6; step++) {
        await gesture.moveTo(Offset.lerp(from, to, step / 6)!);
        await tester.pump(const Duration(milliseconds: 16));
      }
      await gesture.up();
      await tester.pump(const Duration(milliseconds: 16));
      if (piece == 0) {
        expect(find.textContaining('1 moves'), findsOneWidget);
      }
    }
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Puzzle 1 complete!'), findsOneWidget);
    expect(
      await PointService.getTotalPoints(),
      JigsawPuzzleService.rewardPerLevel,
    );

    await tester.tap(find.text('Next puzzle'));
    await pumpArtwork(tester);
    expect(find.text('Puzzle 2'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('bridging groups keeps all pieces visible without a timer', (
    tester,
  ) async {
    setJigsawPreferences();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(412, 860);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(home: JigsawPuzzleScreen()));
    await pumpArtwork(tester);
    final picture = tester.getRect(
      find.byKey(const ValueKey('jigsaw-preview')),
    );
    for (final piece in [0, 2, 1]) {
      final tile = find.byKey(ValueKey('jigsaw-piece-$piece'));
      final target =
          picture.topLeft +
          Offset((piece + 0.5) * picture.width / 3, picture.height / 4);
      final drag = await tester.startGesture(tester.getCenter(tile));
      await drag.moveTo(target);
      await drag.up();
      await tester.pump();
      expect(tester.takeException(), isNull);
    }
    expect(find.byKey(const ValueKey('jigsaw-timer')), findsNothing);
    await tester.pump(const Duration(seconds: 4));
    for (var piece = 0; piece < 6; piece++) {
      expect(find.byKey(ValueKey('jigsaw-piece-$piece')), findsOneWidget);
    }
    expect(find.byKey(const ValueKey('jigsaw-timer')), findsNothing);
    expect(find.textContaining('3 moves'), findsOneWidget);
  });

  testWidgets('a piece dropped away from its neighbours does not join them', (
    tester,
  ) async {
    setJigsawPreferences();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(412, 760);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(home: JigsawPuzzleScreen()));
    await pumpArtwork(tester);

    final piece = find.byKey(const ValueKey('jigsaw-piece-3'));
    final before = tester.getTopLeft(piece);
    final gesture = await tester.startGesture(tester.getCenter(piece));
    await gesture.moveBy(const Offset(0, 40));
    await tester.pump(const Duration(milliseconds: 16));
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.text('Puzzle 1 complete!'), findsNothing);
    expect(tester.getTopLeft(piece).dy, greaterThan(before.dy));
  });

  testWidgets('missing artwork shows an error and retry restores the board', (
    tester,
  ) async {
    setJigsawPreferences();
    final asset = JigsawPuzzleService.artworkFor(1);
    final bytes = await rootBundle.load(asset);
    rootBundle.evict(asset);
    var fail = true;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMessageHandler('flutter/assets', (message) async {
      if (const StringCodec().decodeMessage(message) == asset && !fail) {
        return bytes;
      }
      return null;
    });
    addTearDown(() {
      messenger.setMockMessageHandler('flutter/assets', null);
      rootBundle.evict(asset);
    });

    await tester.pumpWidget(const MaterialApp(home: JigsawPuzzleScreen()));
    await pumpArtwork(tester);
    expect(find.text('Unable to load the puzzle picture.'), findsOneWidget);
    expect(find.byKey(const ValueKey('jigsaw-board')), findsNothing);
    fail = false;
    await tester.tap(find.text('Retry'));
    await pumpArtwork(tester);
    expect(find.byKey(const ValueKey('jigsaw-board')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

/// Waits for the real image decode, which fake-async cannot drive.
Future<void> pumpArtwork(WidgetTester tester) async {
  await tester.runAsync(() async {
    final deadline = DateTime.now().add(const Duration(seconds: 10));
    do {
      await tester.pump();
      if (find.byKey(const ValueKey('jigsaw-preview')).evaluate().isNotEmpty ||
          find
              .text('Unable to load the puzzle picture.')
              .evaluate()
              .isNotEmpty) {
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 10));
    } while (DateTime.now().isBefore(deadline));
    throw StateError('Jigsaw artwork did not finish loading');
  });
  await tester.pump(const Duration(milliseconds: 100));
}
