import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../theme_provider.dart';
import '../l10n/achievement_localizations.dart';
import '../l10n/app_localizations.dart';
import '../l10n/game_localizations.dart';
import '../models/app_theme.dart';
import '../services/point_service.dart';
import '../services/theme_service.dart';

class ThemeScreen extends StatefulWidget {
  const ThemeScreen({super.key});

  @override
  State<ThemeScreen> createState() => _ThemeScreenState();
}

class _ThemeScreenState extends State<ThemeScreen> {
  int totalPoints = 0;
  bool loading = true;
  bool _searchOpen = false;
  bool _isGridView = false;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadPoints();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _toggleSearch() {
    setState(() {
      _searchOpen = !_searchOpen;
      if (!_searchOpen) _searchController.clear();
    });
  }

  Future<void> _loadPoints() async {
    final points = await PointService.getTotalPoints();

    if (!mounted) return;

    setState(() {
      totalPoints = points;
      loading = false;
    });
  }

  Future<void> _selectTheme(AppThemeInfo theme) async {
    final now = DateTime.now();
    final bool unlocked = ThemeService.isThemeUnlocked(
      theme: theme,
      totalPoints: totalPoints,
      now: now,
    );

    if (!unlocked) {
      _showLockedDialog(theme);
      return;
    }

    final provider = context.read<ThemeProvider>();

    final changed = await provider.setTheme(
      theme: theme.type,
      totalPoints: totalPoints,
      now: now,
    );

    if (!mounted) return;

    if (changed) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${theme.emoji} ${themeDisplayName(context, theme)} theme applied!',
          ),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  void _showLockedDialog(AppThemeInfo theme) {
    final remaining = ThemeService.pointsRemaining(
      theme: theme,
      totalPoints: totalPoints,
    );

    final progress = ThemeService.unlockProgress(
      theme: theme,
      totalPoints: totalPoints,
    );

    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          icon: const Icon(Icons.lock_outline, size: 42),

          title: Text(
            '${theme.emoji} ${themeDisplayName(dialogContext, theme)}',
            textAlign: TextAlign.center,
          ),

          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'This theme is still locked.',
                textAlign: TextAlign.center,
              ),

              const SizedBox(height: 16),

              if (theme.category == ThemeCategory.special)
                Text(
                  theme.annualFreePeriod == null
                      ? 'Available through special availability or coupons.'
                      : 'Available during its special free period or with a coupon.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                )
              else ...[
                Text(
                  'Unlock at '
                  '${_formatPoints(theme.requiredPoints)} points',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(
                  'You need '
                  '${_formatPoints(remaining)} more points.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 18),
                LinearProgressIndicator(
                  value: progress,
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(10),
                ),
                const SizedBox(height: 8),
                Text(
                  '${_formatPoints(totalPoints)} / '
                  '${_formatPoints(theme.requiredPoints)}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ],
            ],
          ),

          actionsAlignment: MainAxisAlignment.center,

          actions: [
            FilledButton(
              onPressed: () {
                Navigator.pop(dialogContext);
              },
              child: const Text('OK'),
            ),
          ],
        );
      },
    );
  }

  String _formatPoints(int points) {
    return formatPointValue(points);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('🎨 Themes'),
        actions: [
          Consumer<ThemeProvider>(
            builder: (context, provider, child) => Tooltip(
              message: provider.autoThemeEnabled
                  ? 'Turn off daily automatic themes'
                  : 'Automatically change to an unlocked theme every day',
              child: TextButton.icon(
                key: const ValueKey('theme-auto-toggle'),
                onPressed: loading
                    ? null
                    : () => provider.toggleAutoTheme(totalPoints: totalPoints),
                style: TextButton.styleFrom(
                  backgroundColor: provider.autoThemeEnabled
                      ? Theme.of(context).colorScheme.primaryContainer
                      : null,
                ),
                icon: Icon(
                  provider.autoThemeEnabled
                      ? Icons.autorenew_rounded
                      : Icons.auto_awesome_outlined,
                ),
                label: const Text('Auto'),
              ),
            ),
          ),
          IconButton(
            key: const ValueKey('theme-view-toggle'),
            tooltip: _isGridView
                ? AppLocalizations.of(context)!.switchToListView
                : AppLocalizations.of(context)!.switchToGridView,
            onPressed: () => setState(() => _isGridView = !_isGridView),
            icon: Icon(
              _isGridView
                  ? Icons.view_list_rounded
                  : Icons.grid_view_rounded,
            ),
          ),
          IconButton(
            key: const ValueKey('theme-search-toggle'),
            tooltip: _searchOpen ? 'Close theme search' : 'Search themes',
            onPressed: _toggleSearch,
            icon: Icon(
              _searchOpen ? Icons.close_rounded : Icons.search_rounded,
            ),
          ),
        ],
      ),

      body: RefreshIndicator(
        onRefresh: _loadPoints,
        child: loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  // ================================
                  // POINTS HEADER
                  // ================================
                  _buildPointsHeader(),

                  Consumer<ThemeProvider>(
                    builder: (context, provider, child) => SwitchListTile(
                      key: const ValueKey('theme-system-toggle'),
                      secondary: const Icon(Icons.brightness_auto_outlined),
                      title: const Text('System theme'),
                      subtitle: const Text(
                        'Selected theme at 6:00 AM, dark at 6:00 PM (local time)',
                      ),
                      value: provider.systemThemeEnabled,
                      onChanged: provider.setSystemThemeEnabled,
                    ),
                  ),

                  const SizedBox(height: 22),

                  const Text(
                    'Choose Your Theme',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                  ),

                  const SizedBox(height: 5),

                  Text(
                    'Earn points by completing quizzes '
                    'to unlock new themes.',
                    style: TextStyle(
                      fontSize: 14,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),

                  const SizedBox(height: 18),

                  if (_searchOpen) ...[
                    TextField(
                      key: const ValueKey('theme-search-field'),
                      controller: _searchController,
                      autofocus: true,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: 'Search themes',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: _searchController.text.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'Clear search',
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() {});
                                },
                                icon: const Icon(Icons.clear_rounded),
                              ),
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  Consumer<ThemeProvider>(
                    builder: (context, provider, child) {
                      final query = _searchController.text.trim().toLowerCase();
                      final now = DateTime.now();
                      final themes = AppThemes.sortedByUnlock
                          .where(
                            (theme) =>
                                ((theme.releaseDate == null &&
                                        theme.annualFreePeriod == null) ||
                                    AppThemes.isFreeNow(theme, now: now)) &&
                                (themeDisplayName(
                                      context,
                                      theme,
                                    ).toLowerCase().contains(query) ||
                                    theme.name.toLowerCase().contains(query)),
                          )
                          .toList();
                      if (themes.isEmpty) {
                        return const Padding(
                          padding: EdgeInsets.symmetric(vertical: 28),
                          child: Center(child: Text('No themes found')),
                        );
                      }

                      final pointsThemes = themes
                          .where(
                            (theme) => theme.category == ThemeCategory.points,
                          )
                          .toList();
                      final specialThemes = themes
                          .where(
                            (theme) => theme.category == ThemeCategory.special,
                          )
                          .toList();

                      Widget themeSection(List<AppThemeInfo> list) {
                        if (!_isGridView) {
                          return Column(
                            children: [
                              for (final theme in list)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: _buildThemeCard(theme, provider),
                                ),
                            ],
                          );
                        }
                        return LayoutBuilder(
                          builder: (context, constraints) {
                            final cols = constraints.maxWidth >= 900
                                ? 4
                                : constraints.maxWidth >= 600
                                ? 3
                                : 2;
                            return GridView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              gridDelegate:
                                  SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: cols,
                                    crossAxisSpacing: 12,
                                    mainAxisSpacing: 12,
                                    mainAxisExtent: 170,
                                  ),
                              itemCount: list.length,
                              itemBuilder: (_, index) =>
                                  _buildThemeCard(list[index], provider,
                                      compact: true),
                            );
                          },
                        );
                      }

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (pointsThemes.isNotEmpty) ...[
                            Text(
                              themeCategoryLabel(context, ThemeCategory.points),
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 10),
                            themeSection(pointsThemes),
                          ],
                          if (specialThemes.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text(
                              themeCategoryLabel(
                                context,
                                ThemeCategory.special,
                              ),
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 10),
                            themeSection(specialThemes),
                          ],
                        ],
                      );
                    },
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildPointsHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primary,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.stars_rounded,
              color: Theme.of(context).colorScheme.onPrimary,
              size: 30,
            ),
          ),

          const SizedBox(width: 15),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Your Points', style: TextStyle(fontSize: 14)),

                Text(
                  _formatPoints(totalPoints),
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),

          const Text('🏆', style: TextStyle(fontSize: 34)),
        ],
      ),
    );
  }

  Widget _buildThemeCard(
    AppThemeInfo theme,
    ThemeProvider provider, {
    bool compact = false,
  }) {
    final freePeriod = themeFreePeriodText(context, theme);
    final freeUntil = AppThemes.freeUntil(theme);
    final freeNow = freeUntil != null;
    final bool unlocked = ThemeService.isThemeUnlocked(
      theme: theme,
      totalPoints: totalPoints,
    );

    final bool selected = provider.selectedTheme == theme.type;

    final progress = ThemeService.unlockProgress(
      theme: theme,
      totalPoints: totalPoints,
    );

    final remaining = ThemeService.pointsRemaining(
      theme: theme,
      totalPoints: totalPoints,
    );

    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,

        borderRadius: BorderRadius.circular(20),

        border: Border.all(
          color: selected
              ? Theme.of(context).colorScheme.primary
              : Theme.of(context).colorScheme.outlineVariant,
          width: selected ? 2.5 : 1,
        ),

        boxShadow: [
          if (selected)
            BoxShadow(
              color: Theme.of(
                context,
              ).colorScheme.primary.withValues(alpha: 0.20),
              blurRadius: 12,
              spreadRadius: 1,
            ),
        ],
      ),

      child: Material(
        color: Colors.transparent,

        child: InkWell(
          borderRadius: BorderRadius.circular(20),

          onTap: () {
            _selectTheme(theme);
          },

          child: Padding(
            padding: EdgeInsets.all(compact ? 12 : 15),

            child: compact
                ? Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: theme.gradientColors,
                              ),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              theme.emoji,
                              style: const TextStyle(fontSize: 22),
                            ),
                          ),
                          if (selected)
                            Icon(
                              Icons.check_circle,
                              color: Theme.of(context).colorScheme.primary,
                              size: 24,
                            )
                          else if (unlocked)
                            const Icon(Icons.lock_open_rounded, size: 22)
                          else
                            const Icon(Icons.lock_rounded, size: 22),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          themeDisplayName(context, theme),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          theme.requiredPoints == 0
                              ? 'Free'
                              : _formatPoints(theme.requiredPoints),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                      if (!unlocked && theme.requiredPoints > 0) ...[
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: LinearProgressIndicator(
                            value: progress,
                            minHeight: 5,
                          ),
                        ),
                      ],
                    ],
                  )
                : Column(
              children: [
                Row(
                  children: [
                    // ======================
                    // COLOR PREVIEW
                    // ======================
                    Container(
                      width: 58,
                      height: 58,
                      alignment: Alignment.center,

                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: theme.gradientColors,
                        ),

                        borderRadius: BorderRadius.circular(16),
                      ),

                      child: Text(
                        theme.emoji,
                        style: const TextStyle(fontSize: 28),
                      ),
                    ),

                    const SizedBox(width: 15),

                    // ======================
                    // NAME
                    // ======================
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            themeDisplayName(context, theme),
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),

                          const SizedBox(height: 5),

                          if (freeUntil != null)
                            Text(
                              gameL10n(context).themeFreeForEveryoneUntil(
                                MaterialLocalizations.of(
                                  context,
                                ).formatMediumDate(freeUntil),
                              ),
                            )
                          else if (theme.category == ThemeCategory.special)
                            const Text('Special availability')
                          else if (theme.requiredPoints == 0)
                            const Text('Free Theme')
                          else if (unlocked)
                            Text(
                              'Unlocked at '
                              '${_formatPoints(theme.requiredPoints)} points',
                            )
                          else
                            Text(
                              'Requires '
                              '${_formatPoints(theme.requiredPoints)} points',
                              style: TextStyle(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                            ),
                          if (freePeriod != null && !freeNow) ...[
                            const SizedBox(height: 4),
                            Text(
                              freePeriod,
                              style: TextStyle(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),

                    // ======================
                    // STATUS
                    // ======================
                    if (selected)
                      Icon(
                        Icons.check_circle,
                        color: Theme.of(context).colorScheme.primary,
                        size: 30,
                      )
                    else if (unlocked)
                      const Icon(Icons.lock_open_rounded)
                    else
                      const Icon(Icons.lock_rounded),
                  ],
                ),

                // ==========================
                // LOCK PROGRESS
                // ==========================
                if (!unlocked && theme.requiredPoints > 0) ...[
                  const SizedBox(height: 14),

                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 7,
                    ),
                  ),

                  const SizedBox(height: 7),

                  SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      spacing: 16,
                      runSpacing: 8,
                      children: [
                        Text(
                          '${_formatPoints(totalPoints)} / '
                          '${_formatPoints(theme.requiredPoints)}',
                          style: const TextStyle(fontSize: 12),
                        ),

                        Text(
                          '${_formatPoints(remaining)} more',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
