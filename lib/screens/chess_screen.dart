import '../l10n/game_localizations.dart';
import 'dart:async';
import 'dart:math';

import 'package:chess/chess.dart' as chess;
import 'package:flutter/material.dart';
import '../widgets/game_background.dart';
import '../widgets/game_board_layout.dart';
import '../widgets/game_auto_controls.dart';

import '../services/chess_save_service.dart';
import '../services/game_sound_service.dart';
import '../services/game_player_names.dart';
import '../services/point_service.dart';
import '../widgets/chess_piece_view.dart';

class ChessScreen extends StatefulWidget {
  const ChessScreen({super.key});

  @override
  State<ChessScreen> createState() => _ChessScreenState();
}

class _ChessScreenState extends State<ChessScreen> with WidgetsBindingObserver {
  final Random _random = Random();
  chess.Chess _game = chess.Chess();
  bool _userIsWhite = true;
  bool _botStartsNext = true;
  int _gameGeneration = 0;
  Timer? _botMoveTimer;
  int? _selectedSquare;
  bool _againstComputer = true;
  bool _loading = true;
  bool _rewarded = false;
  bool _busy = false;
  bool _appActive = true;
  final _autoSeats = <int>{};
  bool _isAuto(int seat) => _autoSeats.contains(seat) || (_againstComputer && seat == 1);
  bool get _autoTurn => _isAuto(_game.turn == _userColor ? 0 : 1);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadGame();
  }

  Future<void> _loadGame() async {
    final saved = await ChessSaveService.load();
    if (!mounted) return;
    setState(() {
      if (saved != null) {
        _game = saved.game;
        _againstComputer = saved.againstComputer;
        _userIsWhite = saved.userIsWhite;
        _botStartsNext = saved.botStartsNext;
        _rewarded = saved.rewarded;
        _autoSeats.addAll(saved.autoSeats);
      }
      _loading = false;
    });
    _playComputerMove();
  }

  Future<void> _save() async {
    try {
      await ChessSaveService.save(
        ChessSavedGame(
          game: _game,
          againstComputer: _againstComputer,
          userIsWhite: _userIsWhite,
          botStartsNext: _botStartsNext,
          rewarded: _rewarded,
          autoSeats: _autoSeats,
        ),
      );
    } catch (error) {
      debugPrint('Chess save failed: $error');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appActive = state == AppLifecycleState.resumed;
    if (state == AppLifecycleState.resumed) {
      if (!_loading) _playComputerMove();
    } else {
      _botMoveTimer?.cancel();
      _gameGeneration++;
      if (!_loading) unawaited(_save());
    }
  }

  chess.Color get _userColor =>
      _userIsWhite ? chess.Color.WHITE : chess.Color.BLACK;

  String _coordinate(int screenIndex) {
    final boardIndex = _userIsWhite ? screenIndex : 63 - screenIndex;
    return '${String.fromCharCode(97 + boardIndex % 8)}${8 - boardIndex ~/ 8}';
  }

  int _squareIndex(String coordinate) {
    final boardIndex =
        (8 - int.parse(coordinate[1])) * 8 + coordinate.codeUnitAt(0) - 97;
    return _userIsWhite ? boardIndex : 63 - boardIndex;
  }

  Set<int> get _legalDestinations {
    final selected = _selectedSquare;
    if (selected == null) return const {};

    final moves = _game.moves({
      'square': _coordinate(selected),
      'verbose': true,
    });
    return moves.map((move) => _squareIndex(move['to'] as String)).toSet();
  }

  String get _status {
    if (_game.in_checkmate) {
      if (!_againstComputer) {
        return gameL10n(context).gameUiWinsByCheckmate(
          (_game.turn == chess.Color.WHITE
                  ? gameL10n(context).gameUiBlack
                  : gameL10n(context).gameUiWhite)
              .toString(),
        );
      }
      return _game.turn == _userColor
          ? gameL10n(context).gameUiComputerWinsByCheckmate
          : gameL10n(context).gameUiYouWinByCheckmate;
    }
    if (_game.in_stalemate) return gameL10n(context).gameUiDrawByStalemate;
    if (_game.in_draw) return gameL10n(context).gameUiDraw;

    final side = _game.turn == chess.Color.WHITE
        ? gameL10n(context).gameUiWhite
        : gameL10n(context).gameUiBlack;
    final turn = gameL10n(context).gameUiToMove((side).toString());
    return _game.in_check
        ? gameL10n(context).gameUiCheck((turn).toString())
        : turn;
  }

  void _tapSquare(int index) {
    if (_loading ||
        _busy ||
        _game.game_over ||
        _autoTurn) {
      return;
    }

    final target = _coordinate(index);
    final selected = _selectedSquare;
    final legalMoves = selected == null
        ? <dynamic>[]
        : _game
              .moves({'square': _coordinate(selected), 'verbose': true})
              .where((move) => move['to'] == target)
              .toList();

    if (legalMoves.isNotEmpty) {
      final move = legalMoves.first;
      final san = move['san'] as String;
      var moved = false;
      setState(() {
        if (_game.move(san)) {
          _selectedSquare = null;
          moved = true;
        }
      });
      if (moved) unawaited(_afterMove());
      return;
    }

    final square = chess.Chess.SQUARES[target] as int;
    final piece = _game.board[square];
    setState(() {
      _selectedSquare = piece != null && piece.color == _game.turn
          ? index
          : null;
    });
  }

  void _playComputerMove() {
    if (!_appActive ||
        !_autoTurn ||
        _loading ||
        _game.game_over || _busy) {
      return;
    }

    final generation = _gameGeneration;
    _botMoveTimer?.cancel();
    _botMoveTimer = Timer(const Duration(milliseconds: 1200), () {
      _botMoveTimer = null;
      if (!mounted ||
          generation != _gameGeneration ||
          !_autoTurn || _busy || _game.game_over) {
        return;
      }

      final legalMoves = _game.moves({'verbose': true});
      if (legalMoves.isEmpty) return;

      final move = legalMoves[_random.nextInt(legalMoves.length)];
      final san = move['san'] as String;
      setState(() {
        if (_game.move(san)) {
          _selectedSquare = null;
        }
        _selectedSquare = null;
      });
      unawaited(_afterMove(automatic: true));
    });
  }

  Future<void> _afterMove({bool automatic = false}) async {
    setState(() => _busy = true);
    final humanWin = !automatic;
    unawaited(
      GameSoundService.play(
        _game.game_over
            ? humanWin
                  ? GameSoundEffect.win
                  : GameSoundEffect.incorrect
            : GameSoundEffect.click,
      ),
    );
    final award = _game.in_checkmate && humanWin && !_rewarded;
    if (award) _rewarded = true;
    await _save();
    if (award) {
      try {
        await PointService.addPoints(50, source: PointSource.game);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(gameL10n(context).gameUiCheckmateYouEarned50Points),
            ),
          );
        }
      } catch (error) {
        debugPrint('Chess reward failed: $error');
      }
    }
    if (!mounted) return;
    setState(() => _busy = false);
    _playComputerMove();
  }

  Future<void> _chooseMode(Set<bool> selection) async {
    final againstComputer = selection.single;
    if (againstComputer == _againstComputer || _busy) return;
    _botMoveTimer?.cancel();
    _gameGeneration++;
    if (_game.history.isNotEmpty && !_game.game_over) {
      final restart = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(gameL10n(context).gameUiStartANewGame),
          content: Text(
            gameL10n(context).gameUiChangingThePlayerModeReplacesTheSavedMatch,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(gameL10n(context).gameUiCancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(gameL10n(context).gameUiNewGame),
            ),
          ],
        ),
      );
      if (!mounted) return;
      if (restart != true) {
        _playComputerMove();
        return;
      }
    }
    setState(() {
      _againstComputer = againstComputer;
      _autoSeats.clear();
      _game = chess.Chess();
      _userIsWhite = true;
      _selectedSquare = null;
      _rewarded = false;
    });
    await _save();
  }

  void _reset() {
    final botStarts = _againstComputer && _botStartsNext;
    if (_againstComputer) _botStartsNext = !_botStartsNext;
    _gameGeneration++;
    _botMoveTimer?.cancel();
    _botMoveTimer = null;

    setState(() {
      _game = chess.Chess();
      _userIsWhite = !botStarts;
      _selectedSquare = null;
      _rewarded = false;
    });

    unawaited(_save());
    _playComputerMove();
  }

  @override
  void dispose() {
    _botMoveTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    if (!_loading) unawaited(_save());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GamePage(builder: _buildGame);

  Widget _buildGame(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final destinations = _legalDestinations;
    final playerOneName = GamePlayerNames.signedInFirstName;

    return Scaffold(
      appBar: AppBar(
        title: Text(gameL10n(context).gameUiChess),
        actions: [
          IconButton(
            tooltip: gameL10n(context).gameUiNewGame,
            onPressed: _loading || _busy ? null : _reset,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: GameBoardLayout(
                  maxBoardWidth: 560,
                  padding: const EdgeInsets.all(16),
                  header: [
                        SegmentedButton<bool>(
                          segments: [
                            ButtonSegment(
                              value: true,
                              icon: const Icon(Icons.computer_rounded),
                              label: Text(gameL10n(context).gameUiComputer),
                            ),
                            ButtonSegment(
                              value: false,
                              icon: const Icon(Icons.people_alt_outlined),
                              label: Text(gameL10n(context).gameUi2Players),
                            ),
                          ],
                          selected: {_againstComputer},
                          onSelectionChanged: _busy ? null : _chooseMode,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _status,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          !_againstComputer
                              ? gameL10n(context).gameUiWhitePlayer2Black(
                                  gamePlayerName(
                                    context,
                                    GamePlayerNames.playerOne(),
                                  ),
                                )
                              : _userIsWhite
                              ? playerOneName == null
                                    ? gameL10n(
                                        context,
                                      ).gameUiYouAreWhiteComputerIsBlack
                                    : gameL10n(
                                        context,
                                      ).gameUiWhiteComputerBlack(
                                        (playerOneName).toString(),
                                      )
                              : playerOneName == null
                              ? gameL10n(
                                  context,
                                ).gameUiYouAreBlackComputerIsWhite
                              : gameL10n(context).gameUiBlackComputerWhite(
                                  (playerOneName).toString(),
                                ),
                          key: const ValueKey('chess-player-colors'),
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: colors.onSurfaceVariant),
                        ),
                        const SizedBox(height: 16),
                        GameAutoControls(names: [
                          _userIsWhite ? gameL10n(context).gameUiWhite : gameL10n(context).gameUiBlack,
                          _userIsWhite ? gameL10n(context).gameUiBlack : gameL10n(context).gameUiWhite,
                        ], isAuto: _isAuto, fixedSeat: _againstComputer ? 1 : null,
                          disabled: _busy || _game.game_over, onChanged: (seat, enabled) {
                            _botMoveTimer?.cancel();
                            setState(() {
                              enabled ? _autoSeats.add(seat) : _autoSeats.remove(seat);
                              _selectedSquare = null;
                            });
                            unawaited(_save());
                            _playComputerMove();
                          }),
                      ],
                      boardBuilder: (width) => AspectRatio(
                          aspectRatio: 1,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: GridView.builder(
                              padding: EdgeInsets.zero,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: 64,
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 8,
                                  ),
                              itemBuilder: (context, index) {
                                final coordinate = _coordinate(index);
                                final square =
                                    chess.Chess.SQUARES[coordinate] as int;
                                final piece = _game.board[square];
                                final selected = _selectedSquare == index;
                                final lightSquare =
                                    ((index ~/ 8) + (index % 8)).isEven;
                                final squareColor = selected
                                    ? colors.tertiaryContainer
                                    : lightSquare
                                    ? const Color(0xFFF0F1ED)
                                    : const Color(0xFF53756A);

                                return Semantics(
                                  button: true,
                                  label:
                                      '$coordinate ${piece == null ? gameL10n(context).gameUiChessEmpty : '${piece.color == chess.Color.WHITE ? gameL10n(context).gameUiWhite : gameL10n(context).gameUiBlack} ${chessPieceName(context, piece.type.name)}'}',
                                  child: InkWell(
                                    key: ValueKey('chess-square-$coordinate'),
                                    onTap: () => _tapSquare(index),
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        color: squareColor,
                                      ),
                                      child: Stack(
                                        fit: StackFit.expand,
                                        children: [
                                          if (destinations.contains(index))
                                            Center(
                                              child: Container(
                                                width: piece == null ? 12 : 30,
                                                height: piece == null ? 12 : 30,
                                                decoration: BoxDecoration(
                                                  color: piece == null
                                                      ? colors.primary
                                                            .withValues(
                                                              alpha: 0.45,
                                                            )
                                                      : Colors.transparent,
                                                  shape: BoxShape.circle,
                                                  border: piece == null
                                                      ? null
                                                      : Border.all(
                                                          color: colors.primary
                                                              .withValues(
                                                                alpha: 0.6,
                                                              ),
                                                          width: 3,
                                                        ),
                                                ),
                                              ),
                                            ),
                                          if (piece != null)
                                            ChessPieceView(
                                              key: ValueKey(
                                                'chess-piece-$coordinate',
                                              ),
                                              type: piece.type.name,
                                              white:
                                                  piece.color ==
                                                  chess.Color.WHITE,
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                  controls: const [],
              ),
            ),
    );
  }
}
