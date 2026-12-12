import '../l10n/game_localizations.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import '../widgets/game_background.dart';

import '../services/game_sound_service.dart';
import '../services/point_service.dart';
import '../widgets/game_board_layout.dart';
import '../widgets/game_auto_controls.dart';

enum _ConnectFourMode { vsBot, twoPlayer }

class ConnectFourScreen extends StatefulWidget {
  const ConnectFourScreen({super.key});

  @override
  State<ConnectFourScreen> createState() => _ConnectFourScreenState();
}

class _ConnectFourScreenState extends State<ConnectFourScreen> with WidgetsBindingObserver {
  static const int _rows = 6;
  static const int _columns = 7;

  List<int?> _board = List<int?>.filled(_rows * _columns, null);
  int _turn = 1;
  int? _winner;
  bool _draw = false;
  _ConnectFourMode _mode = _ConnectFourMode.twoPlayer;
  bool _botThinking = false;
  Timer? _autoTimer;
  bool _active = true;
  final _autoSeats = <int>{};
  bool _isAuto(int seat) => _autoSeats.contains(seat) || (_mode == _ConnectFourMode.vsBot && seat == 1);

  void _scheduleAuto() {
    _autoTimer?.cancel();
    _botThinking = _active && _winner == null && !_draw && _isAuto(_turn - 1);
    if (_botThinking) _autoTimer = Timer(const Duration(milliseconds: 350), _playBotMove);
  }
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _active = state == AppLifecycleState.resumed;
    setState(_scheduleAuto);
  }

  @override
  void dispose() {
    _autoTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
  Set<int> _winningCells = {};

  int _landingRow(int column) =>
      List<int>.generate(_rows, (index) => _rows - index - 1).firstWhere(
        (candidate) => _board[candidate * _columns + column] == null,
        orElse: () => -1,
      );

  void _drop(int column, {bool isBotMove = false}) {
    if (_winner != null ||
        _draw ||
        _botThinking && !isBotMove ||
        _isAuto(_turn - 1) && !isBotMove) {
      return;
    }
    final row = _landingRow(column);
    if (row < 0) return;

    final cell = row * _columns + column;
    setState(() {
      _board[cell] = _turn;
      final line = _winningLine(row, column, _turn);
      if (line.isNotEmpty) {
        _winner = _turn;
        _winningCells = line.toSet();
      } else if (_board.every((piece) => piece != null)) {
        _draw = true;
      } else {
        _turn = _turn == 1 ? 2 : 1;
      }
    });

    unawaited(
      GameSoundService.play(
        _winner == null ? GameSoundEffect.click : GameSoundEffect.win,
      ),
    );
    if (_winner != null && !isBotMove) {
      _awardWin();
    }
    _scheduleAuto();
  }

  void _playBotMove() {
    if (!mounted ||
        !_isAuto(_turn - 1) ||
        _winner != null ||
        _draw) {
      return;
    }
    final column = _bestBotColumn();
    if (column == null) return;
    setState(() => _botThinking = false);
    _drop(column, isBotMove: true);
  }

  int? _bestBotColumn() {
    const centerOrder = [3, 2, 4, 1, 5, 0, 6];
    for (final player in [_turn, 3 - _turn]) {
      for (final column in centerOrder) {
        final row = _landingRow(column);
        if (row < 0) continue;
        final cell = row * _columns + column;
        _board[cell] = player;
        final wins = _winningLine(row, column, player).isNotEmpty;
        _board[cell] = null;
        if (wins) return column;
      }
    }
    for (final column in centerOrder) {
      if (_landingRow(column) >= 0) return column;
    }
    return null;
  }

  void _setMode(_ConnectFourMode mode) {
    if (_mode == mode) return;
    _autoTimer?.cancel();
    setState(() {
      _mode = mode;
      _autoSeats.clear();
      _board = List<int?>.filled(_rows * _columns, null);
      _turn = 1;
      _winner = null;
      _draw = false;
      _botThinking = false;
      _winningCells = {};
    });
  }

  List<int> _winningLine(int row, int column, int player) {
    const directions = [(0, 1), (1, 0), (1, 1), (1, -1)];
    for (final (rowStep, columnStep) in directions) {
      final line = <int>[row * _columns + column];
      for (final direction in [1, -1]) {
        var nextRow = row + rowStep * direction;
        var nextColumn = column + columnStep * direction;
        while (nextRow >= 0 &&
            nextRow < _rows &&
            nextColumn >= 0 &&
            nextColumn < _columns &&
            _board[nextRow * _columns + nextColumn] == player) {
          line.add(nextRow * _columns + nextColumn);
          nextRow += rowStep * direction;
          nextColumn += columnStep * direction;
        }
      }
      if (line.length >= 4) return line;
    }
    return const [];
  }

  Future<void> _awardWin() async {
    try {
      await PointService.addPoints(20, source: PointSource.game);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(gameL10n(context).gameUiConnectFourWin20Points),
          ),
        );
      }
    } catch (error) {
      debugPrint('Connect Four reward failed: $error');
    }
  }

  void _reset() {
    setState(() {
      _board = List<int?>.filled(_rows * _columns, null);
      _turn = 1;
      _winner = null;
      _draw = false;
      _botThinking = false;
      _winningCells = {};
      _scheduleAuto();
    });
  }

  @override
  Widget build(BuildContext context) => GamePage(builder: _buildGame);

  Widget _buildGame(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final done = _winner != null || _draw;
    final status = _winner != null
        ? _mode == _ConnectFourMode.vsBot
              ? _winner == 1
                    ? gameL10n(context).gameUiYouWin
                    : gameL10n(context).gameUiBotWins
              : gameL10n(context).gameUiWins(
                  (_winner == 1
                          ? gameL10n(context).gameUiRed
                          : gameL10n(context).gameUiYellow)
                      .toString(),
                )
        : _draw
        ? gameL10n(context).gameUiBoardFullDraw
        : _mode == _ConnectFourMode.vsBot
        ? _turn == 1
              ? gameL10n(context).gameUiYourTurn
              : _botThinking
              ? gameL10n(context).gameUiBotIsThinking
              : gameL10n(context).gameUiBotTurn
        : gameL10n(context).gameUiToMove(
            (_turn == 1
                    ? gameL10n(context).gameUiRed
                    : gameL10n(context).gameUiYellow)
                .toString(),
          );

    return Scaffold(
      appBar: AppBar(
        title: Text(gameL10n(context).gameUiConnectFour),
        actions: [
          IconButton(
            tooltip: gameL10n(context).gameUiNewGame,
            onPressed: _reset,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: GameBoardLayout(
          maxBoardWidth: 500,
          boardAspectRatio: _columns / _rows,
          padding: const EdgeInsets.all(18),
          header: [
            SegmentedButton<_ConnectFourMode>(
              segments: [
                ButtonSegment(
                  value: _ConnectFourMode.vsBot,
                  label: Text(gameL10n(context).gameUiVsBot),
                  icon: const Icon(Icons.smart_toy_outlined),
                ),
                ButtonSegment(
                  value: _ConnectFourMode.twoPlayer,
                  label: Text(gameL10n(context).gameUi2Player),
                  icon: const Icon(Icons.people_outline),
                ),
              ],
              selected: {_mode},
              onSelectionChanged: (selection) => _setMode(selection.first),
            ),
            const SizedBox(height: 18),
            Text(
              status,
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              _mode == _ConnectFourMode.vsBot
                  ? gameL10n(context).gameUiPlayAgainstTheBotTapAColumnToDrop
                  : gameL10n(context).gameUiTwoPlayersTapAColumnToDropADisc,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
            ),
            const SizedBox(height: 20),
          ],
          boardBuilder: (width) => AspectRatio(
            aspectRatio: _columns / _rows,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors.primary,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: LayoutBuilder(
                  builder: (context, gridConstraints) => GridView.builder(
                    padding: EdgeInsets.zero,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _rows * _columns,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: _columns,
                      crossAxisSpacing: 5,
                      mainAxisSpacing: 5,
                      mainAxisExtent:
                          (gridConstraints.maxHeight - 5 * (_rows - 1)) / _rows,
                    ),
                    itemBuilder: (context, index) {
                      final piece = _board[index];
                      final pieceColor = piece == 1
                          ? Colors.red.shade600
                          : piece == 2
                          ? Colors.amber.shade400
                          : colors.surface;
                      final winning = _winningCells.contains(index);

                      return Semantics(
                        button: true,
                        label: gameL10n(
                          context,
                        ).gameUiColumn((index % _columns + 1).toString()),
                        child: InkWell(
                          key: ValueKey('connect-four-cell-$index'),
                          customBorder: const CircleBorder(),
                          onTap: done || _isAuto(_turn - 1) ? null : () => _drop(index % _columns),
                          child: AnimatedContainer(
                            key: ValueKey('connect-four-disc-$index'),
                            duration: const Duration(milliseconds: 180),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: winning
                                  ? Colors.lightGreenAccent
                                  : pieceColor,
                              border: Border.all(
                                color: colors.onPrimary.withValues(alpha: 0.18),
                                width: 1,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
          controls: [
            GameAutoControls(names: [gameL10n(context).gameUiRed, gameL10n(context).gameUiYellow],
              isAuto: _isAuto, fixedSeat: _mode == _ConnectFourMode.vsBot ? 1 : null,
              disabled: done, onChanged: (seat, enabled) => setState(() {
                enabled ? _autoSeats.add(seat) : _autoSeats.remove(seat);
                _scheduleAuto();
              })),
            const SizedBox(height: 20),
            Wrap(
              spacing: 18,
              runSpacing: 8,
              children: [
                _Legend(
                  color: Colors.red.shade600,
                  label: _mode == _ConnectFourMode.vsBot
                      ? gameL10n(context).gameUiYouRed
                      : gameL10n(context).gameUiRedPlayer1,
                ),
                _Legend(
                  color: Colors.amber.shade400,
                  label: _mode == _ConnectFourMode.vsBot
                      ? gameL10n(context).gameUiBotYellow
                      : gameL10n(context).gameUiYellowPlayer2,
                ),
              ],
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: _reset,
              icon: const Icon(Icons.replay_rounded),
              label: Text(gameL10n(context).gameUiNewGame),
            ),
          ],
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircleAvatar(radius: 7, backgroundColor: color),
        const SizedBox(width: 6),
        Flexible(child: Text(label)),
      ],
    );
  }
}
