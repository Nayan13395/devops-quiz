import 'dart:convert';

import 'package:devops_quiz/screens/chess_screen.dart';
import 'package:devops_quiz/screens/connect_four_screen.dart';
import 'package:devops_quiz/screens/snake_ladders_screen.dart';
import 'package:devops_quiz/screens/tic_tac_toe_screen.dart';
import 'package:devops_quiz/services/chess_save_service.dart';
import 'package:devops_quiz/services/point_service.dart';
import 'package:devops_quiz/services/snake_ladders_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> open(WidgetTester tester, Widget game) async {
    await tester.pumpWidget(MaterialApp(home: game));
    await tester.pumpAndSettle();
  }

  Future<void> toggle(WidgetTester tester, int seat) async {
    final control = find.byKey(ValueKey('auto-seat-$seat'));
    await tester.ensureVisible(control);
    await tester.tap(control);
    await tester.pump();
  }

  testWidgets('Connect Four cancels a pending red move and waits for yellow', (
    tester,
  ) async {
    await open(tester, const ConnectFourScreen());
    await toggle(tester, 0);
    await toggle(tester, 0);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Red to move'), findsOneWidget);
    await toggle(tester, 0);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Yellow to move'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Yellow to move'), findsOneWidget);
  });

  testWidgets('Snakes and Ladders Auto rolls again on six then yields', (
    tester,
  ) async {
    final rolls = [6, 2];
    await open(tester, SnakeLaddersScreen(diceRoller: () => rolls.removeAt(0)));
    await toggle(tester, 0);
    await tester.pump(const Duration(seconds: 1));
    expect((await SnakeLaddersService.load())!.currentPlayer, 0);
    await tester.pump(const Duration(seconds: 1));
    final saved = (await SnakeLaddersService.load())!;
    expect(saved.currentPlayer, 1);
    expect(saved.autoSeats, {0});
    await tester.pump(const Duration(seconds: 1));
    expect(rolls, isEmpty);
  });

  testWidgets('Chess Auto plays one legal white move in a local match', (
    tester,
  ) async {
    await open(tester, const ChessScreen());
    await tester.tap(find.text('2 players'));
    await tester.pumpAndSettle();
    await toggle(tester, 0);
    await tester.pump(const Duration(milliseconds: 1250));
    await tester.pump(const Duration(seconds: 2));
    final saved = (await ChessSaveService.load())!;
    expect(saved.againstComputer, isFalse);
    expect(saved.game.history, hasLength(1));
    expect(saved.autoSeats, {0});
  });

  testWidgets('Tic-Tac-Toe restores both Auto seats and stops at game end', (
    tester,
  ) async {
    await open(tester, const TicTacToeScreen());
    await tester.tap(find.text('2 players'));
    await tester.pumpAndSettle();
    await toggle(tester, 0);
    await toggle(tester, 1);
    await tester.pumpWidget(const SizedBox.shrink());
    await open(tester, const TicTacToeScreen());
    for (var turn = 0; turn < 10; turn++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    final prefs = await SharedPreferences.getInstance();
    const key = 'tic_tac_toe_saved_game_v1';
    final snapshot = prefs.getString(key)!;
    final saved = jsonDecode(snapshot) as Map<String, dynamic>;
    expect(saved['autoSeats'], [0, 1]);
    expect(saved['xWins'] + saved['oWins'] + saved['draws'], 1);
    await tester.pump(const Duration(seconds: 2));
    expect(prefs.getString(key), snapshot);
    expect(await PointService.getTotalPoints(), 0);
  });
}
