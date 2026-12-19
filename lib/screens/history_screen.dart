import 'package:flutter/material.dart';
import '../models/night_schedule.dart';
import '../services/night_mode_bridge.dart';
import '../theme/app_theme.dart';
import '../widgets/animated_components.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  List<SleepHistoryEntry> _entries = [];
  NativeStatus? _status;
  bool _loading = true;

  static const _dayLetters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final entries = await NightModeBridge.getHistory();
    final status = await NightModeBridge.getStatus();
    if (mounted) {
      setState(() {
        _entries = entries;
        _status = status;
        _loading = false;
      });
    }
  }

  int _computeStreak() {
    var streak = 0;
    for (final e in _entries) {
      if (e.status == 'completed') {
        streak++;
      } else if (e.status == 'skipped') {
        break;
      }
    }
    return streak;
  }

  (int score, double debtHours) _computeSleepMetrics() {
    if (_entries.isEmpty) return (100, 0.0);
    final now = DateTime.now();
    final recentKeys = <String>{};
    for (int i = 0; i < 7; i++) {
      recentKeys.add(_formatDateKey(now.subtract(Duration(days: i))));
    }
    final recent = _entries.where((e) => recentKeys.contains(e.date)).toList();
    if (recent.isEmpty) return (100, 0.0);

    double totalPoints = 0;
    double debt = 0;
    for (final e in recent) {
      if (e.status == 'completed') {
        totalPoints += 100;
      } else if (e.status == 'delayed') {
        totalPoints += 70;
        debt += 0.35;
      } else if (e.status == 'skipped') {
        debt += 1.5;
      } else {
        totalPoints += 50;
      }
    }
    final score = (totalPoints / recent.length).round().clamp(0, 100);
    return (score, debt);
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'completed':
        return 'Completed';
      case 'delayed':
        return 'Delayed 10m';
      case 'skipped':
        return 'Skipped';
      default:
        return status;
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'completed':
        return AppColors.accent;
      case 'delayed':
        return AppColors.accentBlue;
      case 'skipped':
        return AppColors.textMuted;
      default:
        return AppColors.textSecondary;
    }
  }

  String _formatDateKey(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  @override
  Widget build(BuildContext context) {
    final completedCount =
        _entries.where((e) => e.status == 'completed').length;
    final streak = _computeStreak();
    final (consistencyScore, sleepDebtHours) = _computeSleepMetrics();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sleep History'),
        actions: [
          if (_entries.isNotEmpty)
            TextButton(
              onPressed: () async {
                await NightModeBridge.clearHistory();
                _load();
              },
              child: const Text(
                'Clear',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
              ),
            ),
        ],
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.accent,
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: StaggeredEntrance(
                        index: 0,
                        child: _StatCard(
                          label: 'CURRENT STREAK',
                          value: '$streak',
                          unit: streak == 1 ? 'night' : 'nights',
                          highlight: streak > 0,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: StaggeredEntrance(
                        index: 1,
                        child: _StatCard(
                          label: 'COMPLETED',
                          value: '$completedCount',
                          unit: 'total',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: StaggeredEntrance(
                        index: 2,
                        child: _StatCard(
                          label: 'CONSISTENCY',
                          value: '$consistencyScore',
                          unit: '/ 100',
                          highlight: consistencyScore >= 80,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: StaggeredEntrance(
                        index: 3,
                        child: _StatCard(
                          label: 'EST. SLEEP DEBT',
                          value: sleepDebtHours.toStringAsFixed(1),
                          unit: 'hrs (7d)',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                StaggeredEntrance(
                  index: 4,
                  child: _buildNightPickupCard(),
                ),
                const SizedBox(height: 14),
                StaggeredEntrance(
                  index: 5,
                  child: _buildWeeklyChart(),
                ),
                const SizedBox(height: 22),
                const Text(
                  'RECENT LOG',
                  style: TextStyle(
                    fontSize: 11,
                    letterSpacing: 1.4,
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(height: 10),
                if (_entries.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: const Text(
                      'No activity recorded yet.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  )
                else
                  Container(
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      children: List.generate(_entries.length, (index) {
                        final entry = _entries[index];
                        return Column(
                          children: [
                            if (index > 0)
                              const Divider(height: 1, color: AppColors.border),
                            ListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 2,
                              ),
                              title: Text(
                                entry.date,
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: AppColors.textPrimary,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                              subtitle: Text(
                                entry.pickups > 0
                                    ? '${entry.time}  •  ${entry.pickups} pickup${entry.pickups == 1 ? '' : 's'} (${entry.pickupMinutes}m)'
                                    : entry.time,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                              trailing: Text(
                                _statusLabel(entry.status),
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: _statusColor(entry.status),
                                ),
                              ),
                            ),
                          ],
                        );
                      }),
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _buildNightPickupCard() {
    final isDndNow = _status?.dndActive == true;
    final livePickups = _status?.tonightPickups ?? 0;
    final liveMins = _status?.tonightPickupMinutes ?? 0;

    int shownPickups = livePickups;
    int shownMins = liveMins;
    String subtitle;

    if (isDndNow) {
      subtitle = shownPickups == 0
          ? 'Bedtime DND active — Clean night so far'
          : 'Bedtime DND active — $shownPickups unlock${shownPickups == 1 ? '' : 's'} (${shownMins}m awake)';
    } else if (_entries.isNotEmpty) {
      shownPickups = _entries.first.pickups;
      shownMins = _entries.first.pickupMinutes;
      subtitle = shownPickups == 0
          ? 'Last night: Clean night (0 unlocks after bedtime)'
          : 'Last night: $shownPickups pickup${shownPickups == 1 ? '' : 's'} (${shownMins}m on phone)';
    } else {
      subtitle = 'Passively tracks phone unlocks during Bedtime DND';
    }

    final clean = shownPickups == 0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: clean
              ? AppColors.accent.withValues(alpha: 0.35)
              : AppColors.border,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: clean ? AppColors.accentDim : AppColors.accentBlueDim,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              clean ? Icons.nights_stay_outlined : Icons.smartphone_outlined,
              size: 19,
              color: clean ? AppColors.accent : AppColors.accentBlue,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  clean
                      ? 'Night Pickups: 0 (Clean Night)'
                      : 'Night Pickups: $shownPickups',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWeeklyChart() {
    final now = DateTime.now();
    final days = List.generate(7, (i) => now.subtract(Duration(days: 6 - i)));

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'LAST 7 DAYS',
                style: TextStyle(
                  fontSize: 11,
                  letterSpacing: 1.4,
                  color: AppColors.textMuted,
                ),
              ),
              Row(
                children: [
                  _LegendDot(color: AppColors.accent, label: 'Done'),
                  SizedBox(width: 10),
                  _LegendDot(color: AppColors.accentBlue, label: 'Delayed'),
                ],
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: days.map((dt) {
              final key = _formatDateKey(dt);
              final dayEntries = _entries.where((e) => e.date == key).toList();
              final hasCompleted =
                  dayEntries.any((e) => e.status == 'completed');
              final hasDelayed = dayEntries.any((e) => e.status == 'delayed');
              final hasSkipped = dayEntries.any((e) => e.status == 'skipped');

              double height = 14;
              Color barColor = AppColors.background;
              if (hasCompleted) {
                height = 56;
                barColor = AppColors.accent;
              } else if (hasDelayed) {
                height = 38;
                barColor = AppColors.accentBlue;
              } else if (hasSkipped) {
                height = 22;
                barColor = AppColors.textMuted;
              }

              return Column(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    width: 24,
                    height: height,
                    decoration: BoxDecoration(
                      color: barColor,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: barColor == AppColors.background
                            ? AppColors.border
                            : barColor,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _dayLetters[dt.weekday - 1],
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final String unit;
  final bool highlight;

  const _StatCard({
    required this.label,
    required this.value,
    required this.unit,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              letterSpacing: 1.4,
              color: AppColors.textMuted,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                value,
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w300,
                  color: highlight ? AppColors.accent : AppColors.textPrimary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 6),
              Text(
                unit,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
