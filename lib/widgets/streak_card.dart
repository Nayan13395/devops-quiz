import 'package:flutter/material.dart';
import '../l10n/game_localizations.dart';
import '../screens/leaderboard_screen.dart';
import '../screens/streak_screen.dart';
import '../services/point_service.dart';
import '../services/streak_service.dart';

class StreakCard extends StatefulWidget {
  const StreakCard({super.key});

  @override
  State<StreakCard> createState() => _StreakCardState();
}

class _StreakCardState extends State<StreakCard> {
  int streak = 0;
  int totalPoints = 0;

  @override
  void initState() {
    super.initState();
    loadData();
  }

  Future<void> loadData() async {
    final currentStreak = await StreakService.getCurrentStreak();
    final points = await PointService.getTotalPoints();

    if (!mounted) return;

    setState(() {
      streak = currentStreak;
      totalPoints = points;
    });
  }

  @override
  Widget build(BuildContext context) {
    final nextReward = (streak + 1) * 100;
    final text = gameL10n(context);

    return Card(
      elevation: 8,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const StreakScreen(),
                      ),
                    ),
                    child: Column(
                      children: [
                        Text(
                          '${text.streak} ›',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '$streak ${text.days}',
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Container(width: 1, height: 60, color: Colors.grey.shade300),
                Expanded(
                  child: InkWell(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const LeaderboardScreen(),
                      ),
                    ),
                    child: Column(
                      children: [
                        Text(
                          text.points,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          formatPointValue(totalPoints),
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const Divider(height: 28),
            Text(
              '${text.tomorrowsReward}: ${formatPointValue(nextReward)} ${text.points}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}
