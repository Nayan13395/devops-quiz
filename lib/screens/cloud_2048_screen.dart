import 'dart:async';

import 'package:flutter/material.dart';
import '../widgets/game_background.dart';
import 'package:flutter/services.dart';

import '../l10n/game_localizations.dart';
import '../services/cloud_2048_service.dart';
import '../services/game_sound_service.dart';
import '../services/point_service.dart';
import '../widgets/game_board_layout.dart';

class Cloud2048Screen extends StatefulWidget {
  const Cloud2048Screen({super.key});

  @override
  State<Cloud2048Screen> createState() => _Cloud2048ScreenState();
}

class _Cloud2048ScreenState extends State<Cloud2048Screen> {
  late List<int> _grid;
  List<int>? _previousGrid;
  int _previousScore = 0;
  int _score = 0;
  int _bestScore = 0;
  bool _wonNotified = false;
  bool _loading = true;
  Offset _dragDelta = Offset.zero;

  @override
  void initState() {
    super.initState();
    _grid = Cloud2048Service.newGame();
    _loadBest();
  }

  Future<void> _loadBest() async {
    final best = await Cloud2048Service.loadBestScore();
    if (!mounted) return;
    setState(() {
      _bestScore = best;
      _loading = false;
    });
  }

  void _newGame() {
    setState(() {
      _grid = Cloud2048Service.newGame();
      _previousGrid = null;
      _previousScore = 0;
      _score = 0;
      _wonNotified = false;
    });
  }

  void _undo() {
    final prev = _previousGrid;
    if (prev == null) return;
    setState(() {
      _grid = prev;
      _score = _previousScore;
      _previousGrid = null;
    });
  }

  Future<void> _applyMove(Cloud2048Direction direction) async {
    final result = Cloud2048Service.move(_grid, direction);
    if (!result.moved) return;

    final nextScore = _score + result.gainedScore;
    final nextBest = nextScore > _bestScore ? nextScore : _bestScore;

    setState(() {
      _previousGrid = _grid;
      _previousScore = _score;
      _grid = result.grid;
      _score = nextScore;
      _bestScore = nextBest;
    });

    unawaited(Cloud2048Service.saveBestScore(nextBest));
    unawaited(
      GameSoundService.play(
        result.mergedValues.isNotEmpty
            ? GameSoundEffect.correct
            : GameSoundEffect.click,
      ),
    );

    if (result.mergedValues.isNotEmpty) {
      final bonus = await Cloud2048Service.claimMilestones(result.mergedValues);
      if (bonus > 0 && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('+${formatPointValue(bonus)} pts!'),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }

    if (!mounted) return;

    if (!_wonNotified && Cloud2048Service.hasReached2048(_grid)) {
      _wonNotified = true;
      unawaited(GameSoundService.play(GameSoundEffect.win));
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          icon: const Icon(Icons.cloud_done_rounded, size: 42),
          title: Text(gameL10n(context).gameUiCloud2048Victory),
          content: Text('${gameL10n(context).gameUiCloud2048Score}: $_score'),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                _newGame();
              },
              child: Text(gameL10n(context).gameUiNewGame),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(gameL10n(context).gameUiCloud2048KeepPlaying),
            ),
          ],
        ),
      );
      return;
    }

    if (!Cloud2048Service.hasAvailableMoves(_grid)) {
      unawaited(GameSoundService.play(GameSoundEffect.incorrect));
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          icon: const Icon(Icons.grid_off_rounded, size: 42),
          title: Text(gameL10n(context).gameUiCloud2048GameOver),
          content: Text('${gameL10n(context).gameUiCloud2048Score}: $_score'),
          actions: [
            FilledButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                _newGame();
              },
              child: Text(gameL10n(context).gameUiNewGame),
            ),
          ],
        ),
      );
    }
  }

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowUp) {
      unawaited(_applyMove(Cloud2048Direction.up));
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowDown) {
      unawaited(_applyMove(Cloud2048Direction.down));
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowLeft) {
      unawaited(_applyMove(Cloud2048Direction.left));
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowRight) {
      unawaited(_applyMove(Cloud2048Direction.right));
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Color _tileColor(int value, ColorScheme colors) => switch (value) {
    0 => colors.surface,
    2 => const Color(0xFFE3F2FD),
    4 => const Color(0xFFBBDEFB),
    8 => const Color(0xFF81D4FA),
    16 => const Color(0xFF4FC3F7),
    32 => const Color(0xFF29B6F6),
    64 => const Color(0xFF0288D1),
    128 => const Color(0xFF7E57C2),
    256 => const Color(0xFF5E35B1),
    512 => const Color(0xFFFF9800),
    1024 => const Color(0xFFF57C00),
    2048 => const Color(0xFF2E7D32),
    _ => const Color(0xFF1B5E20),
  };

  Color _tileTextColor(int value, ColorScheme colors) {
    if (value == 0) return colors.onSurface;
    if (value <= 16) return const Color(0xFF0D2B45);
    return Colors.white;
  }

  @override
  Widget build(BuildContext context) => GamePage(builder: _buildGame);

  Widget _buildGame(BuildContext context) {
    final l10n = gameL10n(context);
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.gameUiCloud2048),
        actions: [
          IconButton(
            tooltip: l10n.gameUiCloud2048Undo,
            onPressed: _previousGrid == null ? null : _undo,
            icon: const Icon(Icons.undo_rounded),
          ),
          IconButton(
            tooltip: l10n.gameUiNewGame,
            onPressed: _newGame,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Focus(
              autofocus: true,
              onKeyEvent: _onKeyEvent,
              child: SafeArea(
                child: GameBoardLayout(
                  maxBoardWidth: 460,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  header: [
                    Row(
                      children: [
                        Expanded(
                          child: _ScoreChip(
                            label: l10n.gameUiCloud2048Score,
                            value: _score.toString(),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _ScoreChip(
                            label: l10n.gameUiCloud2048Best,
                            value: _bestScore.toString(),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      l10n.gameUiCloud2048SwipeHint,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: colors.onSurfaceVariant),
                    ),
                    const SizedBox(height: 14),
                  ],
                  boardBuilder: (width) => GestureDetector(
                    onPanStart: (_) => _dragDelta = Offset.zero,
                    onPanUpdate: (details) => _dragDelta += details.delta,
                    onPanEnd: (_) {
                      if (_dragDelta.distance < 20) return;
                      if (_dragDelta.dx.abs() > _dragDelta.dy.abs()) {
                        unawaited(
                          _applyMove(
                            _dragDelta.dx > 0
                                ? Cloud2048Direction.right
                                : Cloud2048Direction.left,
                          ),
                        );
                      } else {
                        unawaited(
                          _applyMove(
                            _dragDelta.dy > 0
                                ? Cloud2048Direction.down
                                : Cloud2048Direction.up,
                          ),
                        );
                      }
                    },
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: colors.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: colors.outlineVariant),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: GridView.builder(
                            key: const ValueKey('cloud-2048-grid'),
                            padding: EdgeInsets.zero,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: _grid.length,
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: Cloud2048Service.gridSize,
                                  crossAxisSpacing: 8,
                                  mainAxisSpacing: 8,
                                ),
                            itemBuilder: (context, index) {
                              final value = _grid[index];
                              final bg = _tileColor(value, colors);
                              final fg = _tileTextColor(value, colors);
                              return AnimatedContainer(
                                key: ValueKey('cloud-2048-cell-$index'),
                                duration: const Duration(milliseconds: 120),
                                decoration: BoxDecoration(
                                  color: bg,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: value == 0
                                    ? const SizedBox.shrink()
                                    : Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Text(
                                            '$value',
                                            style: TextStyle(
                                              color: fg,
                                              fontSize: value >= 1024 ? 18 : 22,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            Cloud2048Service.tierLabel(value),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: fg.withValues(alpha: 0.9),
                                              fontSize: 10,
                                              fontWeight: FontWeight.w600,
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
                  controls: [
                    const SizedBox(height: 14),
                    // Accessible directional pad for one-handed / desktop play.
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton.filledTonal(
                          key: const ValueKey('cloud-2048-left'),
                          onPressed: () => _applyMove(Cloud2048Direction.left),
                          icon: const Icon(Icons.arrow_back_rounded),
                        ),
                        const SizedBox(width: 8),
                        Column(
                          children: [
                            IconButton.filledTonal(
                              key: const ValueKey('cloud-2048-up'),
                              onPressed: () =>
                                  _applyMove(Cloud2048Direction.up),
                              icon: const Icon(Icons.arrow_upward_rounded),
                            ),
                            const SizedBox(height: 6),
                            IconButton.filledTonal(
                              key: const ValueKey('cloud-2048-down'),
                              onPressed: () =>
                                  _applyMove(Cloud2048Direction.down),
                              icon: const Icon(Icons.arrow_downward_rounded),
                            ),
                          ],
                        ),
                        const SizedBox(width: 8),
                        IconButton.filledTonal(
                          key: const ValueKey('cloud-2048-right'),
                          onPressed: () => _applyMove(Cloud2048Direction.right),
                          icon: const Icon(Icons.arrow_forward_rounded),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

class _ScoreChip extends StatelessWidget {
  const _ScoreChip({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.labelMedium?.copyWith(color: colors.onSurfaceVariant),
          ),
          Text(
            value,
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}
