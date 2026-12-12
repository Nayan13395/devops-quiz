import 'dart:math' as math;

import 'package:flutter/material.dart';

class OptionButton extends StatefulWidget {
  final String text;
  final Color backgroundColor;
  final bool isLocked;
  final bool isCorrectAnswer;
  final bool isSelectedAnswer;
  final VoidCallback onPressed;

  const OptionButton({
    super.key,
    required this.text,
    required this.backgroundColor,
    required this.isLocked,
    required this.isCorrectAnswer,
    required this.isSelectedAnswer,
    required this.onPressed,
  });

  @override
  State<OptionButton> createState() => _OptionButtonState();
}

class _OptionButtonState extends State<OptionButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _successController;
  bool _reduceMotion = false;
  bool _dependenciesInitialized = false;

  bool get _isSuccess =>
      widget.isLocked && widget.isCorrectAnswer && widget.isSelectedAnswer;

  @override
  void initState() {
    super.initState();
    _successController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bool reduceMotion =
        MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.accessibleNavigationOf(context);

    if (_isSuccess) {
      if (reduceMotion) {
        _successController.value = 1;
      } else if (!_dependenciesInitialized || _reduceMotion) {
        _successController.forward(from: 0);
      }
    }

    _reduceMotion = reduceMotion;
    _dependenciesInitialized = true;
  }

  @override
  void didUpdateWidget(covariant OptionButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    final bool wasSuccess =
        oldWidget.isLocked &&
        oldWidget.isCorrectAnswer &&
        oldWidget.isSelectedAnswer;

    if (_isSuccess && !wasSuccess) {
      if (_reduceMotion) {
        _successController.value = 1;
      } else {
        _successController.forward(from: 0);
      }
    } else if (!_isSuccess) {
      _successController.value = 0;
    }
  }

  @override
  void dispose() {
    _successController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final double screenWidth = MediaQuery.sizeOf(context).width;
    final bool isSmallScreen = screenWidth < 400;
    final Color successColor = Colors.green.shade600;
    final Color foregroundColor = _getForegroundColor(
      colorScheme,
      isSuccess: _isSuccess,
    );
    final baseFontSize =
        theme.textTheme.titleMedium?.fontSize ?? (isSmallScreen ? 15.0 : 17.0);
    final reduction = widget.text.length > 120
        ? 2.0
        : widget.text.length > 60
        ? 1.0
        : 0.0;
    final fontSize = math.max(14.0, baseFontSize - reduction);
    final TextStyle optionStyle =
        theme.textTheme.titleMedium?.copyWith(
          fontSize: fontSize,
          fontWeight: _isSuccess ? FontWeight.bold : FontWeight.w500,
          height: 1.25,
          color: foregroundColor,
        ) ??
        TextStyle(
          fontSize: fontSize,
          height: 1.25,
          fontWeight: _isSuccess ? FontWeight.bold : FontWeight.w500,
          color: foregroundColor,
        );
    final Color buttonBackground = _isSuccess
        ? Color.lerp(
            colorScheme.surface,
            successColor,
            theme.brightness == Brightness.dark ? 0.18 : 0.08,
          )!
        : widget.backgroundColor;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SizedBox(
        width: double.infinity,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
          opacity: widget.isLocked && !widget.isSelectedAnswer ? 0.42 : 1,
          child: ElevatedButton(
            onPressed: widget.isLocked ? null : widget.onPressed,
            style: ElevatedButton.styleFrom(
              backgroundColor: buttonBackground,
              disabledBackgroundColor: buttonBackground,
              foregroundColor: foregroundColor,
              disabledForegroundColor: foregroundColor,
              elevation: _isSuccess ? 0 : 3,
              shadowColor: colorScheme.shadow.withValues(alpha: 0.20),
              minimumSize: const Size(double.infinity, 56),
              padding: EdgeInsets.symmetric(
                horizontal: isSmallScreen ? 12 : 18,
                vertical: isSmallScreen ? 12 : 15,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
                side: BorderSide(
                  color: _isSuccess
                      ? successColor
                      : colorScheme.outlineVariant.withValues(alpha: 0.35),
                  width: _isSuccess ? 1.5 : 1,
                ),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    widget.text,
                    textAlign: TextAlign.start,
                    textDirection: Directionality.of(context),
                    softWrap: true,
                    style: optionStyle,
                  ),
                ),
                if (_isSuccess) ...[
                  const SizedBox(width: 4),
                  SizedBox(width: 40, height: 40, child: _successBadge()),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _successBadge() {
    if (_reduceMotion) {
      return Icon(Icons.check_circle, color: Colors.green.shade700, size: 28);
    }

    return AnimatedBuilder(
      animation: _successController,
      builder: (context, child) {
        final double progress = _successController.value;
        final double scale =
            0.65 + 0.35 * Curves.easeOutBack.transform(progress);
        return Stack(
          fit: StackFit.expand,
          children: [
            CustomPaint(
              key: const ValueKey<String>('answer-confetti'),
              painter: _SuccessConfettiPainter(progress: progress),
            ),
            Center(
              child: Opacity(
                key: const ValueKey<String>('success-check-opacity'),
                opacity: Curves.easeOut.transform(progress),
                child: Transform.scale(scale: scale, child: child),
              ),
            ),
          ],
        );
      },
      child: Icon(Icons.check_circle, color: Colors.green.shade700, size: 28),
    );
  }

  Color _getForegroundColor(
    ColorScheme colorScheme, {
    required bool isSuccess,
  }) {
    if (isSuccess) {
      return colorScheme.onSurface;
    }
    if (widget.isCorrectAnswer) {
      return Colors.white;
    }

    final HSLColor hsl = HSLColor.fromColor(widget.backgroundColor);
    if (widget.isLocked && hsl.saturation > 0.35 && hsl.lightness < 0.65) {
      return Colors.white;
    }

    return colorScheme.onSurface;
  }
}

class _SuccessConfettiPainter extends CustomPainter {
  final double progress;

  const _SuccessConfettiPainter({required this.progress});

  static const List<double> _angles = [
    -math.pi * 0.95,
    -math.pi * 0.70,
    -math.pi * 0.48,
    -math.pi * 0.25,
    math.pi * 0.05,
    math.pi * 0.30,
    math.pi * 0.52,
    math.pi * 0.76,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0 || progress >= 1) {
      return;
    }

    final double distance = 6 + 17 * Curves.easeOut.transform(progress);
    final double opacity = (1 - progress).clamp(0.0, 1.0);
    final Offset center = size.center(Offset.zero);

    for (int i = 0; i < _angles.length; i++) {
      final double angle = _angles[i];
      final Offset position =
          center +
          Offset(math.cos(angle) * distance, math.sin(angle) * distance);
      final Color color = Color.lerp(
        Colors.green.shade600,
        Colors.lightGreen.shade400,
        i / (_angles.length - 1),
      )!.withValues(alpha: opacity);
      final Paint paint = Paint()..color = color;

      canvas.save();
      canvas.translate(position.dx, position.dy);
      canvas.rotate(angle + math.pi / 4);
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset.zero,
          width: i.isEven ? 3 : 4,
          height: i.isEven ? 6 : 5,
        ),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _SuccessConfettiPainter oldDelegate) =>
      progress != oldDelegate.progress;
}
