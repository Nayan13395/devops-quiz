import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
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
    '🏆',
    'Your account, your progress',
    'Switch accounts without mixing points, saved questions, or game progress on this device. Sign back in to pick up where you left off.',
  ),
  _Highlight(
    '📱',
    'Sign in by logo',
    'Choose your sign-in method by its logo, even on festival and sports-day welcome screens. Guest play is still available.',
  ),
  _Highlight(
    '🎨',
    'Light and dark on a schedule',
    'Set your theme to switch to light at 6 AM and dark at 6 PM, using your local time.',
  ),
  _Highlight(
    '🎮',
    'Auto turns for board games',
    'Turn on Auto for individual players in Chess, Connect Four, Snakes and Ladders, and Tic-Tac-Toe.',
    actionLabel: 'Play games',
    featureId: WhatsNewService.games,
    destination: (_) => const GamesScreen(),
  ),
  _Highlight(
    '🧩',
    'Jigsaw pieces stay on the board',
    'Joining two groups of pieces no longer makes the puzzle board go blank.',
  ),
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
  final l10n = AppLocalizations.of(context);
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
                      l10n?.whatsNew ?? 'What\'s New',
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
                  child: Text(l10n?.gameUiGotIt ?? 'Got it'),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
