import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:devops_quiz/l10n/app_localizations.dart';
import 'package:devops_quiz/widgets/game_background.dart';
import 'package:devops_quiz/screens/arrow_puzzle_screen.dart';
import 'package:devops_quiz/screens/chess_screen.dart';
import 'package:devops_quiz/screens/cloud_2048_screen.dart';
import 'package:devops_quiz/screens/command_match_screen.dart';
import 'package:devops_quiz/screens/connect_four_screen.dart';
import 'package:devops_quiz/screens/find_words_screen.dart';
import 'package:devops_quiz/screens/higher_lower_screen.dart';
import 'package:devops_quiz/screens/jigsaw_puzzle_screen.dart';
import 'package:devops_quiz/screens/lucky_slot_screen.dart';
import 'package:devops_quiz/screens/ludo_game_screen.dart';
import 'package:devops_quiz/screens/memory_match_screen.dart';
import 'package:devops_quiz/screens/mystery_deal_screen.dart';
import 'package:devops_quiz/screens/pipeline_connect_screen.dart';
import 'package:devops_quiz/screens/port_master_screen.dart';
import 'package:devops_quiz/screens/scratch_card_screen.dart';
import 'package:devops_quiz/screens/snake_ladders_screen.dart';
import 'package:devops_quiz/screens/spin_wheel_screen.dart';
import 'package:devops_quiz/screens/spot_the_difference_screen.dart';
import 'package:devops_quiz/screens/tic_tac_toe_screen.dart';
import 'package:devops_quiz/screens/true_false_blitz_screen.dart';
import 'package:devops_quiz/screens/word_guess_levels_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'jigsaw_puzzle_test.dart' show pumpArtwork;
import 'spot_the_difference_game_test.dart' show pumpPictures;

Future<void> finishLoading(WidgetTester tester, String game) async {
  for (int frame = 0; frame < 60; frame++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  if (game == 'Jigsaw Puzzle') {
    await pumpArtwork(tester);
    expect(find.byKey(const ValueKey('jigsaw-board')), findsOneWidget);
  }
  if (game == 'Spot the Difference') await pumpPictures(tester);
  final background = find.byType(GameBackground);
  if (background.evaluate().isNotEmpty) {
    await tester.runAsync(
      () => precacheImage(
        const AssetImage(GameBackground.logoAsset),
        tester.element(background.first),
      ),
    );
    await tester.pump();
  }
  expect(find.byType(CircularProgressIndicator), findsNothing, reason: game);
}

void expectDesktopFit(WidgetTester tester, String game) {
  expect(tester.takeException(), isNull, reason: game);
  expect(find.byType(GameBackground), findsOneWidget, reason: game);
  final scrolling = <String>[];
  for (final scrollable in tester.stateList<ScrollableState>(
    find.byType(Scrollable),
  )) {
    final position = scrollable.position;
    if (axisDirectionToAxis(position.axisDirection) == Axis.vertical &&
        position.maxScrollExtent > 1) {
      scrolling.add('${position.runtimeType}: ${position.maxScrollExtent}');
    }
  }
  expect(scrolling, isEmpty, reason: game);
  final viewport =
      Offset.zero & (tester.view.physicalSize / tester.view.devicePixelRatio);
  for (final element
      in find
          .byWidgetPredicate(
            (widget) =>
                widget is ButtonStyleButton ||
                widget is IconButton ||
                widget is GridView ||
                widget is InkWell ||
                widget.key == const ValueKey('difference-image-left') ||
                widget.key == const ValueKey('difference-image-right'),
          )
          .evaluate()) {
    final rect = tester.getRect(find.byWidget(element.widget));
    expect(
      viewport.inflate(1).contains(rect.topLeft),
      isTrue,
      reason: '$game: ${element.widget.runtimeType} top',
    );
    expect(
      viewport.inflate(1).contains(rect.bottomRight),
      isTrue,
      reason: '$game: ${element.widget.runtimeType} bottom',
    );
  }
}

Widget desktopApp(Widget screen, double textScale) => MaterialApp(
  theme: ThemeData(platform: TargetPlatform.windows),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(textScaler: TextScaler.linear(textScale)),
    child: child!,
  ),
  home: screen,
);

void main() {
  const games = <String, Widget>{
    'Spin Wheel': SpinWheelScreen(),
    'Scratch Card': ScratchCardScreen(),
    'Lucky Slots': LuckySlotScreen(),
    'Mystery Deal': MysteryDealScreen(),
    'Memory Match': MemoryMatchScreen(),
    'Word Guess': WordGuessLevelsScreen(),
    'Find Words': FindWordsScreen(),
    'Higher or Lower': HigherLowerScreen(),
    'True or False': TrueFalseBlitzScreen(),
    'Command Match': CommandMatchScreen(),
    'Port Master': PortMasterScreen(),
    'Tic Tac Toe': TicTacToeScreen(),
    'Connect Four': ConnectFourScreen(),
    'Ludo': LudoGameScreen(),
    'Chess': ChessScreen(),
    'Snake and Ladders': SnakeLaddersScreen(),
    'Jigsaw Puzzle': JigsawPuzzleScreen(),
    'Spot the Difference': SpotTheDifferenceScreen(),
    'Pipeline Connect': PipelineConnectScreen(),
    'Cloud 2048': Cloud2048Screen(),
    'Arrow Puzzle': ArrowPuzzleScreen(),
  };

  for (final size in [const Size(390, 844), const Size(1280, 720)]) {
    testWidgets('shared game backdrop paints logo squares at $size', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      const captureKey = ValueKey('game-background-capture');
      await tester.pumpWidget(
        const MaterialApp(
          home: RepaintBoundary(
            key: captureKey,
            child: GameBackground(child: SizedBox.expand()),
          ),
        ),
      );
      await tester.runAsync(
        () => precacheImage(
          const AssetImage(GameBackground.logoAsset),
          tester.element(find.byType(GameBackground)),
        ),
      );
      await tester.pumpAndSettle();
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(captureKey),
      );
      final pixels = await tester.runAsync(() async {
        final image = await boundary.toImage();
        try {
          final rgba = await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          );
          if (const bool.fromEnvironment('CAPTURE_GAME_BACKGROUNDS')) {
            final png = await image.toByteData(format: ui.ImageByteFormat.png);
            final file = File(
              'build/game_background_${size.width.toInt()}x${size.height.toInt()}.png',
            );
            await file.parent.create(recursive: true);
            await file.writeAsBytes(png!.buffer.asUint8List());
          }
          return rgba;
        } finally {
          image.dispose();
        }
      });
      expect(pixels, isNotNull);
      final step = math.max(56.0, size.shortestSide / 5);
      final centre = step * 2;
      final radius = step * 0.22;
      int brightLogoPixels = 0;
      for (int row = (centre - radius).ceil(); row < centre + radius; row++) {
        for (
          int column = (centre - radius).ceil();
          column < centre + radius;
          column++
        ) {
          final offset = (row * size.width.toInt() + column) * 4;
          if (pixels!.getUint8(offset) > 70 &&
              pixels.getUint8(offset + 2) > 120) {
            brightLogoPixels++;
          }
        }
      }
      expect(
        brightLogoPixels,
        greaterThan(5),
        reason: 'The logo must be painted inside a background square.',
      );
      expect(tester.takeException(), isNull);
    });
  }

  for (final entry in games.entries) {
    testWidgets('${entry.key} uses the shared background on a phone', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({'game_sound_enabled': false});
      await tester.pumpWidget(desktopApp(entry.value, 1));
      await finishLoading(tester, entry.key);
      expect(find.byType(GameBackground), findsOneWidget);
      expect(tester.takeException(), isNull, reason: entry.key);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });
  }

  for (final size in [
    const Size(1280, 720),
    const Size(1366, 768),
    const Size(1920, 1080),
  ]) {
    for (final textScale in [1.0, 1.3]) {
      for (final entry in games.entries) {
        testWidgets(
          '${entry.key} fits desktop without vertical scrolling at $size / $textScale',
          (tester) async {
            tester.view.devicePixelRatio = 1;
            tester.view.physicalSize = size;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);
            SharedPreferences.setMockInitialValues({
              'game_sound_enabled': false,
            });
            await tester.pumpWidget(desktopApp(entry.value, textScale));
            await finishLoading(tester, entry.key);
            expectDesktopFit(tester, entry.key);
            if (entry.key == 'True or False') {
              final start = find.widgetWithText(FilledButton, 'Start');
              expect(start, findsOneWidget);
              expect(tester.widget<FilledButton>(start).onPressed, isNotNull);
              await tester.tap(start);
              await tester.pump();
              expectDesktopFit(tester, 'True or False active round');
              await tester.tap(find.widgetWithText(FilledButton, 'True'));
              await tester.pump(const Duration(milliseconds: 250));
              expectDesktopFit(tester, 'True or False after answering');
            }
            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pump();
          },
        );
      }
    }
  }

  for (final size in [const Size(390, 844), const Size(430, 932)]) {
    for (final textScale in [1.0, 1.3]) {
      testWidgets('Command Match fills phone height at $size / $textScale', (
        tester,
      ) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        tester.view.padding = const FakeViewPadding(bottom: 24);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPadding);
        SharedPreferences.setMockInitialValues({'game_sound_enabled': false});
        await tester.pumpWidget(
          desktopApp(const CommandMatchScreen(), textScale),
        );
        await finishLoading(tester, 'Command Match');
        final tiles = find.byWidgetPredicate(
          (widget) =>
              widget is InkWell &&
              widget.key is ValueKey<String> &&
              (widget.key! as ValueKey<String>).value.startsWith(
                'command-match-',
              ),
        );
        expect(tiles, findsNWidgets(10));
        final rects = [
          for (final tile in tiles.evaluate())
            tester.getRect(find.byWidget(tile.widget)),
        ];
        final bottom = rects.map((rect) => rect.bottom).reduce(math.max);
        final scroll = tester.state<ScrollableState>(find.byType(Scrollable));
        expect(
          bottom,
          closeTo(size.height - 24 - 26 + scroll.position.maxScrollExtent, 1),
        );
        for (final rect in rects) {
          expect(rect.height, closeTo(rects.first.height, 1));
          expect(rect.height, greaterThan(64));
        }
        if (textScale == 1.0) expectDesktopFit(tester, 'Command Match mobile');
        expect(tester.takeException(), isNull);

        final command = CommandMatchScreen.commandPairs
            .firstWhere(
              (pair) => find
                  .byKey(ValueKey('command-match-command-${pair.$1}'))
                  .evaluate()
                  .isNotEmpty,
            )
            .$1;
        await tester.ensureVisible(
          find.byKey(ValueKey('command-match-command-$command')),
        );
        await tester.tap(
          find.byKey(ValueKey('command-match-command-$command')),
        );
        await tester.pump();
        await tester.ensureVisible(
          find.byKey(ValueKey('command-match-meaning-$command')),
        );
        await tester.tap(
          find.byKey(ValueKey('command-match-meaning-$command')),
        );
        await tester.pump();
        expect(find.text('⭐ 10'), findsOneWidget);
        if (textScale == 1.0)
          expectDesktopFit(tester, 'Command Match mobile after matching');
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('Command Match scrolls when mobile text needs more room', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({'game_sound_enabled': false});
    await tester.pumpWidget(desktopApp(const CommandMatchScreen(), 1.8));
    await finishLoading(tester, 'Command Match');
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable));
    expect(scroll.position.maxScrollExtent, greaterThan(0));
    final tiles = find.byWidgetPredicate(
      (widget) =>
          widget is InkWell &&
          widget.key is ValueKey<String> &&
          (widget.key! as ValueKey<String>).value.startsWith('command-match-'),
    );
    expect(tiles, findsNWidgets(10));
    for (final element in tiles.evaluate()) {
      final tile = find.byWidget(element.widget);
      final text = find.descendant(of: tile, matching: find.byType(Text));
      final tileRect = tester.getRect(tile);
      final textRect = tester.getRect(text);
      expect(tileRect.contains(textRect.topLeft), isTrue);
      expect(tileRect.contains(textRect.bottomRight), isTrue);
    }
    await tester.ensureVisible(tiles.last);
    await tester.pumpAndSettle();
    expect(tester.getRect(tiles.last).bottom, lessThanOrEqualTo(568));
    expect(tester.takeException(), isNull);
  });

  final laterLevels = <String, Map<String, Object>>{
    'Memory Match': {'memory_match_highest_unlocked_level_v1': 100},
    'Word Guess': {'word_guess_completed_levels_v2': 499},
    'Find Words': {'find_words_completed_levels_v1': 499},
    'Pipeline Connect': {
      'pipeline_selected_level_v1': 100,
      'pipeline_completed_levels_v1': [
        for (int level = 1; level < 100; level++) '$level',
      ],
    },
    'Arrow Puzzle': {
      'arrow_puzzle_selected_level_v1': 100,
      'arrow_puzzle_completed_levels_v1': [
        for (int level = 1; level < 100; level++) '$level',
      ],
    },
    'Jigsaw Puzzle': {
      'jigsaw_selected_level_v3': 300,
      'jigsaw_completed_levels_v3': [
        for (int level = 1; level < 300; level++) '$level',
      ],
    },
  };
  for (final entry in laterLevels.entries) {
    testWidgets('${entry.key} dense level fits short desktop', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1280, 720);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({
        'game_sound_enabled': false,
        ...entry.value,
      });
      await tester.pumpWidget(desktopApp(games[entry.key]!, 1.3));
      await finishLoading(tester, entry.key);
      expectDesktopFit(tester, '${entry.key} dense level');
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });
  }
}
