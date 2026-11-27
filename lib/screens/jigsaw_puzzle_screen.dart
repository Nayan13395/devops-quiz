import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import '../widgets/game_background.dart';
import 'package:flutter/services.dart';

import '../l10n/game_localizations.dart';
import '../services/game_sound_service.dart';
import '../services/jigsaw_board.dart';
import '../services/jigsaw_puzzle_service.dart';
import '../widgets/jigsaw_piece_painter.dart';
import '../widgets/level_picker_dialog.dart';

/// Screen measurements derived from the viewport. The finished picture is
/// laid out in the middle; model lengths are in units of its width.
class _Layout {
  _Layout(this.viewport, this.model)
    : pictureWidth = math.min(
        math.min(viewport.width * 0.64, viewport.height * 0.52 * model.aspect),
        640.0,
      );

  final Size viewport;
  final JigsawBoardModel model;
  final double pictureWidth;

  double get pictureHeight => pictureWidth / model.aspect;

  Size get cell =>
      Size(model.cellWidth * pictureWidth, model.cellHeight * pictureWidth);

  double get margin => jigsawPieceMargin(cell);

  Offset get origin => Offset(
    (viewport.width - pictureWidth) / 2,
    (viewport.height - pictureHeight) / 2,
  );

  Offset get originUnits => origin / pictureWidth;

  Size get viewportUnits => viewport / pictureWidth;

  double get marginUnits => margin / pictureWidth;
}

class JigsawPuzzleScreen extends StatefulWidget {
  const JigsawPuzzleScreen({super.key});

  @override
  State<JigsawPuzzleScreen> createState() => _JigsawPuzzleScreenState();
}

class _JigsawPuzzleScreenState extends State<JigsawPuzzleScreen>
    with SingleTickerProviderStateMixin {
  final _random = math.Random();
  Set<int> _completedLevels = {};
  int _level = 1;
  bool _loading = true;
  ui.Image? _artwork;
  bool _artworkLoading = true;
  bool _artworkFailed = false;
  int _artworkRequest = 0;

  JigsawBoardModel? _model;
  List<int> _order = [];
  Size? _viewport;
  bool _scattered = false;
  bool _showPreview = true;
  bool _started = false;
  bool _finished = false;
  int _moves = 0;
  int _seconds = 0;
  Timer? _clock;

  int? _dragPointer;
  int? _dragGroup;
  bool _dragMoved = false;

  late final AnimationController _settle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 450),
  );
  int? _settleGroup;
  Offset _settleFrom = Offset.zero;

  bool get _busy => _loading || _artworkLoading || _artworkFailed;

  @override
  void initState() {
    super.initState();
    _settle
      ..addListener(_onSettle)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed && _finished && mounted) {
          unawaited(_finishLevel());
        }
      });
    _loadProgress();
  }

  @override
  void dispose() {
    _artworkRequest++;
    _clock?.cancel();
    _settle.dispose();
    _artwork?.dispose();
    super.dispose();
  }

  Future<void> _loadArtwork(int level) async {
    final request = ++_artworkRequest;
    final asset = JigsawPuzzleService.artworkFor(level);
    try {
      final data = await rootBundle.load(asset);
      final codec = await ui.instantiateImageCodec(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
      final ui.FrameInfo frame;
      try {
        frame = await codec.getNextFrame();
      } finally {
        codec.dispose();
      }
      if (!mounted || request != _artworkRequest) {
        frame.image.dispose();
        return;
      }
      setState(() {
        _artwork?.dispose();
        _artwork = frame.image;
        _artworkLoading = false;
        _newBoard();
      });
    } catch (error, stack) {
      debugPrint('Jigsaw artwork failed: $asset: $error\n$stack');
      if (!mounted || request != _artworkRequest) return;
      setState(() {
        _artworkLoading = false;
        _artworkFailed = true;
      });
    }
  }

  Future<void> _loadProgress() async {
    final completed = await JigsawPuzzleService.loadCompletedLevels();
    var selected = await JigsawPuzzleService.loadSelectedLevel();
    if (!JigsawPuzzleService.isUnlocked(selected, completed)) {
      selected = 1;
      while (selected < JigsawPuzzleService.levelCount &&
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
    _model = null;
    _clock?.cancel();
    _settle.stop();
    _artworkLoading = true;
    _artworkFailed = false;
    unawaited(_loadArtwork(level));
    JigsawPuzzleService.saveSelectedLevel(level);
  }

  void _startLevel(int level) {
    if (!JigsawPuzzleService.isUnlocked(level, _completedLevels)) return;
    setState(() => _prepareLevel(level));
  }

  /// Fresh, unjoined pieces; they are laid out on the next build.
  void _newBoard() {
    final grid = JigsawPuzzleService.gridFor(_level);
    final image = _artwork!;
    final model = JigsawBoardModel(
      cols: grid.cols,
      rows: grid.rows,
      aspect: image.width / image.height,
    );
    _model = model;
    _order = model.groupIds.toList()..shuffle(_random);
    _scattered = false;
    _showPreview = true;
    _started = false;
    _finished = false;
    _moves = 0;
    _seconds = 0;
    _dragPointer = null;
    _dragGroup = null;
    _settle.stop();
    _clock?.cancel();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && !_finished && _model != null) {
        setState(() => _seconds++);
      }
    });
  }

  /// Lays pieces out around the edges, keeping the middle free for building.
  void _scatter(Size viewport, {bool looseOnly = false}) {
    final model = _model!;
    final layout = _Layout(viewport, model);
    final area = layout.viewportUnits;
    final margin = layout.marginUnits;
    final keepOut = (layout.originUnits & Size(1, 1 / model.aspect)).inflate(
      margin,
    );
    final slotWidth = model.cellWidth * 1.15;
    final slotHeight = model.cellHeight * 1.15;
    final slots = <Offset>[];
    for (
      var y = margin;
      y + model.cellHeight + margin <= area.height;
      y += slotHeight
    ) {
      for (
        var x = margin;
        x + model.cellWidth + margin <= area.width;
        x += slotWidth
      ) {
        final cell = Offset(x, y) & Size(model.cellWidth, model.cellHeight);
        if (!cell.inflate(margin * 0.5).overlaps(keepOut)) {
          slots.add(Offset(x, y));
        }
      }
    }
    slots.shuffle(_random);
    final pieces = [
      for (var piece = 0; piece < model.pieceCount; piece++)
        if (!looseOnly || model.membersOf(model.groupOf(piece)).length == 1)
          piece,
    ]..shuffle(_random);
    final roomX = math.max(0.0, area.width - model.cellWidth - 2 * margin);
    final roomY = math.max(0.0, area.height - model.cellHeight - 2 * margin);
    for (var i = 0; i < pieces.length; i++) {
      final spot = i < slots.length
          ? slots[i] +
                Offset(
                  (_random.nextDouble() - 0.5) * slotWidth * 0.2,
                  (_random.nextDouble() - 0.5) * slotHeight * 0.2,
                )
          : Offset(
              margin + _random.nextDouble() * roomX,
              margin + _random.nextDouble() * roomY,
            );
      model.placePiece(pieces[i], spot - layout.originUnits);
    }
  }

  /// Keeps pieces on screen after the window changes size.
  void _clampAll(Size viewport) {
    final model = _model!;
    for (final group in model.groupIds.toList()) {
      model.moveGroup(group, _clampDelta(group, Offset.zero, viewport));
    }
  }

  Offset _clampDelta(int group, Offset delta, Size viewport) {
    final model = _model!;
    final layout = _Layout(viewport, model);
    final bounds = model
        .groupRect(group)
        .shift(layout.originUnits + delta)
        .inflate(layout.marginUnits);
    final area = layout.viewportUnits;
    var dx = 0.0;
    var dy = 0.0;
    if (bounds.width < area.width) {
      if (bounds.left < 0) {
        dx = -bounds.left;
      } else if (bounds.right > area.width) {
        dx = area.width - bounds.right;
      }
    }
    if (bounds.height < area.height) {
      if (bounds.top < 0) {
        dy = -bounds.top;
      } else if (bounds.bottom > area.height) {
        dy = area.height - bounds.bottom;
      }
    }
    return delta + Offset(dx, dy);
  }

  void _ensureLayout(Size viewport) {
    if (!_scattered) {
      _scatter(viewport);
      _scattered = true;
    } else if (_viewport != viewport) {
      _clampAll(viewport);
    }
    _viewport = viewport;
  }

  void _pointerDown(PointerDownEvent event, int piece) {
    final model = _model;
    if (model == null || _dragPointer != null || _finished) return;
    final group = model.groupOf(piece);
    setState(() {
      _dragPointer = event.pointer;
      _dragGroup = group;
      _dragMoved = false;
      _order
        ..remove(group)
        ..add(group);
    });
  }

  void _pointerMove(PointerMoveEvent event) {
    final group = _dragGroup;
    final viewport = _viewport;
    if (event.pointer != _dragPointer || group == null || viewport == null) {
      return;
    }
    final model = _model!;
    final layout = _Layout(viewport, model);
    final delta = _clampDelta(
      group,
      event.delta / layout.pictureWidth,
      viewport,
    );
    if (delta == Offset.zero) return;
    setState(() {
      _dragMoved = true;
      model.moveGroup(group, delta);
    });
  }

  void _pointerEnd(PointerEvent event) {
    final group = _dragGroup;
    if (event.pointer != _dragPointer || group == null) return;
    final model = _model!;
    _dragPointer = null;
    _dragGroup = null;
    if (!_dragMoved) {
      setState(() {});
      return;
    }
    final result = model.drop(
      group,
      tolerance: math.min(model.cellWidth, model.cellHeight) * 0.4,
    );
    setState(() {
      _started = true;
      _moves++;
      _order
        ..remove(group)
        ..remove(result.group)
        ..add(result.group);
    });
    if (model.isSolved) {
      _complete(result.group);
    } else if (result.joined) {
      unawaited(GameSoundService.play(GameSoundEffect.correct));
    } else {
      unawaited(GameSoundService.play(GameSoundEffect.click));
    }
  }

  void _complete(int group) {
    _finished = true;
    _clock?.cancel();
    unawaited(GameSoundService.play(GameSoundEffect.win));
    _settleGroup = group;
    _settleFrom = _model!.offsetOf(group);
    _settle.forward(from: 0);
  }

  void _onSettle() {
    final group = _settleGroup;
    final model = _model;
    if (group == null || model == null || !model.groupIds.contains(group)) {
      return;
    }
    setState(
      () => model.setGroupOffset(
        group,
        Offset.lerp(
          _settleFrom,
          Offset.zero,
          Curves.easeOutCubic.transform(_settle.value),
        )!,
      ),
    );
  }

  void _arrangeLoosePieces() {
    final viewport = _viewport;
    if (_model == null || viewport == null || _finished) return;
    setState(() => _scatter(viewport, looseOnly: true));
  }

  Future<void> _showLevelPicker() async {
    final selected = await showDialog<int>(
      context: context,
      builder: (_) => LevelPickerDialog(
        levelCount: JigsawPuzzleService.levelCount,
        isUnlocked: (level) =>
            JigsawPuzzleService.isUnlocked(level, _completedLevels),
        isCompleted: _completedLevels.contains,
        currentLevel: _level,
        levelKeyPrefix: 'jigsaw',
      ),
    );
    if (selected != null && mounted) _startLevel(selected);
  }

  Future<void> _showHelp() => showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      icon: const Icon(Icons.extension_rounded, size: 40),
      title: Text(gameL10n(dialogContext).gameUiHowToPlay),
      content: Text(gameL10n(dialogContext).gameUiJigsawHelp),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: Text(gameL10n(dialogContext).gameUiClose),
        ),
      ],
    ),
  );

  Future<void> _finishLevel() async {
    final completedLevel = _level;
    final rewarded = await JigsawPuzzleService.completeLevel(completedLevel);
    if (!mounted) return;
    setState(() => _completedLevels.add(completedLevel));

    final hasNext = completedLevel < JigsawPuzzleService.levelCount;
    final action = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.auto_awesome_rounded, size: 42),
        title: Text(
          gameL10n(context).gameUiPuzzleComplete(completedLevel.toString()),
        ),
        content: Text(
          rewarded
              ? gameL10n(context).gameUiPictureCompleteInMovesYouEarnedPoints(
                  _moves.toString(),
                  JigsawPuzzleService.rewardPerLevel.toString(),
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
              label: Text(gameL10n(context).gameUiNextPuzzle),
            )
          else
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, 'levels'),
              child: Text(gameL10n(context).gameUiAllPuzzlesComplete),
            ),
        ],
      ),
    );
    if (!mounted) return;
    if (action == 'next' && hasNext) {
      _startLevel(completedLevel + 1);
    } else if (action == 'levels') {
      unawaited(_showLevelPicker());
    }
  }

  String _clockText() =>
      '${_seconds ~/ 60}:${(_seconds % 60).toString().padLeft(2, '0')}';

  Widget _piece(int piece, int group, _Layout layout) {
    final model = _model!;
    final cell = layout.cell;
    final margin = layout.margin;
    final position =
        layout.origin + model.cellPosition(piece) * layout.pictureWidth;
    final joined = model.membersOf(group).length;
    return Positioned(
      key: ValueKey('jigsaw-piece-$piece'),
      left: position.dx - margin,
      top: position.dy - margin,
      width: cell.width + 2 * margin,
      height: cell.height + 2 * margin,
      child: Semantics(
        label: gameL10n(
          context,
        ).gameUiPuzzlePieceOf('${piece + 1}', '${model.pieceCount}'),
        child: Listener(
          onPointerDown: (event) => _pointerDown(event, piece),
          onPointerMove: _pointerMove,
          onPointerUp: _pointerEnd,
          onPointerCancel: _pointerEnd,
          child: RepaintBoundary(
            child: CustomPaint(
              painter: JigsawPiecePainter(
                image: _artwork!,
                cols: model.cols,
                rows: model.rows,
                piece: piece,
                edges: JigsawPuzzleService.pieceEdgesFor(_level, piece),
                cell: cell,
                bevel: model.isSolved
                    ? 0
                    : joined > 1
                    ? 0.45
                    : 1,
                lifted: group == _dragGroup,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _workspace(Size viewport) {
    _ensureLayout(viewport);
    final model = _model!;
    final layout = _Layout(viewport, model);
    final origin = layout.origin;
    return Stack(
      key: const ValueKey('jigsaw-board'),
      children: [
        if (_showPreview && !model.isSolved)
          Positioned(
            left: origin.dx,
            top: origin.dy,
            width: layout.pictureWidth,
            height: layout.pictureHeight,
            child: IgnorePointer(
              child: Opacity(
                opacity: _started ? 0.4 : 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.white70, width: 2),
                    boxShadow: const [
                      BoxShadow(color: Colors.black45, blurRadius: 8),
                    ],
                  ),
                  child: RawImage(
                    key: const ValueKey('jigsaw-preview'),
                    image: _artwork,
                    fit: BoxFit.fill,
                  ),
                ),
              ),
            ),
          ),
        for (final group in _order)
          for (final piece in model.membersOf(group).toList()..sort())
            _piece(piece, group, layout),
        Positioned(
          top: 8,
          right: 10,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.black38,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                child: Text(
                  _clockText(),
                  key: const ValueKey('jigsaw-timer'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => GamePage(builder: _buildGame);

  Widget _buildGame(BuildContext context) {
    final l10n = gameL10n(context);
    final model = _model;
    return Scaffold(
      appBar: AppBar(
        title: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.gameUiPuzzle(_level.toString())),
              if (model != null)
                Text(
                  l10n.gameUiMoves9d0612c(
                    _level.toString(),
                    JigsawPuzzleService.levelCount.toString(),
                    model.cols.toString(),
                    model.rows.toString(),
                    _moves.toString(),
                  ),
                  style: const TextStyle(fontSize: 11),
                ),
            ],
          ),
        ),
        actions: [
          IconButton(
            key: const ValueKey('jigsaw-arrange'),
            tooltip: l10n.gameUiJigsawArrange,
            onPressed: _busy ? null : _arrangeLoosePieces,
            icon: const Icon(Icons.dashboard_customize_outlined),
          ),
          IconButton(
            key: const ValueKey('jigsaw-picture'),
            tooltip: l10n.gameUiJigsawShowPicture,
            onPressed: _busy
                ? null
                : () => setState(() => _showPreview = !_showPreview),
            icon: Icon(
              _showPreview ? Icons.image_rounded : Icons.image_outlined,
            ),
          ),
          PopupMenuButton<String>(
            key: const ValueKey('jigsaw-menu'),
            enabled: !_loading,
            onSelected: (value) {
              switch (value) {
                case 'levels':
                  unawaited(_showLevelPicker());
                case 'shuffle':
                  if (!_busy) setState(_newBoard);
                case 'previous':
                  _startLevel(_level - 1);
                case 'next':
                  _startLevel(_level + 1);
                case 'help':
                  unawaited(_showHelp());
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'levels',
                child: Text(l10n.gameUiChoosePuzzle),
              ),
              PopupMenuItem(
                value: 'shuffle',
                child: Text(l10n.gameUiShufflePieces),
              ),
              PopupMenuItem(
                value: 'previous',
                enabled:
                    _level > 1 &&
                    JigsawPuzzleService.isUnlocked(
                      _level - 1,
                      _completedLevels,
                    ),
                child: Text(l10n.gameUiPreviousPuzzle),
              ),
              PopupMenuItem(
                value: 'next',
                enabled:
                    _level < JigsawPuzzleService.levelCount &&
                    JigsawPuzzleService.isUnlocked(
                      _level + 1,
                      _completedLevels,
                    ),
                child: Text(l10n.gameUiNextPuzzle),
              ),
              PopupMenuItem(value: 'help', child: Text(l10n.gameUiHowToPlay)),
            ],
          ),
        ],
      ),
      body: _loading || _artworkLoading || model == null && !_artworkFailed
          ? const Center(child: CircularProgressIndicator())
          : _artworkFailed
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l10n.gameUiUnableToLoadThePuzzlePicture,
                    style: const TextStyle(color: Colors.white),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () {
                      setState(() {
                        _artworkLoading = true;
                        _artworkFailed = false;
                      });
                      unawaited(_loadArtwork(_level));
                    },
                    child: Text(l10n.retry),
                  ),
                ],
              ),
            )
          : SafeArea(
              top: false,
              child: LayoutBuilder(
                builder: (context, constraints) =>
                    _workspace(constraints.biggest),
              ),
            ),
    );
  }
}
