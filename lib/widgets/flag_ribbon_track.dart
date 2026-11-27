import 'package:flutter/material.dart';

class FlagRibbonTrack extends CustomPainter {
  const FlagRibbonTrack(this.route, this.colors);
  final Path route;
  final ColorScheme colors;

  static Path path(double width) => Path()
    ..moveTo(28, 162)
    ..cubicTo(width * .46, 170, width - 18, 162, width - 34, 126)
    ..cubicTo(width - 48, 96, 66, 126, 66, 90)
    ..cubicTo(66, 64, width * .66, 77, width - 34, 50);

  @override
  void paint(Canvas canvas, Size size) {
    final brush = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 12
      ..color = colors.secondaryContainer;
    canvas.drawPath(route, brush);
    brush
      ..strokeWidth = 2
      ..color = colors.secondary;
    canvas.drawPath(route, brush);
  }

  @override
  bool shouldRepaint(FlagRibbonTrack oldDelegate) =>
      oldDelegate.colors != colors || oldDelegate.route != route;
}
