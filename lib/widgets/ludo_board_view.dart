import '../l10n/game_localizations.dart';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'game_background.dart';
import 'package:flutter_ludo/flutter_ludo.dart';

const ludoPlayerColours = [
  Color(0xFFE53935),
  Color(0xFF43A047),
  Color(0xFFFDD835),
  Color(0xFF1E88E5),
];
const ludoColourNames = ['Red', 'Green', 'Yellow', 'Blue'];
List<String> localizedLudoColourNames(BuildContext context) => [
  gameL10n(context).gameUiRed,
  gameL10n(context).gameUiGreen,
  gameL10n(context).gameUiYellow,
  gameL10n(context).gameUiBlue,
];
const ludoInactiveSeatName = '__ludo_reserved_seat__';

const _inactiveSeatColour = Color(0xFF424C4B);
const _panelHeightRatio = 0.186;
const _statusHeight = 30.0;

// The package board is drawn rotated 90 degrees counter-clockwise so the
// first seat sits bottom-left, with the seats running clockwise from there.
Offset _visualCell(List<int> cell) =>
    Offset(cell[0].toDouble(), (kBoardGridSize - 1 - cell[1]).toDouble());

Offset _baseOrigin(int seat) => Offset(
  kHomeBaseOrigins[seat][0].toDouble(),
  (kBoardGridSize - 6 - kHomeBaseOrigins[seat][1]).toDouble(),
);

Color _shade(Color colour, double amount) =>
    Color.lerp(colour, Colors.black, amount)!;

// Arrow direction on the entrance cell of each seat's home stretch.
const _arrowDirections = [
  Offset(0, -1),
  Offset(1, 0),
  Offset(0, 1),
  Offset(-1, 0),
];

class LudoBoardView extends StatefulWidget {
  const LudoBoardView({super.key, required this.controller});

  final LudoController controller;

  @override
  State<LudoBoardView> createState() => _LudoBoardViewState();
}

class _LudoBoardViewState extends State<LudoBoardView> {
  final _diceValues = List<int>.filled(4, 1);
  final _diceRolls = List<int>.filled(4, 0);
  int _seenRolls = 0;

  @override
  void initState() {
    super.initState();
    _attach(widget.controller);
  }

  @override
  void didUpdateWidget(covariant LudoBoardView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller == widget.controller) return;
    oldWidget.controller.removeListener(_onChanged);
    _attach(widget.controller);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onChanged);
    super.dispose();
  }

  void _attach(LudoController controller) {
    final state = controller.state;
    _diceValues.fillRange(0, 4, 1);
    _diceRolls.fillRange(0, 4, 0);
    _seenRolls = state.rollCount;
    final seat = state.lastRollPlayerIndex;
    final roll = state.lastRoll;
    if (seat != null && roll != null) _diceValues[seat] = roll;
    controller.addListener(_onChanged);
  }

  void _onChanged() {
    final state = widget.controller.state;
    final seat = state.lastRollPlayerIndex;
    final roll = state.lastRoll;
    if (state.rollCount > _seenRolls && seat != null && roll != null) {
      _diceValues[seat] = roll;
      _diceRolls[seat]++;
    }
    _seenRolls = state.rollCount;
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final state = controller.state;
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth;
        final maxHeight = constraints.maxHeight.isFinite
            ? constraints.maxHeight
            : maxWidth * 1.6;
        final boardSize = math.max(
          120.0,
          math.min(
            maxWidth,
            (maxHeight - _statusHeight) / (1 + 2 * _panelHeightRatio),
          ),
        );
        final panelHeight = boardSize * _panelHeightRatio;
        return GameBackground(
          child: Center(
            child: SizedBox(
              width: boardSize,
              height: boardSize + panelHeight * 2 + _statusHeight,
              child: Column(
                children: [
                  SizedBox(
                    height: panelHeight,
                    child: _panelRow(context, state, 1, 2, boardSize),
                  ),
                  AspectRatio(
                    aspectRatio: 1,
                    child: SizedBox(
                      key: const ValueKey('ludo-bottom-left-orientation'),
                      child: LayoutBuilder(
                        builder: (context, box) =>
                            _board(context, box.maxWidth, state),
                      ),
                    ),
                  ),
                  SizedBox(
                    height: panelHeight,
                    child: _panelRow(context, state, 0, 3, boardSize),
                  ),
                  SizedBox(
                    height: _statusHeight,
                    child: _status(context, state),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  bool _isActiveSeat(LudoGameState state, int seat) =>
      seat < state.players.length &&
      state.players[seat].name != ludoInactiveSeatName;

  Widget _panelRow(
    BuildContext context,
    LudoGameState state,
    int leftSeat,
    int rightSeat,
    double boardSize,
  ) => Padding(
    padding: EdgeInsets.symmetric(horizontal: boardSize * 0.065),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        _panel(context, state, leftSeat, true, boardSize),
        _panel(context, state, rightSeat, false, boardSize),
      ],
    ),
  );

  Widget _panel(
    BuildContext context,
    LudoGameState state,
    int seat,
    bool pinOnOuterLeft,
    double boardSize,
  ) {
    final width = boardSize * 0.27;
    final height = boardSize * _panelHeightRatio * 0.8;
    if (!_isActiveSeat(state, seat)) return SizedBox(width: width);
    final controller = widget.controller;
    final isTurn = !state.isFinished && state.currentPlayerIndex == seat;
    final canRoll = isTurn && controller.canRoll;
    final colour = state.players[seat].color;
    final pin = _PinTile(colour: colour, finished: state.finishedCountOf(seat));
    final dice = _DiceTile(
      key: ValueKey('ludo-dice-$seat'),
      value: _diceValues[seat],
      rollNonce: _diceRolls[seat],
      semanticLabel: canRoll
          ? gameL10n(context).gameUiRollDice
          : gameL10n(context).gameUiDice(_diceValues[seat].toString()),
      onTap: canRoll ? controller.rollDice : null,
    );
    final arrowSize = boardSize * 0.075;
    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(height * 0.16),
                border: Border.all(
                  color: isTurn
                      ? const Color(0xFFFFF59D)
                      : const Color(0xFFF2D13C),
                  width: isTurn ? 3.5 : 2.5,
                ),
                gradient: const LinearGradient(
                  colors: [
                    Color(0xFF1D6FB8),
                    Color(0xFFBDE9F2),
                    Color(0xFF1D6FB8),
                  ],
                ),
                boxShadow: isTurn
                    ? const [
                        BoxShadow(
                          color: Color(0xAAFFF176),
                          blurRadius: 10,
                          spreadRadius: 1,
                        ),
                      ]
                    : null,
              ),
              child: Padding(
                padding: EdgeInsets.all(height * 0.07),
                child: Row(
                  children: [
                    if (pinOnOuterLeft) ...[
                      Expanded(flex: 4, child: pin),
                      SizedBox(width: height * 0.06),
                      Expanded(flex: 6, child: dice),
                    ] else ...[
                      Expanded(flex: 6, child: dice),
                      SizedBox(width: height * 0.06),
                      Expanded(flex: 4, child: pin),
                    ],
                  ],
                ),
              ),
            ),
          ),
          if (canRoll)
            Positioned(
              key: ValueKey('ludo-roll-arrow-$seat'),
              left: pinOnOuterLeft ? null : -arrowSize * 1.1,
              right: pinOnOuterLeft ? -arrowSize * 1.1 : null,
              top: 0,
              bottom: 0,
              child: Center(
                child: IgnorePointer(
                  child: CustomPaint(
                    size: Size(arrowSize, arrowSize * 1.15),
                    painter: _TurnArrowPainter(pointsLeft: pinOnOuterLeft),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _status(BuildContext context, LudoGameState state) {
    final controller = widget.controller;
    final winner = state.isFinished
        ? state.winners.firstWhere(
            (player) => state.players[player].name != ludoInactiveSeatName,
            orElse: () => state.winners.first,
          )
        : null;
    final name = gamePlayerName(context, state.currentPlayer.name);
    final text = state.isFinished
        ? gameL10n(
            context,
          ).gameUiWins(gamePlayerName(context, state.players[winner!].name))
        : controller.isPaused
        ? gameL10n(context).gameUiPaused
        : controller.isCurrentPlayerBot
        ? gameL10n(context).gameUiIsThinking(name)
        : controller.canSelectPiece
        ? gameL10n(context).gameUiChooseAPiece(name)
        : gameL10n(context).gameUiRollTheDice(name);
    return Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: state.isFinished ? const Color(0xFFFFE566) : Colors.white,
            fontSize: state.isFinished ? 18 : 14,
            fontWeight: FontWeight.w700,
            shadows: const [Shadow(color: Colors.black87, blurRadius: 3)],
          ),
        ),
      ),
    );
  }

  Widget _board(BuildContext context, double size, LudoGameState state) {
    final controller = widget.controller;
    final cell = size / kBoardGridSize;
    final seatColors = List<Color>.filled(4, _inactiveSeatColour);
    for (int seat = 0; seat < state.players.length; seat++) {
      if (state.players[seat].name != ludoInactiveSeatName) {
        seatColors[seat] = state.players[seat].color;
      }
    }
    final legal = controller.canSelectPiece
        ? state.legalMoves.map((move) => move.pieceId).toSet()
        : <int>{};
    final pieces = [
      for (final piece in state.pieces)
        if (state.players[piece.playerIndex].name != ludoInactiveSeatName)
          controller.animatingPiece?.id == piece.id
              ? controller.animatingPiece!
              : piece,
    ].whereType<LudoPiece>().toList();
    int turnRank(LudoPiece piece) =>
        piece.playerIndex == state.currentPlayerIndex ? 1 : 0;
    pieces.sort((first, second) {
      final byTurn = turnRank(first).compareTo(turnRank(second));
      return byTurn != 0
          ? byTurn
          : _groundOf(first).dy.compareTo(_groundOf(second).dy);
    });
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: CustomPaint(
            painter: _LudoBoardPainter(
              seatColors,
              state.isFinished ? null : state.currentPlayerIndex,
            ),
          ),
        ),
        for (int seat = 0; seat < state.players.length; seat++)
          if (state.players[seat].name != ludoInactiveSeatName)
            Positioned(
              key: ValueKey('ludo-seat-label-$seat'),
              left: _baseOrigin(seat).dx * cell,
              top: (_baseOrigin(seat).dy == 0 ? 0 : kBoardGridSize - 1) * cell,
              width: 6 * cell,
              height: cell,
              child: IgnorePointer(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    gamePlayerName(context, state.players[seat].name),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      shadows: [
                        Shadow(offset: Offset(-1, -1), color: Colors.black),
                        Shadow(offset: Offset(1, -1), color: Colors.black),
                        Shadow(offset: Offset(1, 1), color: Colors.black),
                        Shadow(offset: Offset(-1, 1), color: Colors.black),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        Positioned(
          left: cell * 6,
          top: cell * 6,
          width: cell * 3,
          height: cell * 3,
          child: const IgnorePointer(
            child: ColoredBox(
              color: Color(0xFF091628),
              child: Image(
                image: AssetImage('assets/icon/app_icon.png'),
                key: ValueKey('ludo-finish-icon'),
                fit: BoxFit.fill,
              ),
            ),
          ),
        ),
        for (final piece in pieces) _piece(context, piece, pieces, legal, cell),
      ],
    );
  }

  Offset _groundOf(LudoPiece piece) {
    final seat = piece.playerIndex;
    final slot = piece.id % 4;
    if (piece.isHome) {
      final origin = _baseOrigin(seat);
      return Offset(
        origin.dx + 2 + (slot % 2) * 2,
        origin.dy + 2 + (slot ~/ 2) * 2,
      );
    }
    if (piece.isFinished) {
      final finishSlot = seat * 4 + slot;
      return Offset(
        6.375 + (finishSlot % 4) * 0.75,
        6.375 + (finishSlot ~/ 4) * 0.75,
      );
    }
    return _visualCell(gridCellFor(seat, piece.trackPosition)!) +
        const Offset(0.5, 0.5);
  }

  Widget _piece(
    BuildContext context,
    LudoPiece piece,
    List<LudoPiece> pieces,
    Set<int> legal,
    double cell,
  ) {
    final controller = widget.controller;
    final ground = _groundOf(piece);
    var offset = Offset.zero;
    if (!piece.isHome && !piece.isFinished) {
      final peers =
          pieces
              .where(
                (other) =>
                    !other.isHome &&
                    !other.isFinished &&
                    _groundOf(other) == ground,
              )
              .toList()
            ..sort((first, second) => first.id.compareTo(second.id));
      if (peers.length > 1) {
        final index = peers.indexWhere((other) => other.id == piece.id);
        offset = Offset((index - (peers.length - 1) / 2) * 0.3, 0);
      }
    }
    final point = ground + offset;
    final active = legal.contains(piece.id);
    final colour = controller.state.players[piece.playerIndex].color;
    final rect = piece.isFinished
        ? Rect.fromCenter(
            center: point * cell,
            width: cell * 0.56,
            height: cell * 0.7,
          )
        : Rect.fromLTWH(
            (point.dx - 0.45) * cell,
            (point.dy - 1.0) * cell,
            cell * 0.9,
            cell * 1.3,
          );
    return AnimatedPositioned(
      key: ValueKey('ludo-piece-${piece.id}'),
      duration: const Duration(milliseconds: 90),
      left: rect.left,
      top: rect.top,
      width: rect.width,
      height: rect.height,
      child: Semantics(
        label: gameL10n(context).gameUiPiece(
          gamePlayerName(
            context,
            controller.state.players[piece.playerIndex].name,
          ),
          (piece.id % 4 + 1).toString(),
        ),
        button: active,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: active
              ? () async {
                  if (!controller.canSelectPiece) return;
                  await controller.selectPiece(piece.id);
                }
              : null,
          child: CustomPaint(
            painter: _PinPainter(
              colour,
              ring: !piece.isFinished,
              highlight: active,
              label: '${piece.id % 4 + 1}',
            ),
          ),
        ),
      ),
    );
  }
}

class _PinTile extends StatelessWidget {
  const _PinTile({required this.colour, required this.finished});

  final Color colour;
  final int finished;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: const Color(0xFF1B56B0),
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: const Color(0xFF0E3A82), width: 1.5),
    ),
    child: Stack(
      alignment: Alignment.center,
      children: [
        Padding(
          padding: const EdgeInsets.all(5),
          child: AspectRatio(
            aspectRatio: 0.8,
            child: CustomPaint(painter: _PinPainter(colour, ring: false)),
          ),
        ),
        if (finished > 0)
          Positioned(
            right: 3,
            bottom: 1,
            child: Text(
              '$finished',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w800,
                shadows: [Shadow(color: Colors.black, blurRadius: 2)],
              ),
            ),
          ),
      ],
    ),
  );
}

class _DiceTile extends StatelessWidget {
  const _DiceTile({
    super.key,
    required this.value,
    required this.rollNonce,
    required this.semanticLabel,
    required this.onTap,
  });

  final int value;
  final int rollNonce;
  final String semanticLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    label: semanticLabel,
    button: onTap != null,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFFD98A8A), width: 1.5),
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFBE0E0), Color(0xFFEFB4B4)],
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(5),
          child: Center(
            child: AspectRatio(
              aspectRatio: 1,
              child: _RollingDie(value: value, rollNonce: rollNonce),
            ),
          ),
        ),
      ),
    ),
  );
}

class _RollingDie extends StatefulWidget {
  const _RollingDie({required this.value, required this.rollNonce});

  final int value;
  final int rollNonce;

  @override
  State<_RollingDie> createState() => _RollingDieState();
}

class _RollingDieState extends State<_RollingDie>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600),
  );

  @override
  void didUpdateWidget(covariant _RollingDie oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.rollNonce != widget.rollNonce) _animation.forward(from: 0);
  }

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _animation,
    builder: (context, _) {
      final t = _animation.value;
      final tumbling = t > 0 && t < 0.85;
      final face = tumbling ? ((t * 18).floor() * 5 + 2) % 6 + 1 : widget.value;
      return Transform.rotate(
        angle:
            (1 - Curves.easeOut.transform(t)) * math.pi * 4 * (t > 0 ? 1 : 0),
        child: Transform.scale(
          scale: 1 + 0.35 * math.sin(math.pi * t),
          child: CustomPaint(painter: _DiePainter(face)),
        ),
      );
    },
  );
}

class _DiePainter extends CustomPainter {
  const _DiePainter(this.value);
  final int value;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(1);
    final body = RRect.fromRectAndRadius(
      rect,
      Radius.circular(size.width * 0.18),
    );
    canvas.drawRRect(
      body.shift(Offset(0, size.height * 0.03)),
      Paint()..color = Colors.black38,
    );
    canvas.drawRRect(
      body,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF4F4F4), Color(0xFF9C9C9C)],
        ).createShader(rect),
    );
    canvas.drawRRect(
      body,
      Paint()
        ..color = const Color(0xFF5E5E5E)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    final pips = <Offset>[
      if (value.isOdd) const Offset(0.5, 0.5),
      if (value >= 2) ...[const Offset(0.27, 0.27), const Offset(0.73, 0.73)],
      if (value >= 4) ...[const Offset(0.73, 0.27), const Offset(0.27, 0.73)],
      if (value == 6) ...[const Offset(0.27, 0.5), const Offset(0.73, 0.5)],
    ];
    for (final pip in pips) {
      canvas.drawCircle(
        Offset(size.width * pip.dx, size.height * pip.dy),
        size.width * 0.085,
        Paint()..color = Colors.black,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DiePainter oldDelegate) =>
      oldDelegate.value != value;
}

class _TurnArrowPainter extends CustomPainter {
  const _TurnArrowPainter({required this.pointsLeft});
  final bool pointsLeft;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final path = Path()
      ..moveTo(0, h / 2)
      ..lineTo(w * 0.55, 0)
      ..lineTo(w * 0.55, h * 0.3)
      ..lineTo(w, h * 0.3)
      ..lineTo(w, h * 0.7)
      ..lineTo(w * 0.55, h * 0.7)
      ..lineTo(w * 0.55, h)
      ..close();
    if (!pointsLeft) {
      canvas.translate(w, 0);
      canvas.scale(-1, 1);
    }
    canvas.drawPath(
      path,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFD54F), Color(0xFFFF8F00)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFF8A4B00)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _TurnArrowPainter oldDelegate) =>
      oldDelegate.pointsLeft != pointsLeft;
}

class _PinPainter extends CustomPainter {
  const _PinPainter(
    this.colour, {
    this.ring = true,
    this.highlight = false,
    this.label,
  });

  final Color colour;
  final bool ring;
  final bool highlight;
  final String? label;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final tipY = ring ? h * 0.77 : h * 0.97;
    final radius = w * 0.42;
    final head = Offset(w / 2, radius + h * 0.02);
    if (ring) {
      final centre = Offset(w / 2, tipY);
      final outer = Rect.fromCenter(
        center: centre,
        width: w * 0.92,
        height: w * 0.62,
      );
      canvas.drawOval(
        outer.shift(Offset(0, w * 0.05)),
        Paint()
          ..color = Colors.black45
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
      );
      canvas.drawOval(outer, Paint()..color = _shade(colour, 0.5));
      canvas.drawOval(
        Rect.fromCenter(center: centre, width: w * 0.72, height: w * 0.46),
        Paint()..color = colour,
      );
      if (highlight) {
        canvas.drawOval(
          outer.inflate(1),
          Paint()
            ..color = Colors.white
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      }
    }
    final theta = math.acos((radius / (tipY - head.dy)).clamp(0.0, 1.0));
    final leftTangent =
        head +
        Offset(math.cos(math.pi / 2 + theta), math.sin(math.pi / 2 + theta)) *
            radius;
    final pin = Path()
      ..moveTo(w / 2, tipY)
      ..lineTo(leftTangent.dx, leftTangent.dy)
      ..arcTo(
        Rect.fromCircle(center: head, radius: radius),
        math.pi / 2 + theta,
        2 * math.pi - 2 * theta,
        false,
      )
      ..close();
    canvas.drawShadow(pin, Colors.black, 3, false);
    canvas.drawPath(
      pin,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Colors.white, Color(0xFFA9AFB6)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      pin,
      Paint()
        ..color = highlight ? Colors.white : const Color(0xFF7A8088)
        ..style = PaintingStyle.stroke
        ..strokeWidth = highlight ? 2.5 : 0.8,
    );
    final core = radius * 0.64;
    canvas.drawCircle(
      head,
      core,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.3, -0.4),
          colors: [Color.lerp(colour, Colors.white, 0.4)!, colour],
        ).createShader(Rect.fromCircle(center: head, radius: core)),
    );
    canvas.drawCircle(
      head + Offset(-core * 0.35, -core * 0.4),
      core * 0.18,
      Paint()..color = Colors.white70,
    );
    if (label != null) {
      final text = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(
            color: Colors.white,
            fontSize: core * 1.45,
            fontWeight: FontWeight.w800,
            height: 1,
            shadows: const [Shadow(color: Colors.black87, blurRadius: 1.5)],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      text.paint(canvas, head - Offset(text.width / 2, text.height / 2));
    }
  }

  @override
  bool shouldRepaint(covariant _PinPainter oldDelegate) =>
      oldDelegate.colour != colour ||
      oldDelegate.ring != ring ||
      oldDelegate.highlight != highlight ||
      oldDelegate.label != label;
}

class _LudoBoardPainter extends CustomPainter {
  const _LudoBoardPainter(this.seatColors, this.activeSeat);

  final List<Color> seatColors;
  final int? activeSeat;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / kBoardGridSize;
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    final fills = <Offset, Color>{
      for (final path in kPathCells) _visualCell(path): Colors.white,
    };
    for (int seat = 0; seat < 4; seat++) {
      final colour = seatColors[seat];
      final origin = _baseOrigin(seat);
      canvas.drawRect(
        Rect.fromLTWH(origin.dx * cell, origin.dy * cell, cell * 6, cell * 6),
        Paint()..color = seat == activeSeat ? _shade(colour, 0.35) : colour,
      );
      final yard = Rect.fromLTWH(
        (origin.dx + 1) * cell,
        (origin.dy + 1) * cell,
        cell * 4,
        cell * 4,
      );
      canvas.drawRect(yard, Paint()..color = Colors.white);
      canvas.drawRect(
        yard,
        Paint()
          ..color = Colors.black54
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
      for (int slot = 0; slot < 4; slot++) {
        canvas.drawCircle(
          Offset(
            (origin.dx + 2 + (slot % 2) * 2) * cell,
            (origin.dy + 2 + (slot ~/ 2) * 2) * cell,
          ),
          cell * 0.47,
          Paint()..color = colour,
        );
      }
      for (final stretch in kHomeStretchCells[seat]) {
        fills[_visualCell(stretch)] = colour;
      }
      fills[_visualCell(kPathCells[kStartIndices[seat]])] = colour;
    }
    for (final entry in fills.entries) {
      final rect = Rect.fromLTWH(
        entry.key.dx * cell,
        entry.key.dy * cell,
        cell,
        cell,
      );
      canvas.drawRect(rect, Paint()..color = entry.value);
      canvas.drawRect(
        rect,
        Paint()
          ..color = Colors.black87
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.6,
      );
    }
    for (final safe in kSafeIndices) {
      if (kStartIndices.contains(safe)) continue;
      final centre =
          (_visualCell(kPathCells[safe]) + const Offset(0.5, 0.5)) * cell;
      // Each safe cell takes the colour of the home base it sits next to.
      _heart(canvas, centre, cell * 0.3, seatColors[(safe ~/ 13).clamp(0, 3)]);
    }
    for (int seat = 0; seat < 4; seat++) {
      const entrance = [50, 11, 24, 37];
      _arrow(
        canvas,
        (_visualCell(kPathCells[entrance[seat]]) + const Offset(0.5, 0.5)) *
            cell,
        _arrowDirections[seat],
        cell,
        seatColors[seat],
      );
    }
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..color = Colors.black87
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  void _heart(Canvas canvas, Offset centre, double size, Color colour) {
    final w = size;
    final path = Path()
      ..moveTo(centre.dx, centre.dy + w * 0.9)
      ..cubicTo(
        centre.dx - w * 1.5,
        centre.dy - w * 0.1,
        centre.dx - w * 0.75,
        centre.dy - w * 1.15,
        centre.dx,
        centre.dy - w * 0.45,
      )
      ..cubicTo(
        centre.dx + w * 0.75,
        centre.dy - w * 1.15,
        centre.dx + w * 1.5,
        centre.dy - w * 0.1,
        centre.dx,
        centre.dy + w * 0.9,
      )
      ..close();
    canvas.drawPath(path, Paint()..color = colour);
    canvas.drawPath(
      path,
      Paint()
        ..color = _shade(colour, 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..strokeJoin = StrokeJoin.round,
    );
  }

  void _arrow(
    Canvas canvas,
    Offset centre,
    Offset direction,
    double cell,
    Color colour,
  ) {
    final normal = Offset(-direction.dy, direction.dx);
    Offset at(double along, double across) =>
        centre + direction * (along * cell) + normal * (across * cell);
    final path = Path()
      ..moveTo(at(0.3, 0).dx, at(0.3, 0).dy)
      ..lineTo(at(0, 0.22).dx, at(0, 0.22).dy)
      ..lineTo(at(0, 0.08).dx, at(0, 0.08).dy)
      ..lineTo(at(-0.3, 0.08).dx, at(-0.3, 0.08).dy)
      ..lineTo(at(-0.3, -0.08).dx, at(-0.3, -0.08).dy)
      ..lineTo(at(0, -0.08).dx, at(0, -0.08).dy)
      ..lineTo(at(0, -0.22).dx, at(0, -0.22).dy)
      ..close();
    canvas.drawPath(path, Paint()..color = colour);
  }

  @override
  bool shouldRepaint(covariant _LudoBoardPainter oldDelegate) =>
      !listEquals(oldDelegate.seatColors, seatColors) ||
      oldDelegate.activeSeat != activeSeat;
}
