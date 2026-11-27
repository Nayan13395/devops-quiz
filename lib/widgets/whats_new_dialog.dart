import 'package:flutter/material.dart';

import '../screens/games_screen.dart';
import '../services/whats_new_service.dart';

class _Highlight {
  final String icon;
  final String title;
  final String description;
  final String? actionLabel;
  final String? featureId;
  final WidgetBuilder? destination;

  const _Highlight(
    this.icon,
    this.title,
    this.description, {
    this.actionLabel,
    this.featureId,
    this.destination,
  });
}

final List<_Highlight> _highlights = [
  _Highlight(
    '🎨',
    'Festival welcome screens',
    'See seasonal artwork on festival days, from the raised Gudi on Gudi Padwa to the Ganapati sketch.',
  ),
  _Highlight(
    '📱',
    'Seasonal Android icons',
    'Your Android launcher icon changes on eligible celebration dates and returns to the regular icon afterward.',
  ),
  _Highlight(
    '🌍',
    'National-day flags',
    'Choose your country or region on the welcome screen to see its flag on national days. All 249 flags work offline.',
  ),
  _Highlight(
    '🎮',
    'More puzzle levels',
    'Explore 100 Maze levels and 200 Arrow Puzzle levels. Maze levels now progress from shorter routes to longer ones.',
    actionLabel: 'Play games',
    featureId: WhatsNewService.games,
    destination: (_) => const GamesScreen(),
  ),
  _Highlight('🏆', 'Achievement milestones',
    'Browse achievements by category and scroll through the flags to see each milestone.'),
];

/// Shows the release highlights once per release.
Future<void> showWhatsNewIfNeeded(BuildContext context) async {
  if (!await WhatsNewService.shouldShowRelease()) return;
  if (!context.mounted) return;

  await WhatsNewService.markReleaseShown();

  if (!context.mounted) return;

  await showWhatsNew(context);
}

Future<void> showWhatsNew(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) {
      final ColorScheme colors = Theme.of(dialogContext).colorScheme;

      return Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520, maxHeight: 640),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                child: Column(
                  children: [
                    const Text('🆕', style: TextStyle(fontSize: 40)),
                    const SizedBox(height: 6),
                    Text(
                      'What\'s New',
                      style: Theme.of(dialogContext).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    Text(
                      'DevOps Quiz ${WhatsNewService.releaseId}',
                      style: TextStyle(color: colors.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: _highlights.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final item = _highlights[index];

                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(item.icon, style: const TextStyle(fontSize: 28)),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.title,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  item.description,
                                  style: TextStyle(
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                                if (item.destination != null)
                                  Align(
                                    alignment: AlignmentDirectional.centerStart,
                                    child: TextButton(
                                      style: TextButton.styleFrom(
                                        padding: EdgeInsets.zero,
                                        minimumSize: const Size(0, 32),
                                        tapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                      ),
                                      onPressed: () {
                                        final navigator = Navigator.of(
                                          dialogContext,
                                        );

                                        if (item.featureId != null) {
                                          WhatsNewService.markFeatureSeen(
                                            item.featureId!,
                                          );
                                        }

                                        navigator.pop();
                                        navigator.push(
                                          MaterialPageRoute(
                                            builder: item.destination!,
                                          ),
                                        );
                                      },
                                      child: Text('${item.actionLabel} →'),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: FilledButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Got it'),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
