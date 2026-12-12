import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../l10n/game_localizations.dart';
import '../services/game_sound_service.dart';
import '../services/game_vibration_service.dart';
import '../services/plinko_game_service.dart';
import '../services/point_service.dart';
import '../widgets/game_background.dart';
import '../widgets/game_board_layout.dart';

class PlinkoScreen extends StatefulWidget {
  const PlinkoScreen({super.key});

  @override
  State<PlinkoScreen> createState() => _PlinkoScreenState();
}

class _PlinkoScreenState extends State<PlinkoScreen>
    with SingleTickerProviderStateMixin {
  final Random _random = Random();
  final List<PlinkoChip> _chips = [];
  final Set<int> _rewardedChips = {};
  late final Ticker _ticker;
  Duration _lastTick = Duration.zero;
  int _nextId = 1;
  int _total = 0;
  double _release = 0.5;
  Size _boardSize = const Size(320, 520);
  int _remainingDrops = PlinkoGameService.dropsPerDay;
  bool _loadingDrops = true;
  bool _dropInFlight = false;
  late String _roundDay;
  bool _summaryShown = false;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick)..start();
    unawaited(_loadRemainingDrops());
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  Future<void> _loadRemainingDrops() async {
    final now = DateTime.now();
    _roundDay = PlinkoGameService.localDateKey(now);
    final remaining = await PlinkoGameService.getRemainingDrops(now: now);
    final points = await PlinkoGameService.getDailyPoints(_roundDay);
    if (!mounted) return;
    setState(() {
      _remainingDrops = remaining;
      _total = points;
      _loadingDrops = false;
    });
  }

  void _onTick(Duration elapsed) {
    if (!mounted || elapsed - _lastTick < const Duration(milliseconds: 16)) {
      return;
    }
    _lastTick = elapsed;
    setState(() {
      for (final chip in _chips) {
        PlinkoGameService.stepChip(
          chip,
          _boardSize.width,
          _boardSize.height,
          _random,
          _chips,
        );
        if (chip.settled &&
            chip.slot != null &&
            !_rewardedChips.contains(chip.id)) {
          _rewardedChips.add(chip.id);
          final points = PlinkoGameService.rewardForSlot(chip.slot!);
          _total += points;
          unawaited(PlinkoGameService.saveDailyPoints(_roundDay, _total));
          unawaited(PointService.addPoints(points, source: PointSource.game));
          unawaited(
            GameSoundService.play(
              points > 0 ? GameSoundEffect.correct : GameSoundEffect.incorrect,
            ),
          );
          unawaited(GameVibrationService.vibrateCorrectAnswer());
        }
      }
    });
    if (!_summaryShown && _remainingDrops == 0 && _chips.isNotEmpty &&
        _rewardedChips.length == _chips.length) {
      _summaryShown = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
        showDialog<void>(context: context, builder: (context) {
          final text = gameL10n(context);
          return AlertDialog(
          title: Text(text.gameUiYouEarnedPoints(_total.toString())),
          content: Text(text.gameUiComeBackTomorrowForAnotherRound),
          actions: [TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(text.ok),
          )],
          );
        });
      });
    }
  }

  Future<void> _drop() async {
    if (_loadingDrops || _dropInFlight || _remainingDrops <= 0) {
      return;
    }
    _dropInFlight = true;
    try {
      final consumed = await PlinkoGameService.consumeDrop();
      if (!consumed) {
        if (mounted) {
          setState(() => _remainingDrops = 0);
        }
        return;
      }
      if (!mounted) return;
      setState(() {
        _remainingDrops = _remainingDrops > 0 ? _remainingDrops - 1 : 0;
        _chips.add(PlinkoChip(id: _nextId++, x: _release, y: 0.03));
      });
      unawaited(GameSoundService.play(GameSoundEffect.click));
    } finally {
      _dropInFlight = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = gameL10n(context);
    return GamePage(
      builder: (context) => Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: Text(text.gameUiPlinko)),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Center(
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 390),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    key: const ValueKey('plinko-drop'),
                    onPressed:
                        _loadingDrops || _dropInFlight || _remainingDrops <= 0
                        ? null
                        : _drop,
                    icon: const Icon(Icons.arrow_downward_rounded),
                    label: Text(text.gameUiDropChip),
                  ),
                ),
              ),
            ),
          ),
        ),
        body: GameBoardLayout(
          header: [
            Text(
              text.gameUiPlinkoDesc,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 8),
            Text(
              '${text.gameUiScore}: $_total',
              key: const ValueKey('plinko-total'),
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(
              text.plinkoDailyDrops(
                _loadingDrops
                    ? '...'
                    : '$_remainingDrops/${PlinkoGameService.dropsPerDay}',
              ),
              key: const ValueKey('plinko-drops-remaining'),
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ],
          boardBuilder: (width) => SizedBox(
            key: const ValueKey('plinko-board'),
            width: width,
            height: width * 1.55,
            child: LayoutBuilder(
              builder: (context, constraints) {
                _boardSize = Size(constraints.maxWidth, constraints.maxHeight);
                return CustomPaint(
                  painter: _PlinkoPainter(
                    chips: _chips,
                    release: _release,
                    rewards: PlinkoGameService.slotRewards,
                  ),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapDown: (details) {
                      setState(() {
                        _release =
                            (details.localPosition.dx / constraints.maxWidth)
                                .clamp(0.08, 0.92);
                      });
                    },
                  ),
                );
              },
            ),
          ),
          controls: [
            Slider(
              key: const ValueKey('plinko-release'),
              value: _release,
              min: 0.08,
              max: 0.92,
                onChanged: (value) => setState(() => _release = value),
            ),
          ],
          maxBoardWidth: 390,
          boardAspectRatio: 1 / 1.55,
          fitBoardToViewport: true,
        ),
      ),
    );
  }
}

class _PlinkoPainter extends CustomPainter {
  const _PlinkoPainter({
    required this.chips,
    required this.release,
    required this.rewards,
  });

  final List<PlinkoChip> chips;
  final double release;
  final List<int> rewards;

  @override
  void paint(Canvas canvas, Size size) {
    final board = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(18),
    );
    canvas.drawRRect(board, Paint()..color = const Color(0xD9182A66));

    final pegPaint = Paint()
      ..color = const Color(0xFFEAF1FF)
      ..style = PaintingStyle.fill;
    for (var row = 0; row < PlinkoGameService.pegRows; row++) {
      final y = size.height * (0.13 + row * 0.074);
      final offset = row.isEven ? 0.0 : size.width * 0.055;
      for (var column = 0; column < 9; column++) {
        final x = size.width * 0.11 + column * size.width * 0.0975 + offset;
        canvas.drawCircle(Offset(x, y), size.width * 0.018, pegPaint);
      }
    }

    final slotTop = size.height * 0.86;
    final slotWidth = size.width / rewards.length;
    for (var slot = 0; slot < rewards.length; slot++) {
      final rect = Rect.fromLTWH(
        slot * slotWidth,
        slotTop,
        slotWidth,
        size.height - slotTop,
      );
      canvas.drawRect(
        rect,
        Paint()
          ..color = rewards[slot] == 100
              ? const Color(0xFFF7C948)
              : rewards[slot] == 0
              ? const Color(0xFF4A5575)
              : const Color(0xFF3658A8),
      );
      final painter = TextPainter(
        text: TextSpan(
          text: '${rewards[slot]}',
          style: TextStyle(
            color: rewards[slot] == 100 ? Colors.black : Colors.white,
            fontSize: size.width * 0.028,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: slotWidth);
      painter.paint(
        canvas,
        Offset(
          rect.center.dx - painter.width / 2,
          rect.center.dy - painter.height / 2,
        ),
      );
    }

    final releasePaint = Paint()
      ..color = const Color(0xFF75D6FF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    canvas.drawLine(
      Offset(size.width * release, size.height * 0.03),
      Offset(size.width * release, size.height * 0.11),
      releasePaint,
    );

    for (final chip in chips) {
      canvas.drawCircle(
        Offset(chip.x * size.width, chip.y * size.height),
        size.width * 0.022,
        Paint()
          ..color = chip.settled
              ? const Color(0xFFFFB74D)
              : const Color(0xFFB9ECFF),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PlinkoPainter oldDelegate) => true;
}
