import '../l10n/game_localizations.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import '../widgets/game_background.dart';
import '../widgets/game_board_layout.dart';
import '../widgets/game_auto_controls.dart';
import '../services/account_preferences.dart';

import '../services/point_service.dart';
import '../services/game_player_names.dart';
import '../services/game_sound_service.dart';

enum _TicTacToeMode { computer, local }

class TicTacToeScreen extends StatefulWidget {
  const TicTacToeScreen({super.key});

  @override
  State<TicTacToeScreen> createState() => _TicTacToeScreenState();
}

class _TicTacToeScreenState extends State<TicTacToeScreen>
    with WidgetsBindingObserver {
  static const _saveKey = 'tic_tac_toe_saved_game_v1';
  final Random _random = Random();
  List<String?> _board = List<String?>.filled(9, null);
  _TicTacToeMode _mode = _TicTacToeMode.computer;
  String _turn = 'X';
  bool _computerStartsNext = true;
  String? _winner;
  bool _draw = false;
  int _xWins = 0;
  int _oWins = 0;
  int _draws = 0;
  bool _loading = true;
  final _autoSeats = <int>{};
  Timer? _autoTimer;
  bool _active = true;
  bool _isAuto(int seat) => _autoSeats.contains(seat) || (_mode == _TicTacToeMode.computer && seat == 1);
  bool get _autoTurn => _isAuto(_turn == 'X' ? 0 : 1);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadProgress();
  }

  Future<void> _loadProgress() async {
    try {
      final prefs = await AccountPreferences.getInstance();
      final raw = prefs.getString(_saveKey);
      if (!mounted) return;
      if (raw != null) {
        final data = Map<String, dynamic>.from(jsonDecode(raw) as Map);
        final board = List<String?>.from(data['board'] as List);
        final mode = _TicTacToeMode.values.byName(data['mode'] as String);
        final turn = data['turn'] as String;
        final computerStartsNext = data['computerStartsNext'] as bool;
        final xWins = data['xWins'] as int;
        final oWins = data['oWins'] as int;
        final draws = data['draws'] as int;
        if (board.length != 9 ||
            board.any((cell) => cell != null && cell != 'X' && cell != 'O') ||
            (turn != 'X' && turn != 'O') ||
            xWins < 0 ||
            oWins < 0 ||
            draws < 0) {
          throw const FormatException('Invalid saved Tic-Tac-Toe game');
        }
        _board = board;
        _mode = mode;
        _autoSeats.addAll((data['autoSeats'] as List? ?? const []).whereType<int>());
        _turn = turn;
        _computerStartsNext = computerStartsNext;
        _xWins = xWins;
        _oWins = oWins;
        _draws = draws;
        _winner = _findWinner(board);
        _draw = _winner == null && board.every((cell) => cell != null);
      }
    } catch (error) {
      debugPrint('Tic-Tac-Toe restore failed: $error');
    }
    if (!mounted) return;
    setState(() => _loading = false);
    _scheduleAuto();
  }

  Future<void> _saveProgress() async {
    final snapshot = jsonEncode({
      'board': _board,
      'mode': _mode.name,
      'autoSeats': _autoSeats.toList(),
      'turn': _turn,
      'computerStartsNext': _computerStartsNext,
      'xWins': _xWins,
      'oWins': _oWins,
      'draws': _draws,
    });
    try {
      final prefs = await AccountPreferences.getInstance();
      await prefs.setString(_saveKey, snapshot);
    } catch (error) {
      debugPrint('Tic-Tac-Toe save failed: $error');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _active = state == AppLifecycleState.resumed;
    _scheduleAuto();
    if (!_loading && state != AppLifecycleState.resumed) {
      unawaited(_saveProgress());
    }
  }

  @override
  void dispose() {
    _autoTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    if (!_loading) unawaited(_saveProgress());
    super.dispose();
  }

  static const List<List<int>> _lines = [
    [0, 1, 2],
    [3, 4, 5],
    [6, 7, 8],
    [0, 3, 6],
    [1, 4, 7],
    [2, 5, 8],
    [0, 4, 8],
    [2, 4, 6],
  ];

  void _play(int index, {bool automatic = false}) {
    if (_loading) return;
    if (_board[index] != null || _winner != null || _draw) return;
    if (automatic != _autoTurn) return;

    final marker = _turn;
    setState(() {
      _board[index] = marker;
      _resolveMove(marker);
    });
    unawaited(
      GameSoundService.play(
        _winner == null ? GameSoundEffect.click : GameSoundEffect.win,
      ),
    );
    unawaited(_saveProgress());

    if (!automatic && _winner == 'X' && _mode == _TicTacToeMode.computer) {
      unawaited(_awardWin());
    }

    _scheduleAuto();
  }

  void _scheduleAuto() {
    _autoTimer?.cancel();
    if (!_active || _loading || _winner != null || _draw || !_autoTurn) return;
    void move() {
      final index = _chooseComputerMove();
      if (index != null) _play(index, automatic: true);
    }
    if (_mode == _TicTacToeMode.computer && _turn == 'O' && !_isAuto(0)) {
      move();
    } else {
      _autoTimer = Timer(const Duration(milliseconds: 450), move);
    }
  }

  void _resolveMove(String marker) {
    _winner = _findWinner(_board);
    if (_winner != null) {
      if (_winner == 'X') {
        _xWins++;
      } else {
        _oWins++;
      }
      return;
    }

    if (_board.every((cell) => cell != null)) {
      _draw = true;
      _draws++;
      return;
    }

    _turn = marker == 'X' ? 'O' : 'X';
  }

  String? _findWinner(List<String?> board) {
    for (final line in _lines) {
      final marker = board[line.first];
      if (marker != null && line.every((cell) => board[cell] == marker)) {
        return marker;
      }
    }
    return null;
  }

  int? _chooseComputerMove() {
    final available = [
      for (int index = 0; index < _board.length; index++)
        if (_board[index] == null) index,
    ];
    if (available.isEmpty) return null;

    for (final marker in [_turn, _turn == 'X' ? 'O' : 'X']) {
      for (final index in available) {
        final candidate = List<String?>.from(_board)..[index] = marker;
        if (_findWinner(candidate) == marker) return index;
      }
    }

    if (available.contains(4)) return 4;
    final corners = available.where((index) => [0, 2, 6, 8].contains(index));
    final preferred = corners.isEmpty ? available : corners.toList();
    return preferred[_random.nextInt(preferred.length)];
  }

  Future<void> _awardWin() async {
    try {
      await PointService.addPoints(10, source: PointSource.game);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(gameL10n(context).gameUiYouEarned10Points)),
        );
      }
    } catch (error) {
      debugPrint('Tic-Tac-Toe reward failed: $error');
    }
  }

  void _resetBoard() {
    final computerStarts =
        _mode == _TicTacToeMode.computer && _computerStartsNext;
    if (_mode == _TicTacToeMode.computer) {
      _computerStartsNext = !_computerStartsNext;
    }

    setState(() {
      _board = List<String?>.filled(9, null);
      _turn = computerStarts ? 'O' : 'X';
      _winner = null;
      _draw = false;
    });
    unawaited(_saveProgress());

    _scheduleAuto();
  }

  String get _status {
    final firstName = GamePlayerNames.signedInFirstName;
    if (_winner != null) {
      return _winner == 'X'
          ? _mode == _TicTacToeMode.computer
                ? firstName == null
                      ? gameL10n(context).gameUiYouWin
                      : gameL10n(context).gameUiWins((firstName).toString())
                : firstName == null
                ? gameL10n(context).gameUiXWins
                : gameL10n(context).gameUiXWins8443126((firstName).toString())
          : _mode == _TicTacToeMode.computer
          ? gameL10n(context).gameUiComputerWins
          : firstName == null
          ? gameL10n(context).gameUiOWins
          : gameL10n(context).gameUiPlayer2OWins;
    }
    if (_draw) return gameL10n(context).gameUiItSADraw;
    return _mode == _TicTacToeMode.computer
        ? _turn == 'X'
              ? firstName == null
                    ? gameL10n(context).gameUiYourTurn
                    : gameL10n(context).gameUiSTurn((firstName).toString())
              : gameL10n(context).gameUiComputerIsThinking
        : firstName == null
        ? gameL10n(context).gameUiPlayerToMove((_turn).toString())
        : _turn == 'X'
        ? gameL10n(context).gameUiToMove((firstName).toString())
        : gameL10n(context).gameUiPlayer2ToMove;
  }

  @override
  Widget build(BuildContext context) => GamePage(builder: _buildGame);

  Widget _buildGame(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final finished = _winner != null || _draw;

    return Scaffold(
      appBar: AppBar(
        title: Text(gameL10n(context).gameUiTicTacToe),
        actions: [
          IconButton(
            tooltip: gameL10n(context).gameUiNewRound,
            onPressed: _loading ? null : _resetBoard,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: GameBoardLayout(
                maxBoardWidth: 440,
                padding: const EdgeInsets.all(20),
                header: [
                  SegmentedButton<_TicTacToeMode>(
                    segments: [
                      ButtonSegment(
                        value: _TicTacToeMode.computer,
                        label: Text(gameL10n(context).gameUiVsComputer),
                        icon: const Icon(Icons.smart_toy_outlined),
                      ),
                      ButtonSegment(
                        value: _TicTacToeMode.local,
                        label: Text(gameL10n(context).gameUi2Players),
                        icon: const Icon(Icons.people_outline_rounded),
                      ),
                    ],
                    selected: {_mode},
                    onSelectionChanged: (selection) {
                      if (selection.first == _mode) return;
                      _autoSeats.clear();
                      setState(() => _mode = selection.first);
                      _resetBoard();
                    },
                  ),
                  const SizedBox(height: 22),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _Score(
                        label: _mode == _TicTacToeMode.computer
                            ? GamePlayerNames.playerOne(
                                fallback: gameL10n(context).gameUiYou,
                              )
                            : GamePlayerNames.signedInFirstName ?? 'X',
                        score: _xWins,
                        color: colors.primary,
                      ),
                      const SizedBox(width: 28),
                      _Score(
                        label: gameL10n(context).gameUiDraws,
                        score: _draws,
                        color: colors.onSurfaceVariant,
                      ),
                      const SizedBox(width: 28),
                      _Score(
                        label: _mode == _TicTacToeMode.computer
                            ? 'CPU'
                            : GamePlayerNames.signedInFirstName == null
                            ? 'O'
                            : gameL10n(context).gameUiPlayer2,
                        score: _oWins,
                        color: colors.tertiary,
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 180),
                    child: Text(
                      _status,
                      key: ValueKey(_status),
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                boardBuilder: (width) => AspectRatio(
                  aspectRatio: 1,
                  child: GridView.builder(
                    padding: EdgeInsets.zero,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: 9,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          crossAxisSpacing: 8,
                          mainAxisSpacing: 8,
                        ),
                    itemBuilder: (context, index) {
                      final marker = _board[index];
                      return Semantics(
                        button: true,
                        label: gameL10n(context).gameUiCell(
                          (index + 1).toString(),
                          (marker == null ? '' : ': $marker').toString(),
                        ),
                        child: Material(
                          color: marker == null
                              ? colors.surfaceContainerHighest
                              : marker == 'X'
                              ? colors.primaryContainer
                              : colors.tertiaryContainer,
                          borderRadius: BorderRadius.circular(16),
                          child: InkWell(
                            key: ValueKey('tic-tac-toe-cell-$index'),
                            borderRadius: BorderRadius.circular(16),
                            onTap: finished ? null : () => _play(index),
                            child: Center(
                              child: AnimatedSwitcher(
                                duration: const Duration(milliseconds: 140),
                                child: Text(
                                  marker ?? '',
                                  key: ValueKey(marker),
                                  style: TextStyle(
                                    fontSize: 44,
                                    fontWeight: FontWeight.w800,
                                    color: marker == 'X'
                                        ? colors.primary
                                        : colors.tertiary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                controls: [
                  GameAutoControls(names: const ['X', 'O'], isAuto: _isAuto,
                    fixedSeat: _mode == _TicTacToeMode.computer ? 1 : null,
                    disabled: finished, onChanged: (seat, enabled) {
                      setState(() => enabled ? _autoSeats.add(seat) : _autoSeats.remove(seat));
                      unawaited(_saveProgress());
                      _scheduleAuto();
                    }),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: _resetBoard,
                    icon: const Icon(Icons.replay_rounded),
                    label: Text(gameL10n(context).gameUiPlayAgain),
                  ),
                ],
              ),
            ),
    );
  }
}

class _Score extends StatelessWidget {
  const _Score({required this.label, required this.score, required this.color});

  final String label;
  final int score;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          '$score',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        Text(label, style: Theme.of(context).textTheme.labelMedium),
      ],
    );
  }
}
