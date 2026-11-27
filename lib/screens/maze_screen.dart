import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/game_localizations.dart';
import '../services/game_rewards.dart';
import '../services/maze_level.dart';
import '../services/point_service.dart';
import '../widgets/game_background.dart';
import '../widgets/level_picker_dialog.dart';

class MazeScreen extends StatefulWidget {
  const MazeScreen({super.key});

  @override
  State<MazeScreen> createState() => _MazeScreenState();
}

class _MazeScreenState extends State<MazeScreen> {
  late MazeLevel maze;
  late int player;
  SharedPreferences? prefs;
  int completed = 0;
  bool finishing = false;
  Offset drag = Offset.zero;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final store = await SharedPreferences.getInstance();
    if (!mounted) return;
    prefs = store;
    completed = (store.getInt('maze_completed_v1') ?? 0).clamp(
      0,
      MazeLevel.count,
    );
    _start(
      (store.getInt('maze_selected_v1') ?? 1).clamp(
        1,
        math.min(completed + 1, MazeLevel.count),
      ),
    );
  }

  void _start(int level) {
    setState(() {
      maze = MazeLevel(level);
      player = maze.start;
      finishing = false;
      drag = Offset.zero;
    });
    prefs!.setInt('maze_selected_v1', level);
  }

  Future<void> _choose() async {
    final level = await showDialog<int>(
      context: context,
      builder: (_) => LevelPickerDialog(
        levelCount: MazeLevel.count,
        currentLevel: maze.number,
        levelKeyPrefix: 'maze',
        isUnlocked: (number) => number <= completed + 1,
        isCompleted: (number) => number <= completed,
      ),
    );
    if (mounted && level != null) _start(level);
  }

  void _move(MazeMove direction) {
    if (finishing || prefs == null) return;
    final next = maze.step(player, direction);
    if (next == null) return;
    setState(() => player = next);
    if (next == maze.goal) _finish();
  }

  Future<void> _finish() async {
    setState(() => finishing = true);
    final firstClear = maze.number > completed;
    if (firstClear) {
      await PointService.addPoints(GameRewards.levelCompletion, source: PointSource.game);
      completed = maze.number;
      await prefs!.setInt('maze_completed_v1', completed);
    }
    if (!mounted) return;
    final text = gameL10n(context);
    final next = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialog) => AlertDialog(
        icon: const Icon(Icons.emoji_events_rounded, size: 42),
        title: Text(text.gameUiLevelComplete('${maze.number}')),
        content: firstClear
            ? Text(
                text.gameUiYouEarnedPoints(GameRewards.levelCompletion.toString()),
                textAlign: TextAlign.center,
              )
            : null,
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(text.gameUiLevels),
          ),
          if (maze.number < MazeLevel.count)
            FilledButton.icon(
              onPressed: () => Navigator.pop(dialog, true),
              icon: const Icon(Icons.arrow_forward_rounded),
              label: Text(text.next),
            ),
        ],
      ),
    );
    if (!mounted) return;
    if (next == true) {
      _start(maze.number + 1);
    } else {
      _start(maze.number);
      if (next == false) await _choose();
    }
  }

  static final keys = {
    LogicalKeyboardKey.arrowUp: MazeMove.up,
    LogicalKeyboardKey.arrowRight: MazeMove.right,
    LogicalKeyboardKey.arrowDown: MazeMove.down,
    LogicalKeyboardKey.arrowLeft: MazeMove.left,
  };

  @override
  Widget build(BuildContext context) {
    final text = gameL10n(context);
    final boardColors = Theme.of(context).colorScheme;
    return GamePage(
      builder: (context) => Scaffold(
        appBar: AppBar(
          title: Text(text.gameUiMaze),
          actions: [
            IconButton(
              tooltip: text.gameUiLevels,
              onPressed: prefs == null || finishing ? null : _choose,
              icon: const Icon(Icons.grid_view_rounded),
            ),
            IconButton(
              tooltip: text.gameUiNewGame,
              onPressed: prefs == null || finishing
                  ? null
                  : () => _start(maze.number),
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: prefs == null
            ? const Center(child: CircularProgressIndicator())
            : SafeArea(
                child: Focus(
                  autofocus: true,
                  onKeyEvent: (_, event) {
                    final move = keys[event.logicalKey];
                    if (move == null || event is KeyUpEvent)
                      return KeyEventResult.ignored;
                    _move(move);
                    return KeyEventResult.handled;
                  },
                  child: Column(
                    children: [
                      Text(
                        text.gameUiLevel(
                          '${maze.number}',
                          '${MazeLevel.count}',
                        ),
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Text(
                          text.gameUiMazeGoal,
                          textAlign: TextAlign.center,
                        ),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: Center(
                            child: AspectRatio(
                              aspectRatio: 1,
                              child: LayoutBuilder(
                                builder: (context, limits) {
                                  final geometry = _MazeGeometry(
                                    maze,
                                    limits.maxWidth,
                                  );
                                  final goal = geometry.center(maze.goal);
                                  final marker = geometry.marker;
                                  return GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTapUp: (tap) {
                                      for (final move in MazeMove.values) {
                                        final target = maze.step(player, move);
                                        if (target != null &&
                                            geometry.cellAt(
                                                  tap.localPosition,
                                                ) ==
                                                target) {
                                          _move(move);
                                          break;
                                        }
                                      }
                                    },
                                    onPanStart: (_) => drag = Offset.zero,
                                    onPanUpdate: (details) {
                                      drag += details.delta;
                                      if (drag.distance <
                                          math.max(12, marker * .6))
                                        return;
                                      MazeMove? best;
                                      double alignment = 0;
                                      for (final move in MazeMove.values) {
                                        final neighbor = maze.neighbor(
                                          player,
                                          move,
                                        );
                                        if (neighbor == null) continue;
                                        final delta =
                                            geometry.center(neighbor) -
                                            geometry.center(player);
                                        final score =
                                            (drag.dx * delta.dx +
                                                drag.dy * delta.dy) /
                                            (drag.distance * delta.distance);
                                        if (score > alignment) {
                                          alignment = score;
                                          best = move;
                                        }
                                      }
                                      if (best != null && alignment > .65)
                                        _move(best);
                                      drag = Offset.zero;
                                    },
                                    child: Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        CustomPaint(
                                          painter: _MazeArt(
                                            geometry,
                                            player,
                                            boardColors,
                                          ),
                                        ),
                                        Positioned(
                                          left: goal.dx - marker / 2,
                                          top: goal.dy - marker / 2,
                                          width: marker,
                                          height: marker,
                                          child: Image.asset(
                                            'assets/icon/app_icon.png',
                                            semanticLabel: text.gameUiMazeGoal,
                                          ),
                                        ),
                                        if (maze.style == MazeStyle.circular)
                                          Center(
                                            child: Image.asset(
                                              GameBackground.logoAsset,
                                              width: geometry.side * .18,
                                              height: geometry.side * .18,
                                              excludeFromSemantics: true,
                                            ),
                                          ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}

class _MazeGeometry {
  const _MazeGeometry(this.maze, this.side);
  final MazeLevel maze;
  final double side;
  double get width => side * .90 / maze.columns;
  double get height => side * .88 / maze.rows;
  double get top => side * .06;
  double get angle => math.pi * 2 / maze.columns;
  double get band => side * .29 / maze.rows;
  double radius(double row) => side * .18 + row * band;
  Offset get origin => Offset(side / 2, side / 2);
  Offset point(double row, double column) => maze.style == MazeStyle.circular
      ? origin + Offset.fromDirection(column * angle - math.pi / 2, radius(row))
      : Offset(side * .05 + width * column, top + height * row);
  Offset center(int cell) =>
      point(cell ~/ maze.columns + .5, cell % maze.columns + .5);
  double get marker =>
      .79 *
      (maze.style == MazeStyle.circular
          ? math.min(band, radius(0) * angle)
          : math.min(width, height));
  int? cellAt(Offset pos) {
    final delta = pos - origin;
    final row =
        (maze.style == MazeStyle.circular
                ? (delta.distance - radius(0)) / band
                : (pos.dy - top) / height)
            .floor();
    final column =
        (maze.style == MazeStyle.circular
                ? ((delta.direction + math.pi / 2) % (2 * math.pi)) / angle
                : (pos.dx - side * .05) / width)
            .floor();
    return row >= 0 && row < maze.rows && column >= 0 && column < maze.columns
        ? row * maze.columns + column
        : null;
  }
}

class _MazeArt extends CustomPainter {
  const _MazeArt(this.grid, this.player, this.colors);
  final ColorScheme colors;
  final _MazeGeometry grid;
  final int player;
  @override
  void paint(Canvas canvas, Size size) {
    final maze = grid.maze;
    final style = maze.style;
    final side = grid.side;
    final round = style == MazeStyle.circular;
    final ink = colors.onPrimaryContainer;
    final fill = Paint()..color = colors.primaryContainer;
    final wall = Paint()
      ..color = ink
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke
      ..strokeWidth = grid.marker * (style == MazeStyle.hedge ? .19 : .11);
    if (round) {
      canvas.drawCircle(
        grid.origin,
        grid.radius(maze.rows.toDouble()) + wall.strokeWidth,
        fill,
      );
      canvas.drawCircle(grid.origin, side * .13, wall);
    }
    if (!round) {
      for (final cell in maze.passages.keys) {
        final row = (cell ~/ maze.columns).toDouble(),
            col = (cell % maze.columns).toDouble();
        canvas.drawRect(
          Rect.fromPoints(
            grid.point(row, col),
            grid.point(row + 1, col + 1),
          ).inflate(.4),
          fill,
        );
      }
    }
    for (final cell in maze.passages.keys) {
      final row = (cell ~/ maze.columns).toDouble(),
          col = (cell % maze.columns).toDouble();
      for (final move in MazeMove.values) {
        if (maze.step(cell, move) != null) continue;
        if ((move == MazeMove.right || move == MazeMove.down) &&
            maze.neighbor(cell, move) != null)
          continue;
        final edgeRow = row + (move == MazeMove.down ? 1 : 0);
        final edgeCol = col + (move == MazeMove.right ? 1 : 0);
        if (move.row != 0 && round) {
          canvas.drawArc(
            Rect.fromCircle(center: grid.origin, radius: grid.radius(edgeRow)),
            col * grid.angle - math.pi / 2,
            grid.angle,
            false,
            wall,
          );
        } else {
          canvas.drawLine(
            grid.point(edgeRow, edgeCol),
            grid.point(
              edgeRow + (move.row == 0 ? 1 : 0),
              edgeCol + (move.row == 0 ? 0 : 1),
            ),
            wall,
          );
        }
      }
    }
    final center = grid.center(player);
    canvas.drawCircle(center, grid.marker * .44, Paint()..color = Colors.white);
    canvas.drawCircle(
      center,
      grid.marker * .33,
      Paint()..color = const Color(0xff124886),
    );
  }

  @override
  bool shouldRepaint(_MazeArt old) =>
      old.colors != colors ||
      old.player != player ||
      old.grid.maze != grid.maze ||
      old.grid.side != grid.side;
}
