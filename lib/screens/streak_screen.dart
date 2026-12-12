import 'package:flutter/material.dart';

import '../l10n/game_localizations.dart';
import '../services/streak_service.dart';
import '../services/point_service.dart';
import '../widgets/flag_ribbon_track.dart';

class StreakScreen extends StatefulWidget {
  const StreakScreen({super.key});

  @override
  State<StreakScreen> createState() => _StreakScreenState();
}

class _StreakScreenState extends State<StreakScreen> {
  late final stats = StreakService.getStats();

  @override
  Widget build(BuildContext context) {
    final text = gameL10n(context);
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(text.streak)),
      body: SafeArea(
        child: FutureBuilder(
          future: stats,
          builder: (context, snapshot) {
            final data = snapshot.data;
            if (data == null) {
              return const Center(child: CircularProgressIndicator());
            }
            return SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 540),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _FlagLabel(
                        title: text.streakLongest,
                        days: data.longest,
                        end: true,
                      ),
                      SizedBox(
                        height: 168,
                        child: LayoutBuilder(
                          builder: (context, box) => CustomPaint(
                            painter: FlagRibbonTrack(
                              FlagRibbonTrack.path(box.maxWidth),
                              colors,
                            ),
                            child: Stack(
                              children: [
                                Positioned(
                                  right: 11,
                                  top: 13,
                                  child: Icon(
                                    Icons.flag_rounded,
                                    size: 42,
                                    color: colors.tertiary,
                                  ),
                                ),
                                Positioned(
                                  left: 19,
                                  top: 125,
                                  child: Icon(
                                    Icons.flag_rounded,
                                    size: 42,
                                    color: colors.primary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      _FlagLabel(
                        title: text.streakCurrent,
                        days: data.current,
                        end: false,
                      ),
                      const SizedBox(height: 24),
                      const Divider(),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.card_giftcard),
                        title: Text(text.tomorrowsReward),
                        subtitle: Text(
                          '${formatPointValue((data.current + 1) * 100)} ${text.points}',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _FlagLabel extends StatelessWidget {
  const _FlagLabel({
    required this.title,
    required this.days,
    required this.end,
  });
  final String title;
  final int days;
  final bool end;

  @override
  Widget build(BuildContext context) {
    final alignment = end ? TextAlign.right : TextAlign.left;
    final theme = Theme.of(context);
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              textAlign: alignment,
              style: theme.textTheme.titleMedium,
            ),
            Text(
              '$days ${gameL10n(context).days}',
              textAlign: alignment,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: end
                    ? theme.colorScheme.tertiary
                    : theme.colorScheme.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
