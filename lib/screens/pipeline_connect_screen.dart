import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../widgets/game_background.dart';
import '../widgets/game_board_layout.dart';

import '../l10n/game_localizations.dart';
import '../services/game_sound_service.dart';
import '../services/pipeline_connect_service.dart';
import '../widgets/game_hint_purchase.dart';
import '../widgets/level_picker_dialog.dart';

class PipelineConnectScreen extends StatefulWidget {
  const PipelineConnectScreen({super.key});

  @override
  State<PipelineConnectScreen> createState() => _PipelineConnectScreenState();
}

class _PipelineConnectScreenState extends State<PipelineConnectScreen> {
  Set<int> _completedLevels = {};
  late PipelineLevel _board;
  late Set<int> _connected;
  int _level = 1;
  int _moves = 0;
  bool _loading = true;
  bool _dialogOpen = false;

  @override
  void initState() {
    super.initState();
    _loadProgress();
  }

  Future<void> _loadProgress() async {
    final completed = await PipelineConnectService.loadCompletedLevels();
    var selected = await PipelineConnectService.loadSelectedLevel();
    if (!PipelineConnectService.isUnlocked(selected, completed)) {
      selected = 1;
      while (selected < PipelineConnectService.levelCount &&
          completed.contains(selected)) {
        selected++;
      }
    }
    if (!mounted) return;
    setState(() {
      _completedLevels = completed;
      _prepareLevel(selected);
      _loading = false;
    });
  }

  void _prepareLevel(int level) {
    _level = level;
    _board = PipelineConnectService.generateLevel(level);
    _connected = PipelineConnectService.connectedIndices(_board);
    _moves = 0;
    unawaited(PipelineConnectService.saveSelectedLevel(level));
  }

  void _startLevel(int level) {
    if (!PipelineConnectService.isUnlocked(level, _completedLevels)) return;
    setState(() => _prepareLevel(level));
  }

  void _tapCell(int index) {
    if (_dialogOpen) return;
    final next = PipelineConnectService.rotateCell(_board, index);
    if (identical(next, _board)) return;
    final connected = PipelineConnectService.connectedIndices(next);
    setState(() {
      _board = next;
      _connected = connected;
      _moves++;
    });
    if (PipelineConnectService.isSolved(next)) {
      unawaited(GameSoundService.play(GameSoundEffect.win));
      unawaited(_finishLevel());
    } else {
      unawaited(GameSoundService.play(GameSoundEffect.click));
    }
  }

  Future<void> _useHint() async {
    if (_dialogOpen) return;
    final hinted = PipelineConnectService.applyHint(_board);
    if (hinted == null) return;
    final confirmed = await purchaseGameHint(context);
    if (!confirmed || !mounted) return;
    final connected = PipelineConnectService.connectedIndices(hinted);
    setState(() {
      _board = hinted;
      _connected = connected;
    });
    if (PipelineConnectService.isSolved(hinted)) {
      unawaited(GameSoundService.play(GameSoundEffect.win));
      unawaited(_finishLevel());
    }
  }

  Future<void> _showLevelPicker() async {
    final selected = await showDialog<int>(
      context: context,
      builder: (_) => LevelPickerDialog(
        levelCount: PipelineConnectService.levelCount,
        isUnlocked: (level) =>
            PipelineConnectService.isUnlocked(level, _completedLevels),
        isCompleted: _completedLevels.contains,
        currentLevel: _level,
        levelKeyPrefix: 'pipeline',
      ),
    );
    if (selected != null && mounted) _startLevel(selected);
  }

  Future<void> _finishLevel() async {
    _dialogOpen = true;
    final completedLevel = _level;
    final rewarded = await PipelineConnectService.completeLevel(_board);
    if (!mounted) {
      _dialogOpen = false;
      return;
    }
    setState(() => _completedLevels.add(completedLevel));

    final hasNext = completedLevel < PipelineConnectService.levelCount;
    final action = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.hub_rounded, size: 42),
        title: Text(gameL10n(context).gameUiPipelineConnected),
        content: Text(
          rewarded
              ? gameL10n(context).gameUiPictureCompleteInMovesYouEarnedPoints(
                  _moves.toString(),
                  PipelineConnectService.rewardPerLevel.toString(),
                )
              : gameL10n(
                  context,
                ).gameUiPictureCompleteInMoves(_moves.toString()),
          textAlign: TextAlign.center,
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, 'levels'),
            child: Text(gameL10n(context).gameUiLevels),
          ),
          if (hasNext)
            FilledButton.icon(
              onPressed: () => Navigator.pop(dialogContext, 'next'),
              icon: const Icon(Icons.arrow_forward_rounded),
              label: Text(gameL10n(context).gameUiPipelineNextLevel),
            )
          else
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, 'levels'),
              child: Text(gameL10n(context).gameUiPipelineAllComplete),
            ),
        ],
      ),
    );
    _dialogOpen = false;
    if (!mounted) return;
    if (action == 'next' && hasNext) {
      _startLevel(completedLevel + 1);
    } else if (action == 'levels') {
      _showLevelPicker();
    }
  }

  @override
  Widget build(BuildContext context) => GamePage(builder: _buildGame);

  Widget _buildGame(BuildContext context) {
    final l10n = gameL10n(context);
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.gameUiPipelineConnect),
        actions: [
          IconButton(
            tooltip: l10n.gameUiHint20Pts,
            onPressed: _loading ? null : _useHint,
            icon: const Icon(Icons.lightbulb_outline_rounded),
          ),
          IconButton(
            tooltip: l10n.gameUiLevels,
            onPressed: _loading ? null : _showLevelPicker,
            icon: const Icon(Icons.grid_view_rounded),
          ),
          IconButton(
            tooltip: l10n.gameUiNewGame,
            onPressed: _loading
                ? null
                : () => setState(() => _prepareLevel(_level)),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: GameBoardLayout(
                maxBoardWidth: 520,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                header: [
                  Row(
                    children: [
                      IconButton(
                        tooltip: l10n.learningControlPrevious,
                        onPressed:
                            _level > 1 &&
                                PipelineConnectService.isUnlocked(
                                  _level - 1,
                                  _completedLevels,
                                )
                            ? () => _startLevel(_level - 1)
                            : null,
                        icon: const Icon(Icons.chevron_left_rounded),
                      ),
                      Expanded(
                        child: Column(
                          children: [
                            Text(
                              l10n.gameUiLevel('$_level', '${PipelineConnectService.levelCount}'),
                              style: Theme.of(context).textTheme.titleLarge
                                  ?.copyWith(fontWeight: FontWeight.bold),
                            ),
                            Text(
                              l10n.gameUiMoves9d0612c(
                                _level.toString(),
                                PipelineConnectService.levelCount.toString(),
                                _board.gridSize.toString(),
                                _board.gridSize.toString(),
                                _moves.toString(),
                              ),
                              textAlign: TextAlign.center,
                              style: TextStyle(color: colors.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: l10n.next,
                        onPressed:
                            _level < PipelineConnectService.levelCount &&
                                PipelineConnectService.isUnlocked(
                                  _level + 1,
                                  _completedLevels,
                                )
                            ? () => _startLevel(_level + 1)
                            : null,
                        icon: const Icon(Icons.chevron_right_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.gameUiPipelineConnectHint,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: colors.onSurfaceVariant),
                  ),
                  const SizedBox(height: 16),
                ],
                boardBuilder: (width) => AspectRatio(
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
                        key: const ValueKey('pipeline-grid'),
                        padding: EdgeInsets.zero,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _board.cells.length,
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: _board.gridSize,
                          crossAxisSpacing: 4,
                          mainAxisSpacing: 4,
                        ),
                        itemBuilder: (context, index) {
                          final cell = _board.cells[index];
                          final energized = _connected.contains(index);
                          return _PipeTile(
                            key: ValueKey('pipeline-cell-$index'),
                            cell: cell,
                            energized: energized,
                            onTap: () => _tapCell(index),
                          );
                        },
                      ),
                    ),
                  ),
                ),
                controls: const [],
              ),
            ),
    );
  }
}

class _PipeTile extends StatelessWidget {
  const _PipeTile({
    super.key,
    required this.cell,
    required this.energized,
    required this.onTap,
  });

  final PipeCell cell;
  final bool energized;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final pipeColor = energized
        ? colors.primary
        : colors.onSurfaceVariant.withValues(alpha: 0.72);
    final bgColor = cell.shape == PipeShape.blocked
        ? colors.errorContainer.withValues(alpha: 0.45)
        : cell.locked
        ? Colors.green.withValues(alpha: 0.16)
        : energized
        ? colors.primaryContainer.withValues(alpha: 0.55)
        : colors.surface;

    return Material(
      color: bgColor,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: cell.isInteractive ? onTap : null,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (cell.shape == PipeShape.blocked)
              Center(
                child: Icon(
                  Icons.shield_outlined,
                  color: colors.error,
                  size: 22,
                ),
              )
            else
              CustomPaint(
                painter: _PipePainter(
                  mask: PipelineConnectService.openSides(cell),
                  color: pipeColor,
                  isStart: cell.isStart,
                  isEnd: cell.isEnd,
                  energized: energized,
                ),
              ),
            if (cell.isStart || cell.isEnd)
              Align(
                alignment: Alignment.topLeft,
                child: Container(
                  margin: const EdgeInsets.all(3),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: cell.isStart
                        ? colors.primary
                        : energized
                        ? Colors.green.shade600
                        : colors.tertiary,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    cell.isStart ? 'GIT' : 'PROD',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PipePainter extends CustomPainter {
  const _PipePainter({
    required this.mask,
    required this.color,
    required this.isStart,
    required this.isEnd,
    required this.energized,
  });

  final int mask;
  final Color color;
  final bool isStart;
  final bool isEnd;
  final bool energized;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final strokeWidth = math.min(size.width, size.height) * 0.22;
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    if ((mask & 1) != 0) {
      canvas.drawLine(center, Offset(center.dx, 0), paint);
    }
    if ((mask & 2) != 0) {
      canvas.drawLine(center, Offset(size.width, center.dy), paint);
    }
    if ((mask & 4) != 0) {
      canvas.drawLine(center, Offset(center.dx, size.height), paint);
    }
    if ((mask & 8) != 0) {
      canvas.drawLine(center, Offset(0, center.dy), paint);
    }

    final hubPaint = Paint()
      ..color = (isStart || isEnd) && energized ? Colors.green.shade500 : color
      ..style = PaintingStyle.fill;
    canvas.drawCircle(
      center,
      (isStart || isEnd) ? strokeWidth * 0.85 : strokeWidth * 0.55,
      hubPaint,
    );
  }

  @override
  bool shouldRepaint(_PipePainter oldDelegate) =>
      oldDelegate.mask != mask ||
      oldDelegate.color != color ||
      oldDelegate.energized != energized;
}
