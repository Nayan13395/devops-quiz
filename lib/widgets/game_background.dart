import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

class GamePage extends StatelessWidget {
  const GamePage({super.key, required this.builder});

  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) {
    final original = Theme.of(context);
    final colors = ColorScheme.fromSeed(
      seedColor: const Color(0xFF2257BF),
      brightness: Brightness.dark,
    );
    return Theme(
      data: ThemeData(
        useMaterial3: original.useMaterial3,
        platform: original.platform,
        colorScheme: colors,
        scaffoldBackgroundColor: Colors.transparent,
        textTheme: original.textTheme.apply(
          bodyColor: colors.onSurface,
          displayColor: colors.onSurface,
        ),
        appBarTheme: original.appBarTheme.copyWith(
          backgroundColor: original.appBarTheme.backgroundColor ?? original.colorScheme.surface,
          foregroundColor: original.appBarTheme.foregroundColor ?? original.colorScheme.onSurface,
        ),
      ),
      child: GameBackground(child: Builder(builder: builder)),
    );
  }
}

class GameBackground extends StatefulWidget {
  const GameBackground({super.key, required this.child});

  static const baseColor = Color(0xFF0B1E62);
  static const logoAsset = 'assets/icon/app_icon.png';
  final Widget child;

  @override
  State<GameBackground> createState() => _GameBackgroundState();
}

class _GameBackgroundState extends State<GameBackground> {
  ImageStream? _stream;
  ImageInfo? _logo;
  late final _listener = ImageStreamListener(_onImage);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final stream = const AssetImage(
      GameBackground.logoAsset,
    ).resolve(createLocalImageConfiguration(context));
    if (_stream?.key == stream.key) return;
    _stream?.removeListener(_listener);
    _stream = stream;
    stream.addListener(_listener);
  }

  void _onImage(ImageInfo image, bool synchronousCall) {
    final previous = _logo;
    setState(() => _logo = image);
    previous?.dispose();
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    _logo?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(
        child: IgnorePointer(
          child: ExcludeSemantics(
            child: RepaintBoundary(
              child: CustomPaint(painter: _GameBackdropPainter(_logo?.image)),
            ),
          ),
        ),
      ),
      widget.child,
    ],
  );
}

class _GameBackdropPainter extends CustomPainter {
  const _GameBackdropPainter(this.logo);

  final ui.Image? logo;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2257BF), GameBackground.baseColor],
        ).createShader(bounds),
    );
    final step = math.max(56.0, size.shortestSide / 5);
    final line = Paint()
      ..color = const Color(0x1AFFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = step * 0.12;
    final image = logo;
    final logoPaint = Paint()
      ..color = const Color(0x47FFFFFF)
      ..filterQuality = FilterQuality.low;
    for (int row = -1; row * step < size.height + step; row++) {
      for (int column = -1; column * step < size.width + step; column++) {
        final centre = Offset(
          column * step + (row.isOdd ? step / 2 : 0),
          row * step,
        );
        canvas.save();
        canvas.translate(centre.dx, centre.dy);
        canvas.rotate(math.pi / 4);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset.zero,
              width: step * 0.62,
              height: step * 0.62,
            ),
            Radius.circular(step * 0.14),
          ),
          line,
        );
        canvas.restore();
        if (image != null) {
          final target = Rect.fromCenter(
            center: centre,
            width: step * 0.46,
            height: step * 0.46,
          );
          canvas.save();
          canvas.clipPath(Path()..addOval(target));
          canvas.drawImageRect(
            image,
            Rect.fromLTWH(
              image.width * 0.075,
              image.height * 0.064,
              image.width * 0.85,
              image.height * 0.85,
            ),
            target,
            logoPaint,
          );
          canvas.restore();
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _GameBackdropPainter oldDelegate) =>
      oldDelegate.logo != logo;
}
