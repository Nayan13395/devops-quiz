import 'package:flutter/material.dart';

import '../l10n/game_localizations.dart';

class GameAutoControls extends StatelessWidget {
  const GameAutoControls({
    super.key,
    required this.names,
    required this.isAuto,
    required this.onChanged,
    this.fixedSeat,
    this.disabled = false,
  });

  final List<String> names;
  final bool Function(int seat) isAuto;
  final void Function(int seat, bool enabled) onChanged;
  final int? fixedSeat;
  final bool disabled;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: 8,
    children: [
      Text(gameL10n(context).gameUiAutoPlay),
      for (var seat = 0; seat < names.length; seat++)
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(names[seat]),
            Semantics(
              label: '${gameL10n(context).gameUiAutoPlay}: ${names[seat]}',
              child: Switch(
                key: ValueKey('auto-seat-$seat'),
                value: isAuto(seat),
                onChanged: disabled || fixedSeat == seat
                    ? null
                    : (value) => onChanged(seat, value),
              ),
            ),
          ],
        ),
    ],
  );
}
