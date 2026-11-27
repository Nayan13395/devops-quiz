import 'dart:math' as math;

import 'package:flutter/material.dart';

class GameBoardLayout extends StatelessWidget {
  const GameBoardLayout({
    super.key,
    required this.header,
    required this.boardBuilder,
    required this.controls,
    required this.maxBoardWidth,
    this.boardAspectRatio = 1,
    this.boardExtraHeight = 0,
    this.padding = const EdgeInsets.all(16),
  });

  final List<Widget> header;
  final Widget Function(double width) boardBuilder;
  final List<Widget> controls;
  final double maxBoardWidth;
  final double boardAspectRatio;
  final double boardExtraHeight;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      if (constraints.maxWidth >= 900 && constraints.maxHeight >= 480) {
        const sidebarWidth = 320.0;
        const gap = 24.0;
        final boardWidth = math.min(
          maxBoardWidth,
          math.min(
            constraints.maxWidth - padding.horizontal - sidebarWidth - gap,
            (constraints.maxHeight - padding.vertical - boardExtraHeight) *
                boardAspectRatio,
          ),
        );
        return Padding(
          padding: padding,
          child: Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(width: boardWidth, child: boardBuilder(boardWidth)),
                const SizedBox(width: gap),
                SizedBox(
                  width: sidebarWidth,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [...header, ...controls],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      }

      return SingleChildScrollView(
        padding: padding,
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxBoardWidth),
            child: LayoutBuilder(
              builder: (context, box) => Column(
                children: [...header, boardBuilder(box.maxWidth), ...controls],
              ),
            ),
          ),
        ),
      );
    },
  );
}
