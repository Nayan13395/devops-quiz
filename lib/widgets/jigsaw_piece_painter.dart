import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../services/jigsaw_puzzle_service.dart';

/// Fraction of the smaller cell side that a knob reaches beyond the cell.
const double kJigsawKnobDepth = 0.27;

/// Space kept around a cell inside a piece's box so knobs are not clipped.
double jigsawPieceMargin(Size cell) =>
    math.min(cell.width, cell.height) * (kJigsawKnobDepth + 0.04);

/// Outline of a piece in its own box, which is the cell grown by
/// [jigsawPieceMargin] on every side.
Path jigsawPiecePath(JigsawPieceEdges edges, Size cell) {
  final margin = jigsawPieceMargin(cell);
  final unit = math.min(cell.width, cell.height);
  final left = margin;
  final top = margin;
  final right = margin + cell.width;
  final bottom = margin + cell.height;
  final path = Path()..moveTo(left, top);
  _edge(path, Offset(left, top), Offset(right, top), edges.top, unit);
  _edge(path, Offset(right, top), Offset(right, bottom), edges.right, unit);
  _edge(path, Offset(right, bottom), Offset(left, bottom), edges.bottom, unit);
  _edge(path, Offset(left, bottom), Offset(left, top), edges.left, unit);
  return path..close();
}

void _edge(Path path, Offset from, Offset to, int sign, double unit) {
  if (sign == 0) {
    path.lineTo(to.dx, to.dy);
    return;
  }
  final along = to - from;
  final length = along.distance;
  final direction = along / length;
  final outward = Offset(direction.dy, -direction.dx) * sign.toDouble();
  final middle = from + direction * (length / 2);
  Offset at(double x, double depth) =>
      middle + direction * (x * unit) + outward * (depth * unit);
  void curve(double x1, double d1, double x2, double d2, double x3, double d3) {
    final a = at(x1, d1);
    final b = at(x2, d2);
    final c = at(x3, d3);
    path.cubicTo(a.dx, a.dy, b.dx, b.dy, c.dx, c.dy);
  }

  final start = at(-0.13, 0);
  path.lineTo(start.dx, start.dy);
  curve(-0.12, 0.03, -0.10, 0.07, -0.10, 0.12);
  curve(-0.19, 0.15, -0.15, kJigsawKnobDepth, 0, kJigsawKnobDepth);
  curve(0.15, kJigsawKnobDepth, 0.19, 0.15, 0.10, 0.12);
  curve(0.10, 0.07, 0.12, 0.03, 0.13, 0);
  path.lineTo(to.dx, to.dy);
}

/// One bevelled jigsaw piece cut from [image]. The painter's box must be the
/// piece's cell grown by [jigsawPieceMargin]; only the knob and body outline
/// takes pointer hits.
class JigsawPiecePainter extends CustomPainter {
  JigsawPiecePainter({
    required this.image,
    required this.cols,
    required this.rows,
    required this.piece,
    required this.edges,
    required this.cell,
    required this.bevel,
    required this.lifted,
  });

  final ui.Image image;
  final int cols;
  final int rows;
  final int piece;
  final JigsawPieceEdges edges;
  final Size cell;

  /// 1 for a loose piece, less for a joined piece, 0 once the puzzle is done.
  final double bevel;
  final bool lifted;

  late final Path _outline = jigsawPiecePath(edges, cell);

  @override
  bool? hitTest(Offset position) => _outline.contains(position);

  @override
  void paint(Canvas canvas, Size size) {
    final margin = jigsawPieceMargin(cell);
    if (bevel > 0) {
      canvas.drawPath(
        _outline.shift(Offset(0, lifted ? 4 : 1.5)),
        Paint()
          ..color = Colors.black.withValues(alpha: lifted ? 0.45 : 0.32 * bevel)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, lifted ? 5 : 2),
      );
    }
    canvas.save();
    canvas.clipPath(_outline);
    canvas.translate(
      margin - (piece % cols) * cell.width,
      margin - (piece ~/ cols) * cell.height,
    );
    paintImage(
      canvas: canvas,
      rect: Rect.fromLTWH(0, 0, cell.width * cols, cell.height * rows),
      image: image,
      fit: BoxFit.fill,
      filterQuality: FilterQuality.medium,
    );
    canvas.restore();
    if (bevel > 0) {
      canvas.save();
      canvas.clipPath(_outline);
      canvas.drawPath(
        _outline,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(
            1.6,
            math.min(cell.width, cell.height) * 0.09,
          )
          ..strokeJoin = StrokeJoin.round
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white.withValues(alpha: 0.6 * bevel),
              Colors.black.withValues(alpha: 0.5 * bevel),
            ],
          ).createShader(Offset.zero & size),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(JigsawPiecePainter oldDelegate) =>
      oldDelegate.image != image ||
      oldDelegate.cols != cols ||
      oldDelegate.rows != rows ||
      oldDelegate.piece != piece ||
      oldDelegate.edges != edges ||
      oldDelegate.cell != cell ||
      oldDelegate.bevel != bevel ||
      oldDelegate.lifted != lifted;
}

/// Olive, felt-like table the pieces lie on.
class JigsawTablePainter extends CustomPainter {
  const JigsawTablePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = const RadialGradient(
          radius: 0.9,
          colors: [Color(0xFF70735B), Color(0xFF55583F)],
        ).createShader(bounds),
    );
    final random = math.Random(11);
    final speckles = (size.width * size.height / 380).clamp(200, 4000).toInt();
    final light = Paint()..color = const Color(0x14FFFFFF);
    final dark = Paint()..color = const Color(0x1A000000);
    for (var i = 0; i < speckles; i++) {
      final at = Offset(
        random.nextDouble() * size.width,
        random.nextDouble() * size.height,
      );
      canvas.drawCircle(
        at,
        0.6 + random.nextDouble() * 1.4,
        i.isEven ? light : dark,
      );
    }
  }

  @override
  bool shouldRepaint(JigsawTablePainter oldDelegate) => false;
}
