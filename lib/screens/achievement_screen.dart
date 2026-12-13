import 'dart:math' as math;
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import '../l10n/achievement_localizations.dart';
import '../l10n/app_localizations.dart';
import '../models/achievement.dart';
import '../services/achievement_service.dart';
import '../services/point_service.dart';
import '../widgets/flag_ribbon_track.dart';

class AchievementScreen extends StatefulWidget {
  const AchievementScreen({super.key});
  @override
  State<AchievementScreen> createState() => _AchievementScreenState();
}

class _AchievementScreenState extends State<AchievementScreen> {
  late final achievements = AchievementService.getAchievements();
  bool _isGridView = false;

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context)!;
    final categories = {
      'quiz': ('DevOps Quiz', Icons.quiz_outlined),
      'streak': (text.streak, Icons.local_fire_department_outlined),
      'points': (text.points, Icons.stars_outlined),
      'daily': (text.dailyQuiz, Icons.today_outlined),
      'sets': (text.set, Icons.layers_outlined),
      'cert': (text.certificates, Icons.workspace_premium_outlined),
    };
    return Scaffold(
      appBar: AppBar(
        title: Text(text.achievements),
        actions: [
          IconButton(
            key: const ValueKey('achievements-view-toggle'),
            tooltip: _isGridView
                ? text.switchToListView
                : text.switchToGridView,
            onPressed: () => setState(() => _isGridView = !_isGridView),
            icon: Icon(
              _isGridView
                  ? Icons.view_list_rounded
                  : Icons.grid_view_rounded,
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: FutureBuilder(
          future: achievements,
          builder: (context, snapshot) {
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final groups = <String, List<Achievement>>{};
            for (final item in snapshot.requireData) {
              (groups[AchievementService.metricFor(item.id) ?? item.id] ??= [])
                  .add(item);
            }
            final colors = Theme.of(context).colorScheme;
            var offset = 0;
            final entries = groups.entries.toList();
            if (_isGridView) {
              return LayoutBuilder(
                builder: (context, constraints) {
                  final cols = constraints.maxWidth >= 900
                      ? 4
                      : constraints.maxWidth >= 600
                      ? 3
                      : 2;
                  return GridView.builder(
                    padding: const EdgeInsets.all(16),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: cols,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: 1.05,
                    ),
                    itemCount: entries.length,
                    itemBuilder: (context, index) {
                      final entry = entries[index];
                      final items = entry.value
                        ..sort(
                          (first, second) =>
                              first.target.compareTo(second.target),
                        );
                      final (label, icon) =
                          categories[entry.key] ??
                          (
                            achievementText(context, items.first).title,
                            Icons.verified_outlined,
                          );
                      final earned =
                          items.where((item) => item.unlocked).length;
                      final firstColor = offset;
                      offset += items.length;
                      return Card(
                        key: ValueKey('achievement-category-${entry.key}'),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  _PathScreen(label, items, firstColor),
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                CircleAvatar(
                                  backgroundColor: colors.primaryContainer,
                                  foregroundColor: colors.onPrimaryContainer,
                                  child: Icon(icon),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  label,
                                  textAlign: TextAlign.center,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                LinearProgressIndicator(
                                  value: earned / items.length,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  '$earned/${items.length}',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              );
            }
            return ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              children: groups.entries.map((entry) {
                final items = entry.value
                  ..sort(
                    (first, second) => first.target.compareTo(second.target),
                  );
                final (label, icon) =
                    categories[entry.key] ??
                    (
                      achievementText(context, items.first).title,
                      Icons.verified_outlined,
                    );
                final earned = items.where((item) => item.unlocked).length;
                final firstColor = offset;
                offset += items.length;
                return ListTile(
                  key: ValueKey('achievement-category-${entry.key}'),
                  leading: CircleAvatar(
                    backgroundColor: colors.primaryContainer,
                    foregroundColor: colors.onPrimaryContainer,
                    child: Icon(icon),
                  ),
                  title: Text(label),
                  subtitle: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: LinearProgressIndicator(
                      value: earned / items.length,
                    ),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('$earned/${items.length}'),
                      const Icon(Icons.chevron_right),
                    ],
                  ),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => _PathScreen(label, items, firstColor),
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
      ),
    );
  }
}

class _PathScreen extends StatefulWidget {
  const _PathScreen(this.title, this.items, this.offset);
  final String title;
  final List<Achievement> items;
  final int offset;
  @override
  State<_PathScreen> createState() => _PathScreenState();
}

class _PathScreenState extends State<_PathScreen> {
  static const width = 84.0;
  int selected = 0;
  late final controller = ScrollController(keepScrollOffset: false)
    ..addListener(_trackSelection);

  void _trackSelection() {
    if (controller.position.userScrollDirection == ScrollDirection.idle) return;
    final index = (controller.offset / width).round().clamp(
      0,
      widget.items.length - 1,
    );
    if (selected != index) setState(() => selected = index);
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context)!;
    final colors = Theme.of(context).colorScheme;
    final item = widget.items[selected];
    final caption = achievementText(context, item);
    final count = item.unlocked ? item.target : item.current;
    void go(int target) {
      setState(() => selected = target);
      controller.animateTo(
        math.min(target * width, controller.position.maxScrollExtent),
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Directionality(
              textDirection: TextDirection.ltr,
              child: Row(
                children: [
                  IconButton(
                    tooltip: text.learningControlPrevious,
                    onPressed: selected > 0 ? () => go(selected - 1) : null,
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Expanded(
                    child: Text(
                      '${selected + 1} / ${widget.items.length}',
                      textAlign: TextAlign.center,
                    ),
                  ),
                  IconButton(
                    tooltip: text.next,
                    onPressed: selected + 1 < widget.items.length
                        ? () => go(selected + 1)
                        : null,
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 240,
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: ScrollConfiguration(
                  behavior: ScrollConfiguration.of(context).copyWith(
                    dragDevices: {
                      ...ScrollConfiguration.of(context).dragDevices,
                      PointerDeviceKind.mouse,
                    },
                  ),
                  child: LayoutBuilder(
                    builder: (context, box) {
                      final length = widget.items.length;
                      const origin = width / 2;
                      final trackWidth = math.max(box.maxWidth, length * width);
                      final spacing = length > 1
                          ? (trackWidth - width) / (length - 1)
                          : width;
                      double altitude(int slot) =>
                          148 - 45 * math.sin(slot * math.pi / 2);
                      final route = Path()
                        ..moveTo(origin - width / 2, altitude(0))
                        ..lineTo(origin, altitude(0));
                      for (var slot = 1; slot < length; slot++) {
                        final center = origin + slot * spacing;
                        route.cubicTo(
                          center - spacing * .65,
                          altitude(slot - 1),
                          center - spacing * .4,
                          altitude(slot),
                          center,
                          altitude(slot),
                        );
                      }
                      route.lineTo(trackWidth, altitude(length - 1));
                      return SingleChildScrollView(
                        controller: controller,
                        scrollDirection: Axis.horizontal,
                        child: SizedBox(
                          width: trackWidth,
                          child: Stack(
                            children: [
                              Positioned.fill(
                                child: CustomPaint(
                                  painter: FlagRibbonTrack(route, colors),
                                ),
                              ),
                              for (
                                var position = 0;
                                position < length;
                                position++
                              )
                                Positioned(
                                  left: position * spacing,
                                  top: altitude(position) - 66,
                                  width: width,
                                  height: 66,
                                  child: Builder(
                                    builder: (context) {
                                      final milestone = widget.items[position];
                                      final hue =
                                          (201 +
                                              (widget.offset + position) *
                                                  137.508) %
                                          360;
                                      final color = HSLColor.fromAHSL(
                                        1,
                                        hue,
                                        .76,
                                        colors.brightness == Brightness.dark
                                            ? 0.70
                                            : 0.35,
                                      ).toColor();
                                      return Semantics(
                                        selected: position == selected,
                                        button: true,
                                        child: Tooltip(
                                          message: achievementText(
                                            context,
                                            milestone,
                                          ).title,
                                          child: InkWell(
                                            onTap: () => go(position),
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                            child: Column(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.end,
                                              children: [
                                                Icon(
                                                  Icons.flag_rounded,
                                                  key: ValueKey(
                                                    'milestone-flag-${milestone.id}',
                                                  ),
                                                  color: color,
                                                  size: position == selected
                                                      ? 36
                                                      : 29,
                                                ),
                                                FittedBox(
                                                  child: Row(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      if (milestone.unlocked)
                                                        const Icon(
                                                          Icons.check,
                                                          size: 14,
                                                        ),
                                                      Text(
                                                        '${milestone.target}',
                                                      ),
                                                    ],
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
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
            Text(
              caption.title,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 6),
            Text(caption.description),
            const SizedBox(height: 16),
            LinearProgressIndicator(
              value: item.unlocked ? 1 : item.progress.clamp(0, 1).toDouble(),
            ),
            const SizedBox(height: 8),
            Text(
              '$count/${item.target}   ·   ${text.reward}: ${formatPointValue(item.reward)} ${text.points}',
            ),
          ],
        ),
      ),
    );
  }
}
