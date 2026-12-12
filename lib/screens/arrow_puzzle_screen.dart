import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../widgets/game_background.dart';

import '../l10n/app_localizations.dart';
import '../l10n/game_localizations.dart';
import '../services/arrow_puzzle_service.dart';
import '../services/game_sound_service.dart';
import '../services/point_service.dart';
import '../widgets/game_hint_purchase.dart';
import '../widgets/level_picker_dialog.dart';

const _boardPaddingCells = 0.6;
const _headLengthCells = 0.34;

class ArrowPuzzleScreen extends StatefulWidget {
  const ArrowPuzzleScreen({super.key});

  @override
  State<ArrowPuzzleScreen> createState() => _ArrowPuzzleScreenState();
}

class _RepaintTick extends ChangeNotifier {
  void ping() => notifyListeners();
}

class _ArrowPuzzleScreenState extends State<ArrowPuzzleScreen>
    with TickerProviderStateMixin {
  Set<int> _completedLevels = {};
  late ArrowPuzzleLevel _board;
  final Set<int> _removed = {};
  final Map<int, AnimationController> _slides = {};
  final _tick = _RepaintTick();
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 380),
  );
  int? _shakeId;
  Map<int, Set<int>> _hints = {};
  final _zoom = TransformationController();
  final _viewport = GlobalKey();
  bool _buyingHint = false;
  Set<int> get _levelHints => _hints[_level] ?? const <int>{};
  int _lives = ArrowPuzzleService.livesFor(1);
  int _level = 1;
  bool _loading = true;
  bool _dialogOpen = false;

  @override
  void initState() {
    super.initState();
    _loadProgress();
  }

  @override
  void dispose() {
    _disposeSlides();
    _shake.dispose();
    _zoom.dispose();
    _tick.dispose();
    super.dispose();
  }

  void _disposeSlides() {
    for (final controller in _slides.values) {
      controller.dispose();
    }
    _slides.clear();
  }

  Future<void> _loadProgress() async {
    final completed = await ArrowPuzzleService.loadCompletedLevels();
    final hints = await ArrowPuzzleService.loadHints();
    var selected = await ArrowPuzzleService.loadSelectedLevel();
    if (!ArrowPuzzleService.isUnlocked(selected, completed)) {
      selected = 1;
      while (selected < ArrowPuzzleService.levelCount &&
          completed.contains(selected)) {
        selected++;
      }
    }
    if (!mounted) return;
    setState(() {
      _completedLevels = completed;
      _hints = hints;
      _prepareLevel(selected);
      _loading = false;
    });
  }

  void _prepareLevel(int level) {
    _disposeSlides();
    _shake.reset();
    _level = level;
    _board = ArrowPuzzleService.generateLevel(level);
    _removed.clear();
    _shakeId = null;
    _zoom.value = Matrix4.identity();
    _lives = ArrowPuzzleService.livesFor(level);
    unawaited(ArrowPuzzleService.saveSelectedLevel(level));
  }

  void _startLevel(int level) {
    if (!ArrowPuzzleService.isUnlocked(level, _completedLevels)) return;
    setState(() => _prepareLevel(level));
  }

  int? _stickAt(Offset local, double cell) {
    final point = Offset(
      local.dx / cell - _boardPaddingCells,
      local.dy / cell - _boardPaddingCells,
    );
    int? best;
    var bestDistance = 0.5;
    for (final stick in _board.sticks) {
      if (_removed.contains(stick.id)) continue;
      for (var i = 0; i + 1 < stick.cells.length; i++) {
        final distance = _distanceToSegment(
          point,
          Offset(stick.cells[i].$2.toDouble(), stick.cells[i].$1.toDouble()),
          Offset(
            stick.cells[i + 1].$2.toDouble(),
            stick.cells[i + 1].$1.toDouble(),
          ),
        );
        if (distance < bestDistance) {
          bestDistance = distance;
          best = stick.id;
        }
      }
    }
    return best;
  }

  void _onTap(Offset local, double cell) {
    if (_dialogOpen || _buyingHint || _lives == 0) return;
    final id = _stickAt(local, cell);
    if (id == null) return;
    final stick = _board.sticks[id];
    if (ArrowPuzzleService.isBlocked(_board, _removed, stick)) {
      _bump(id);
    } else {
      _slideOut(stick);
    }
  }

  void _bump(int id) {
    unawaited(GameSoundService.play(GameSoundEffect.incorrect));
    setState(() {
      _lives--;
      _shakeId = id;
    });
    _shake.forward(from: 0);
    if (_lives == 0) unawaited(_showOutOfLives());
  }

  void _slideOut(ArrowStick stick) {
    unawaited(GameSoundService.play(GameSoundEffect.click));
    final travel = _travelOf(stick);
    final controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: (travel * 45).round().clamp(240, 1400)),
    );
    final level = _level;
    controller.addListener(_tick.ping);
    controller.addStatusListener((status) {
      if (status != AnimationStatus.completed || !mounted || level != _level) {
        return;
      }
      if (_removed.length == _board.sticks.length &&
          _slides.values.every((slide) => slide.isCompleted)) {
        unawaited(_finishLevel());
      }
    });
    setState(() {
      _removed.add(stick.id);
      _slides[stick.id] = controller;
    });
    controller.forward();
  }

  double _travelOf(ArrowStick stick) =>
      (ArrowPuzzleService.exitDistance(_board, stick) + stick.cells.length * 2)
          .toDouble();

  ArrowStick? get _nextHint =>
      _loading ||
          _dialogOpen ||
          _lives == 0 ||
          _buyingHint ||
          _levelHints.length >= ArrowPuzzleService.hintsPerLevel
      ? null
      : ArrowPuzzleService.freeStick(
          _board,
          _removed,
          alreadyHinted: _levelHints,
        );

  Future<void> _useHint() async {
    final stick = _nextHint;
    if (stick == null) return;
    final level = _level;
    setState(() => _buyingHint = true);
    try {
      if (!await purchaseGameHint(context)) return;
      final hints = _hints.putIfAbsent(level, () => <int>{})..add(stick.id);
      await ArrowPuzzleService.saveHints(level, hints);
    } finally {
      if (mounted) setState(() => _buyingHint = false);
    }
  }

  void _setZoom(double scale) {
    final size = _viewport.currentContext?.size;
    if (size == null) return;
    final center = size.center(Offset.zero);
    final scene = _zoom.toScene(center);
    final offset = center - scene * scale;
    _zoom.value = Matrix4.diagonal3Values(scale, scale, 1)
      ..setTranslationRaw(
        offset.dx.clamp(size.width * (1 - scale), 0.0),
        offset.dy.clamp(size.height * (1 - scale), 0.0),
        0,
      );
  }

  Future<void> _showLevelPicker() async {
    final selected = await showDialog<int>(
      context: context,
      builder: (_) => LevelPickerDialog(
        levelCount: ArrowPuzzleService.levelCount,
        isUnlocked: (level) =>
            ArrowPuzzleService.isUnlocked(level, _completedLevels),
        isCompleted: _completedLevels.contains,
        currentLevel: _level,
        levelKeyPrefix: 'arrow-puzzle',
      ),
    );
    if (selected != null && mounted) _startLevel(selected);
  }

  Future<void> _finishLevel() async {
    _dialogOpen = true;
    unawaited(GameSoundService.play(GameSoundEffect.win));
    final completedLevel = _level;
    final rewarded = await ArrowPuzzleService.completeLevel(completedLevel);
    if (!mounted) {
      _dialogOpen = false;
      return;
    }
    setState(() => _completedLevels.add(completedLevel));
    final l10n = gameL10n(context);
    final hasNext = completedLevel < ArrowPuzzleService.levelCount;
    final action = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.emoji_events_rounded, size: 42),
        title: Text(l10n.gameUiLevelComplete(completedLevel.toString())),
        content: rewarded
            ? Text(
                l10n.gameUiYouEarnedPoints(
                  formatPointValue(ArrowPuzzleService.rewardPerLevel),
                ),
                textAlign: TextAlign.center,
              )
            : null,
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, 'levels'),
            child: Text(l10n.gameUiLevels),
          ),
          if (hasNext)
            FilledButton.icon(
              onPressed: () => Navigator.pop(dialogContext, 'next'),
              icon: const Icon(Icons.arrow_forward_rounded),
              label: Text(l10n.next),
            ),
        ],
      ),
    );
    _dialogOpen = false;
    if (!mounted) return;
    if (action == 'next' && hasNext) {
      _startLevel(completedLevel + 1);
    } else if (action == 'levels') {
      unawaited(_showLevelPicker());
    }
  }

  Future<void> _showOutOfLives() async {
    _dialogOpen = true;
    await Future<void>.delayed(const Duration(milliseconds: 450));
    if (!mounted) {
      _dialogOpen = false;
      return;
    }
    final l10n = gameL10n(context);
    final action = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.heart_broken_rounded, size: 42),
        title: Text(l10n.gameUiOutOfLives),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, 'levels'),
            child: Text(l10n.gameUiLevels),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, 'retry'),
            child: Text(l10n.gameUiTryAgain),
          ),
        ],
      ),
    );
    _dialogOpen = false;
    if (!mounted) return;
    if (action == 'levels') {
      unawaited(_showLevelPicker());
    } else {
      setState(() => _prepareLevel(_level));
    }
  }

  @override
  Widget build(BuildContext context) => GamePage(builder: _buildGame);

  Widget _buildGame(BuildContext context) {
    final l10n = gameL10n(context);
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.gameUiArrowPuzzle),
        actions: [
          IconButton(
            tooltip: l10n.gameUiHint20Pts,
            onPressed: _nextHint == null ? null : _useHint,
            icon: Badge(
              label: Text(
                '${ArrowPuzzleService.hintsPerLevel - _levelHints.length}',
              ),
              child: const Icon(Icons.lightbulb_outline_rounded),
            ),
          ),
          IconButton(
            tooltip: l10n.gameUiLevels,
            onPressed: _loading || _buyingHint ? null : _showLevelPicker,
            icon: const Icon(Icons.grid_view_rounded),
          ),
          IconButton(
            tooltip: l10n.gameUiNewGame,
            onPressed: _loading || _buyingHint
                ? null
                : () => setState(() => _prepareLevel(_level)),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: Column(
                children: [
                  _header(context, l10n, colors),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 4,
                    ),
                    child: Text(
                      l10n.gameUiArrowPuzzleHint,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: colors.onSurfaceVariant),
                    ),
                  ),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final span = _boardPaddingCells * 2;
                        final cell = math.min(
                          64.0,
                          math.min(
                            constraints.maxWidth / (_board.cols - 1 + span),
                            constraints.maxHeight / (_board.rows - 1 + span),
                          ),
                        );
                        return InteractiveViewer(
                          key: _viewport,
                          transformationController: _zoom,
                          maxScale: 4,
                          child: Center(
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTapUp: (details) =>
                                  _onTap(details.localPosition, cell),
                              child: SizedBox(
                                key: const ValueKey('arrow-puzzle-board'),
                                width: (_board.cols - 1 + span) * cell,
                                height: (_board.rows - 1 + span) * cell,
                                child: ClipRect(
                                  child: CustomPaint(
                                    painter: _ArrowBoardPainter(
                                      level: _board,
                                      removed: _removed,
                                      slides: _slides,
                                      cell: cell,
                                      shakeId: _shakeId,
                                      shake: _shake,
                                      hintIds: {
                                        for (final id in _levelHints)
                                          if (!_removed.contains(id) &&
                                              !ArrowPuzzleService.isBlocked(
                                                _board,
                                                _removed,
                                                _board.sticks[id],
                                              ))
                                            id,
                                      },
                                      repaint: Listenable.merge([
                                        _tick,
                                        _shake,
                                      ]),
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
                  ValueListenableBuilder<Matrix4>(
                    valueListenable: _zoom,
                    builder: (context, matrix, _) {
                      final scale = matrix.getMaxScaleOnAxis();
                      final smaller = (scale / 1.5).clamp(1.0, 4.0);
                      final larger = (scale * 1.5).clamp(1.0, 4.0);
                      return Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton(
                            tooltip: '${(smaller * 100).round()}%',
                            icon: const Icon(Icons.zoom_out),
                            onPressed: scale > 1
                                ? () => _setZoom(smaller)
                                : null,
                          ),
                          TextButton(
                            onPressed: () => _setZoom(1),
                            child: Tooltip(
                              message: l10n.gameUiResetZoom,
                              child: Text('${(scale * 100).round()}%'),
                            ),
                          ),
                          IconButton(
                            tooltip: '${(larger * 100).round()}%',
                            icon: const Icon(Icons.zoom_in),
                            onPressed: scale < 4
                                ? () => _setZoom(larger)
                                : null,
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
    );
  }

  Widget _header(
    BuildContext context,
    AppLocalizations l10n,
    ColorScheme colors,
  ) {
    final canGoBack =
        _level > 1 &&
        ArrowPuzzleService.isUnlocked(_level - 1, _completedLevels);
    final canGoNext =
        _level < ArrowPuzzleService.levelCount &&
        ArrowPuzzleService.isUnlocked(_level + 1, _completedLevels);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            tooltip: l10n.learningControlPrevious,
            onPressed: canGoBack && !_buyingHint
                ? () => _startLevel(_level - 1)
                : null,
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          Column(
            key: const ValueKey('arrow-puzzle-header'),
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l10n.gameUiLevel(
                  _level.toString(),
                  ArrowPuzzleService.levelCount.toString(),
                ),
                style: TextStyle(
                  color: colors.onSurface,
                  fontWeight: FontWeight.w800,
                  fontSize: 20,
                ),
              ),
              const SizedBox(height: 2),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (
                    var life = 0;
                    life < ArrowPuzzleService.livesFor(_level);
                    life++
                  )
                    Icon(
                      life < _lives
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      key: ValueKey('arrow-puzzle-life-$life'),
                      size: 22,
                      color: life < _lives
                          ? const Color(0xFFFF5A5F)
                          : const Color(0xFFB0B7C3),
                    ),
                ],
              ),
            ],
          ),
          IconButton(
            tooltip: l10n.next,
            onPressed: canGoNext && !_buyingHint
                ? () => _startLevel(_level + 1)
                : null,
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ],
      ),
    );
  }
}

double _distanceToSegment(Offset point, Offset a, Offset b) {
  final segment = b - a;
  final lengthSquared = segment.distanceSquared;
  if (lengthSquared == 0) return (point - a).distance;
  final t =
      (((point - a).dx * segment.dx + (point - a).dy * segment.dy) /
              lengthSquared)
          .clamp(0.0, 1.0);
  return (point - (a + segment * t)).distance;
}

class _ArrowBoardPainter extends CustomPainter {
  _ArrowBoardPainter({
    required this.level,
    required this.removed,
    required this.slides,
    required this.cell,
    required this.shakeId,
    required this.shake,
    required this.hintIds,
    required Listenable repaint,
  }) : super(repaint: repaint);

  final ArrowPuzzleLevel level;
  final Set<int> removed;
  final Map<int, AnimationController> slides;
  final double cell;
  final int? shakeId;
  final Animation<double> shake;
  final Set<int> hintIds;

  Offset _pixel(double col, double row) => Offset(
    (col + _boardPaddingCells) * cell,
    (row + _boardPaddingCells) * cell,
  );

  @override
  void paint(Canvas canvas, Size size) {
    for (final stick in level.sticks) {
      final slide = slides[stick.id];
      final sliding = slide != null && !slide.isCompleted;
      if (removed.contains(stick.id) && !sliding) continue;
      _paintStick(canvas, stick, sliding ? slide.value : 0);
    }
  }

  void _paintStick(Canvas canvas, ArrowStick stick, double progress) {
    final length = stick.cells.length - 1;
    final dir = stick.direction;
    final exit = ArrowPuzzleService.exitDistance(level, stick);
    final reach = exit + length + 1;
    final points = <Offset>[
      for (final c in stick.cells) Offset(c.$2.toDouble(), c.$1.toDouble()),
      for (var k = 1; k <= reach; k++)
        Offset(
          stick.head.$2 + dir.$2 * k.toDouble(),
          stick.head.$1 + dir.$1 * k.toDouble(),
        ),
    ];
    final offset = progress * reach;
    final bumping = shakeId == stick.id && shake.isAnimating;
    final wobble = bumping
        ? math.sin(shake.value * math.pi * 6) * (1 - shake.value) * 0.16
        : 0.0;
    final shift = Offset(dir.$2 * wobble, dir.$1 * wobble);

    Offset at(double param) {
      final clamped = param.clamp(0.0, points.length - 1.0);
      final i = math.min(clamped.floor(), points.length - 2);
      return Offset.lerp(points[i], points[i + 1], clamped - i)!;
    }

    Path trace(double from, double to) {
      final path = Path();
      final start = at(from) + shift;
      final first = _pixel(start.dx, start.dy);
      path.moveTo(first.dx, first.dy);
      for (var i = from.floor() + 1; i < to; i++) {
        final p = _pixel(points[i].dx + shift.dx, points[i].dy + shift.dy);
        path.lineTo(p.dx, p.dy);
      }
      final end = _pixel(at(to).dx + shift.dx, at(to).dy + shift.dy);
      path.lineTo(end.dx, end.dy);
      return path;
    }

    final body = trace(offset, offset + length - _headLengthCells);
    final tip = _pixel(
      at(offset + length).dx + shift.dx,
      at(offset + length).dy + shift.dy,
    );
    final forward = Offset(dir.$2.toDouble(), dir.$1.toDouble());
    final side = Offset(-forward.dy, forward.dx);
    final base = tip - forward * (cell * _headLengthCells);
    final head = Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(base.dx + side.dx * cell * 0.2, base.dy + side.dy * cell * 0.2)
      ..lineTo(base.dx - side.dx * cell * 0.2, base.dy - side.dy * cell * 0.2)
      ..close();

    final stroke = math.max(1.8, cell * 0.12);
    final colour = bumping
        ? const Color(0xFFE53935)
        : hintIds.contains(stick.id)
        ? const Color(0xFFFFD54F)
        : Colors.white;
    canvas.drawPath(
      body,
      Paint()
        ..color = colour
        ..style = PaintingStyle.stroke
        ..strokeWidth = hintIds.contains(stick.id) ? stroke * 1.8 : stroke
        ..strokeCap = StrokeCap.butt
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawPath(
      head,
      Paint()
        ..color = colour
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      head,
      Paint()
        ..color = colour
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _ArrowBoardPainter oldDelegate) => true;
}
