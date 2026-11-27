import '../l10n/game_localizations.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_ludo/flutter_ludo.dart';

import '../services/ludo_match_history_service.dart';
import '../services/ludo_save_service.dart';
import '../services/game_player_names.dart';
import '../services/game_sound_service.dart';
import '../services/point_service.dart';
import '../widgets/ludo_board_view.dart';

const _legacyLudoPlayerColours = [
  Color(0xFF8B0000),
  Color(0xFFFF7F24),
  Color(0xFFFFD84D),
  Color(0xFF8FCF7A),
];

class LudoGameScreen extends StatefulWidget {
  const LudoGameScreen({super.key});

  @override
  State<LudoGameScreen> createState() => _LudoGameScreenState();
}

class _LudoGameScreenState extends State<LudoGameScreen>
    with WidgetsBindingObserver {
  LudoController? _controller;
  Timer? _autoMoveTimer;
  bool _paused = false;
  bool _inForeground = true;
  bool _dialogOpen = false;
  bool _rewarded = false;
  bool _matchRecorded = false;
  String _matchId = LudoMatchHistoryService.createMatchId();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadGame();
  }

  Future<void> _loadGame() async {
    final rawSaved = await LudoSaveService.load();
    final migrateTwoPlayers = rawSaved?.state.players.length == 2;
    final saved = rawSaved == null
        ? null
        : _convertLegacyTwoPlayerSave(rawSaved);
    if (!mounted) return;
    _rewarded = saved?.rewarded ?? false;
    _matchId = saved?.matchId ?? LudoMatchHistoryService.createMatchId();
    _paused = saved?.paused ?? false;
    final players = _withSignedInPlayerName(
      saved?.state.players ?? _players(4, true),
    );
    final bots = (saved?.autoPlay ?? false)
        ? {
            for (int seat = 0; seat < players.length; seat++)
              if (players[seat].name != ludoInactiveSeatName) seat,
          }
        : saved?.botPlayers ?? {1, 2, 3};
    final controller = _createController(players, bots);
    if (saved != null) {
      controller.restore(saved.state.copyWith(players: players));
    }
    controller.addListener(_onChanged);
    setState(() => _controller = controller);
    _updatePlayback();
    _maybeAutoMove();
    if (migrateTwoPlayers) await _save();
    if (controller.state.isFinished) {
      unawaited(_recordMatch(controller.state.winners));
    }
  }

  List<LudoPlayer> _players(int count, bool bots) {
    final first = LudoPlayer(
      name: GamePlayerNames.playerOne(fallback: 'You'),
      color: ludoPlayerColours[0],
    );
    if (count == 2) {
      return [
        first,
        const LudoPlayer(name: ludoInactiveSeatName, color: Color(0xFF424C4B)),
        LudoPlayer(
          name: bots ? 'Bot 1' : 'Player 2',
          color: ludoPlayerColours[1],
        ),
      ];
    }
    return [
      first,
      for (int seat = 1; seat < count; seat++)
        LudoPlayer(
          name: bots ? 'Bot $seat' : 'Player ${seat + 1}',
          color: ludoPlayerColours[seat],
        ),
    ];
  }

  Set<int> _botSeats(int count, bool bots) {
    if (!bots) return {};
    if (count == 2) return {2};
    return {for (int seat = 1; seat < count; seat++) seat};
  }

  bool _isTwoPlayerOppositeGame(List<LudoPlayer> players) =>
      players.length == 3 && players[1].name == ludoInactiveSeatName;

  LudoSavedGame _convertLegacyTwoPlayerSave(LudoSavedGame saved) {
    final old = saved.state;
    if (old.players.length != 2) return saved;

    LudoPiece convertPiece(LudoPiece piece) => piece.playerIndex == 0
        ? piece
        : LudoPiece(
            id: piece.id + 4,
            playerIndex: 2,
            trackPosition: piece.trackPosition,
          );

    final players = [
      old.players[0],
      const LudoPlayer(name: ludoInactiveSeatName, color: Color(0xFF424C4B)),
      LudoPlayer(name: old.players[1].name, color: old.players[1].color),
    ];
    final pieces = [
      for (final piece in old.pieces) convertPiece(piece),
      for (int localPiece = 0; localPiece < 4; localPiece++)
        LudoPiece(
          id: 4 + localPiece,
          playerIndex: 1,
          trackPosition: LudoPiece.finished,
        ),
    ];
    final winners = <int>{1};
    winners.addAll(old.winners.map((player) => player == 1 ? 2 : player));
    final lastMoved = old.lastMovedPiece == null
        ? null
        : convertPiece(old.lastMovedPiece!);
    final state = old.copyWith(
      players: players,
      pieces: pieces,
      winners: winners.toList(),
      currentPlayerIndex: old.currentPlayerIndex == 1
          ? 2
          : old.currentPlayerIndex,
      lastRollPlayerIndex: old.lastRollPlayerIndex == 1
          ? 2
          : old.lastRollPlayerIndex,
      legalMoves: [
        for (final move in old.legalMoves)
          LudoLegalMove(
            pieceId: move.playerIndex == 1 ? move.pieceId + 4 : move.pieceId,
            playerIndex: move.playerIndex == 1 ? 2 : move.playerIndex,
            fromPosition: move.fromPosition,
            toPosition: move.toPosition,
          ),
      ],
      lastMovedPiece: lastMoved,
    );
    return LudoSavedGame(
      state: state,
      botPlayers: {for (final seat in saved.botPlayers) seat == 1 ? 2 : seat},
      rewarded: saved.rewarded,
      matchId: saved.matchId,
      autoPlay: saved.autoPlay,
      paused: saved.paused,
    );
  }

  bool _isInactiveSeat(LudoGameState state, int seat) =>
      state.players[seat].name == ludoInactiveSeatName;

  List<LudoPlayer> _withSignedInPlayerName(List<LudoPlayer> players) {
    final name = GamePlayerNames.signedInFirstName;
    if (players.isEmpty) return players;
    return [
      for (int seat = 0; seat < players.length; seat++)
        LudoPlayer(
          // Only the untouched default is replaced, so a name typed by the
          // player is never overwritten by the account name.
          name: seat == 0 && name != null && players[seat].name == 'You'
              ? name
              : players[seat].name,
          color: _currentLudoColour(players[seat].color),
        ),
    ];
  }

  Color _currentLudoColour(Color colour) {
    final legacyIndex = _legacyLudoPlayerColours.indexOf(colour);
    return legacyIndex < 0 ? colour : ludoPlayerColours[legacyIndex];
  }

  LudoController _createController(List<LudoPlayer> players, Set<int> bots) {
    final controller = LudoController(
      players: players,
      botPlayers: bots,
      botDifficulty: LudoBotDifficulty.medium,
      diceRules: const LudoDiceRules.modern(),
      stepAnimationDuration: const Duration(milliseconds: 90),
      onDiceRolled: (_) =>
          unawaited(GameSoundService.play(GameSoundEffect.diceRoll)),
      autoMoveSingleChoice: false,
      onGameFinished: _onGameFinished,
    );
    final inactive = players.indexWhere(
      (player) => player.name == ludoInactiveSeatName,
    );
    if (inactive < 0) return controller;
    final initial = controller.state;
    controller.restore(
      initial.copyWith(
        winners: [inactive],
        pieces: [
          for (final piece in initial.pieces)
            piece.playerIndex == inactive
                ? piece.copyWith(trackPosition: LudoPiece.finished)
                : piece,
        ],
      ),
    );
    return controller;
  }

  void _onChanged() {
    if (!mounted) return;
    setState(() {});
    if (!_controller!.isAnimating) unawaited(_save());
    _maybeAutoMove();
  }

  Widget _playerAutoSwitch(LudoController controller, int seat) {
    final player = controller.state.players[seat];
    final name = gamePlayerName(context, player.name);
    final label = '${gameL10n(context).gameUiAutoPlay}: $name';
    return Expanded(
      child: Tooltip(
        message: label,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white),
            ),
            Semantics(
              label: label,
              child: Switch(
                key: ValueKey('ludo-auto-play-$seat'),
                value: controller.isBot(seat),
                activeTrackColor: player.color,
                onChanged: controller.state.isFinished
                    ? null
                    : (enabled) => controller.setBot(seat, enabled),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _togglePause() {
    final controller = _controller;
    if (controller == null || controller.state.isFinished) return;
    _autoMoveTimer?.cancel();
    setState(() => _paused = !_paused);
    _updatePlayback();
  }

  void _updatePlayback() {
    final controller = _controller;
    if (controller == null) return;
    if (_paused || !_inForeground || _dialogOpen) {
      _autoMoveTimer?.cancel();
      controller.pause();
    } else {
      controller.resume();
    }
  }

  Future<T?> _showGameDialog<T>(WidgetBuilder builder) async {
    _dialogOpen = true;
    _updatePlayback();
    try {
      return await showDialog<T>(context: context, builder: builder);
    } finally {
      _dialogOpen = false;
      if (mounted) _updatePlayback();
    }
  }

  // A turn with exactly one possible move needs no decision from the player.
  void _maybeAutoMove() {
    final controller = _controller;
    if (controller == null ||
        (_autoMoveTimer?.isActive ?? false) ||
        !controller.canSelectPiece ||
        controller.state.legalMoves.length != 1) {
      return;
    }
    final pieceId = controller.state.legalMoves.single.pieceId;
    _autoMoveTimer = Timer(const Duration(milliseconds: 450), () {
      if (!mounted || controller != _controller) return;
      if (!controller.canSelectPiece ||
          controller.state.legalMoves.length != 1 ||
          controller.state.legalMoves.single.pieceId != pieceId) {
        return;
      }
      unawaited(controller.selectPiece(pieceId));
    });
  }

  Future<void> _save() async {
    final controller = _controller;
    if (controller == null) return;
    try {
      await LudoSaveService.save(
        controller,
        rewarded: _rewarded,
        matchId: _matchId,
        paused: _paused,
      );
    } catch (error) {
      debugPrint('Ludo save failed: $error');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _inForeground = state == AppLifecycleState.resumed;
    _updatePlayback();
    if (!_inForeground) unawaited(_save());
  }

  void _onGameFinished(List<int> winnersInOrder) {
    final controller = _controller;
    final activeWinners = controller == null
        ? winnersInOrder
        : winnersInOrder
              .where((seat) => !_isInactiveSeat(controller.state, seat))
              .toList();
    if (activeWinners.isEmpty) {
      return;
    }
    unawaited(_recordMatch(activeWinners));
    if (_rewarded || activeWinners.first != 0) return;
    _rewarded = true;
    unawaited(_save());
    unawaited(_awardWin());
  }

  Future<void> _recordMatch(List<int> winnersInOrder) async {
    if (_matchRecorded) return;
    final controller = _controller;
    if (controller == null) return;
    final activeWinners = winnersInOrder
        .where((seat) => !_isInactiveSeat(controller.state, seat))
        .toList();
    if (activeWinners.isEmpty) return;

    _matchRecorded = true;
    try {
      await LudoMatchHistoryService.recordMatch(
        matchId: _matchId,
        players: [
          for (int seat = 0; seat < controller.state.players.length; seat++)
            if (!_isInactiveSeat(controller.state, seat))
              controller.state.players[seat].name,
        ],
        winner: controller.state.players[activeWinners.first].name,
      );
      await _save();
    } catch (error) {
      _matchRecorded = false;
      debugPrint('Ludo match history save failed: $error');
    }
  }

  Future<void> _showMatchStats() async {
    final stats = await LudoMatchHistoryService.loadStats();
    if (!mounted) return;
    await _showGameDialog<void>(
      (context) => AlertDialog(
        title: Text(gameL10n(context).gameUiLudoMatchStats),
        content: stats.isEmpty
            ? Text(gameL10n(context).gameUiNoCompletedMatchesYet)
            : SizedBox(
                width: 360,
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final stat in stats)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(gamePlayerName(context, stat.name)),
                        subtitle: Text(
                          gameL10n(context).gameUiPlayedWonLost(
                            (stat.played).toString(),
                            (stat.won).toString(),
                            (stat.lost).toString(),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(gameL10n(context).gameUiClose),
          ),
        ],
      ),
    );
  }

  Future<void> _awardWin() async {
    try {
      await PointService.addPoints(50, source: PointSource.game);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              gameL10n(context).gameUiLudoChampionYouEarned50Points,
            ),
          ),
        );
      }
    } catch (error) {
      debugPrint('Ludo reward failed: $error');
    }
  }

  Future<void> _newGame() async {
    final old = _controller;
    if (old == null) return;
    int count = _isTwoPlayerOppositeGame(old.state.players)
        ? 2
        : old.state.players.length;
    bool bots = old.botPlayers.any((seat) => seat != 0);
    final oldFirstName = old.state.players[0].name;
    final nameFields = [
      for (int slot = 0; slot < 4; slot++)
        TextEditingController(
          text: slot == 0 && oldFirstName != 'You' ? oldFirstName : '',
        ),
    ];
    final confirmed = await _showGameDialog<bool>(
      (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: Text(gameL10n(context).gameUiNewLudoGame),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 2, label: Text('2')),
                    ButtonSegment(value: 3, label: Text('3')),
                    ButtonSegment(value: 4, label: Text('4')),
                  ],
                  selected: {count},
                  onSelectionChanged: (selection) =>
                      update(() => count = selection.single),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(gameL10n(context).gameUiBotOpponents),
                  value: bots,
                  onChanged: (value) => update(() => bots = value),
                ),
                for (int slot = 0; slot < (bots ? 1 : count); slot++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: TextField(
                      key: ValueKey('ludo-name-$slot'),
                      controller: nameFields[slot],
                      maxLength: 12,
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        border: const OutlineInputBorder(),
                        isDense: true,
                        counterText: '',
                        labelText: gamePlayerName(
                          context,
                          slot == 0
                              ? GamePlayerNames.playerOne(fallback: 'You')
                              : 'Player ${slot + 1}',
                        ),
                      ),
                    ),
                  ),
                if (old.state.rollCount > 0)
                  Text(
                    gameL10n(
                      context,
                    ).gameUiStartingANewMatchReplacesYourSavedGame,
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(gameL10n(context).gameUiCancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(gameL10n(context).gameUiStartGame),
            ),
          ],
        ),
      ),
    );
    final typedNames = [for (final field in nameFields) field.text.trim()];
    if (!mounted) return;
    if (confirmed != true) return;
    final previousColours = old.state.players
        .map((player) => player.color)
        .toList();
    final colours = [
      ...previousColours,
      ...ludoPlayerColours.where((colour) => !previousColours.contains(colour)),
    ];
    final playerTemplates = _players(count, bots);
    final Color? twoPlayerOpponentColor = count == 2
        ? old
              .state
              .players[_isTwoPlayerOppositeGame(old.state.players) ? 2 : 1]
              .color
        : null;
    // Typed names map to the active seats in order; two-player games skip
    // the unused seat in the middle.
    final humanSlots = [
      for (int seat = 0; seat < playerTemplates.length; seat++)
        if (playerTemplates[seat].name != ludoInactiveSeatName) seat,
    ];
    final players = [
      for (int seat = 0; seat < playerTemplates.length; seat++)
        LudoPlayer(
          name: _typedName(
            typedNames,
            humanSlots.indexOf(seat),
            bots,
            playerTemplates[seat].name,
          ),
          color: count == 2 && seat == 2
              ? twoPlayerOpponentColor!
              : colours[seat],
        ),
    ];
    _autoMoveTimer?.cancel();
    _paused = false;
    final controller = _createController(players, _botSeats(count, bots));
    old.removeListener(_onChanged);
    old.dispose();
    _rewarded = false;
    _matchRecorded = false;
    _matchId = LudoMatchHistoryService.createMatchId();
    controller.addListener(_onChanged);
    setState(() => _controller = controller);
    _updatePlayback();
    await _save();
  }

  String _typedName(List<String> typed, int slot, bool bots, String fallback) {
    if (slot < 0 || (bots && slot > 0) || typed[slot].isEmpty) {
      return fallback;
    }
    return typed[slot];
  }

  Future<void> _chooseColours() async {
    final controller = _controller;
    if (controller == null || controller.isAnimating) return;
    final players = controller.state.players;
    final colours = players.map((player) => player.color).toList();
    final confirmed = await _showGameDialog<bool>(
      (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: Text(gameL10n(context).gameUiPlayerColours),
          content: SizedBox(
            width: 320,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (int seat = 0; seat < players.length; seat++)
                    if (players[seat].name != ludoInactiveSeatName)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(gamePlayerName(context, players[seat].name)),
                            const SizedBox(height: 4),
                            Wrap(
                              spacing: 4,
                              children: [
                                for (
                                  int colour = 0;
                                  colour < ludoPlayerColours.length;
                                  colour++
                                )
                                  Tooltip(
                                    message: localizedLudoColourNames(
                                      context,
                                    )[colour],
                                    child: IconButton(
                                      key: ValueKey(
                                        'ludo-colour-$seat-$colour',
                                      ),
                                      style: IconButton.styleFrom(
                                        backgroundColor:
                                            ludoPlayerColours[colour],
                                        foregroundColor:
                                            ThemeData.estimateBrightnessForColor(
                                                  ludoPlayerColours[colour],
                                                ) ==
                                                Brightness.dark
                                            ? Colors.white
                                            : Colors.black87,
                                      ),
                                      onPressed: () => update(() {
                                        final other = colours.indexOf(
                                          ludoPlayerColours[colour],
                                        );
                                        if (other >= 0) {
                                          colours[other] = colours[seat];
                                        }
                                        colours[seat] =
                                            ludoPlayerColours[colour];
                                      }),
                                      icon: Icon(
                                        colours[seat] ==
                                                ludoPlayerColours[colour]
                                            ? Icons.check_rounded
                                            : Icons.circle_outlined,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(gameL10n(context).gameUiCancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(gameL10n(context).gameUiApply),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (confirmed == true) {
      controller.restore(
        controller.state.copyWith(
          players: [
            for (int seat = 0; seat < players.length; seat++)
              LudoPlayer(name: players[seat].name, color: colours[seat]),
          ],
        ),
      );
      await _save();
    }
  }

  @override
  void dispose() {
    _autoMoveTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    final controller = _controller;
    if (controller != null) {
      controller.removeListener(_onChanged);
      unawaited(_save());
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B1E62),
      appBar: AppBar(
        title: Text(gameL10n(context).gameUiLudo),
        actions: [
          IconButton(
            tooltip: gameL10n(context).gameUiMatchStats,
            onPressed: _showMatchStats,
            icon: const Icon(Icons.leaderboard_outlined),
          ),
          IconButton(
            tooltip: gameL10n(context).gameUiPlayerColours,
            onPressed: _controller == null || _controller!.isAnimating
                ? null
                : _chooseColours,
            icon: const Icon(Icons.palette_outlined),
          ),
          IconButton(
            tooltip: gameL10n(context).gameUiNewGame,
            onPressed: _controller == null || _controller!.isAnimating
                ? null
                : _newGame,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _controller == null
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.smart_toy_outlined,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            gameL10n(context).gameUiAutoPlay,
                            style: const TextStyle(color: Colors.white),
                          ),
                        ),
                        IconButton(
                          key: const ValueKey('ludo-pause'),
                          tooltip: _paused
                              ? gameL10n(context).gameUiResume
                              : gameL10n(context).gameUiPause,
                          onPressed: _controller!.state.isFinished
                              ? null
                              : _togglePause,
                          color: Colors.white,
                          icon: Icon(
                            _paused
                                ? Icons.play_arrow_rounded
                                : Icons.pause_rounded,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Row(
                    children: [
                      for (
                        int seat = 0;
                        seat < _controller!.state.players.length;
                        seat++
                      )
                        if (!_isInactiveSeat(_controller!.state, seat))
                          _playerAutoSwitch(_controller!, seat),
                    ],
                  ),
                  Expanded(child: LudoBoardView(controller: _controller!)),
                ],
              ),
            ),
    );
  }
}
