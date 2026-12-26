import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../models/class_reminder.dart';
import '../models/night_schedule.dart';
import '../services/night_mode_bridge.dart';
import '../theme/app_theme.dart';
import '../widgets/animated_components.dart';
import '../widgets/open_ui_components.dart';
import '../widgets/time_picker_sheet.dart';
import 'contacts_screen.dart';
import 'history_screen.dart';
import 'permissions_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  NightSchedule _schedule = NightSchedule.defaults();
  List<WhitelistedContact> _whitelist = [];
  List<ClassReminder> _classes = [];
  List<ScheduleProfile> _profiles = [];
  String _activeProfileId = 'default';
  NativeStatus? _status;
  bool _loading = true;
  Timer? _countdownTimer;

  final _random = Random();
  late String _sarcasticName;
  late String _sarcasticMessage;

  static const _dayLabels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  static const _sarcasticNames = [
    'Night Owl',
    'Sleep Dodger',
    '3 AM Philosopher',
    'Snooze Champion',
    'Midnight Scroller',
    'Dawn Survivor',
    'Screen Addict',
    'Future Tired Person',
    'Chronic Late Sleeper',
    'Caffeine Dependent',
  ];

  static const _sarcasticMessages = [
    'Your phone has better sleep habits than you do.',
    'Put the screen down. Tomorrow does not care about your excuses.',
    'Yes, one more scroll will definitely fix your sleep schedule.',
    'Enjoy staying up now. The wake-up puzzle at dawn awaits.',
    'Bedtime is not a suggestion, yet here you are.',
    'Your future self is already annoyed at you.',
    'Silence is scheduled. Your bad decisions are not.',
    'Sleep is free, yet you treat it like a luxury subscription.',
    'Bold of you to stay awake when morning requires brain cells.',
    'DND will guard your peace. The alarm will destroy it.',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _pickRandomGreeting(initial: true);
    _loadAll();
    _countdownTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) _refreshStatus();
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _pickRandomGreeting();
      _refreshStatus();
    }
  }

  void _pickRandomGreeting({bool initial = false}) {
    String nextName =
        _sarcasticNames[_random.nextInt(_sarcasticNames.length)];
    String nextMsg =
        _sarcasticMessages[_random.nextInt(_sarcasticMessages.length)];

    if (!initial) {
      if (_sarcasticNames.length > 1 && nextName == _sarcasticName) {
        nextName = _sarcasticNames[
            (_sarcasticNames.indexOf(nextName) + 1) % _sarcasticNames.length];
      }
      if (_sarcasticMessages.length > 1 && nextMsg == _sarcasticMessage) {
        nextMsg = _sarcasticMessages[
            (_sarcasticMessages.indexOf(nextMsg) + 1) %
                _sarcasticMessages.length];
      }
    }

    if (initial) {
      _sarcasticName = nextName;
      _sarcasticMessage = nextMsg;
    } else if (mounted) {
      setState(() {
        _sarcasticName = nextName;
        _sarcasticMessage = nextMsg;
      });
    }
  }

  Future<void> _loadAll() async {
    final schedule = await NightModeBridge.loadSchedule();
    final whitelist = await NightModeBridge.loadWhitelist();
    final classes = await NightModeBridge.loadClasses();
    final profiles = await NightModeBridge.loadProfiles();
    final activeProfId = await NightModeBridge.getActiveProfileId();
    final status = await NightModeBridge.getStatus();

    await NightModeBridge.saveAndSyncSchedule(schedule);
    await NightModeBridge.saveAndSyncWhitelist(whitelist);

    if (mounted) {
      setState(() {
        _schedule = schedule;
        _whitelist = whitelist;
        _classes = classes;
        _profiles = profiles;
        _activeProfileId = activeProfId;
        _status = status;
        _loading = false;
      });
    }
  }

  Future<void> _refreshStatus() async {
    final status = await NightModeBridge.getStatus();
    final classes = await NightModeBridge.loadClasses();
    if (mounted) {
      setState(() {
        _status = status;
        _classes = classes;
      });
    }
  }

  Future<void> _updateSchedule(NightSchedule updated) async {
    setState(() => _schedule = updated);
    await NightModeBridge.saveAndSyncSchedule(updated);
    await _refreshStatus();
  }

  Future<void> _pickTime({
    required bool isBedtime,
    bool isWeekend = false,
  }) async {
    final initial = isWeekend
        ? (isBedtime
            ? TimeOfDay(
                hour: _schedule.weekendBedHour,
                minute: _schedule.weekendBedMinute,
              )
            : TimeOfDay(
                hour: _schedule.weekendWakeHour,
                minute: _schedule.weekendWakeMinute,
              ))
        : (isBedtime
            ? TimeOfDay(hour: _schedule.bedHour, minute: _schedule.bedMinute)
            : TimeOfDay(
                hour: _schedule.wakeHour,
                minute: _schedule.wakeMinute,
              ));

    final picked = await showSleekTimePicker(
      context: context,
      initialTime: initial,
      title: isBedtime ? 'Bedtime' : 'Wake-Up Time',
    );

    if (picked == null) return;
    if (isWeekend) {
      if (isBedtime) {
        await _updateSchedule(
          _schedule.copyWith(
            weekendBedHour: picked.hour,
            weekendBedMinute: picked.minute,
          ),
        );
      } else {
        await _updateSchedule(
          _schedule.copyWith(
            weekendWakeHour: picked.hour,
            weekendWakeMinute: picked.minute,
          ),
        );
      }
    } else {
      if (isBedtime) {
        await _updateSchedule(
          _schedule.copyWith(bedHour: picked.hour, bedMinute: picked.minute),
        );
      } else {
        await _updateSchedule(
          _schedule.copyWith(wakeHour: picked.hour, wakeMinute: picked.minute),
        );
      }
    }
  }

  void _toggleDay(int day) {
    final days = List<int>.from(_schedule.activeDays);
    if (days.contains(day)) {
      if (days.length == 1) return;
      days.remove(day);
    } else {
      days.add(day);
      days.sort();
    }
    _updateSchedule(_schedule.copyWith(activeDays: days));
  }

  void _toggleWeekendDay(int day) {
    final days = List<int>.from(_schedule.weekendDays);
    if (days.contains(day)) {
      if (days.length == 1) return;
      days.remove(day);
    } else {
      days.add(day);
      days.sort();
    }
    _updateSchedule(_schedule.copyWith(weekendDays: days));
  }

  String _formatDelayedTime(int millis) {
    final dt = DateTime.fromMillisecondsSinceEpoch(millis);
    return NightSchedule.formatTime(dt.hour, dt.minute);
  }

  String _formatCountdown(int targetMillis) {
    final diffMs = targetMillis - DateTime.now().millisecondsSinceEpoch;
    if (diffMs <= 0) return 'now';
    final totalMin = (diffMs / 60000).ceil();
    final h = totalMin ~/ 60;
    final m = totalMin % 60;
    if (h == 0) return '${m}m';
    if (m == 0) return '${h}h';
    return '${h}h ${m}m';
  }

  String _durationLabel() {
    final startMin = _schedule.bedHour * 60 + _schedule.bedMinute;
    final endMin = _schedule.wakeHour * 60 + _schedule.wakeMinute;
    var diff = endMin - startMin;
    if (diff <= 0) diff += 24 * 60;
    final h = diff ~/ 60;
    final m = diff % 60;
    return m == 0 ? '${h}h' : '${h}h ${m}m';
  }

  String? _nextClassTodayText() {
    final now = DateTime.now();
    if ((_status?.muteClassesUntilMillis ?? 0) > now.millisecondsSinceEpoch) {
      return null;
    }
    final nowMin = now.hour * 60 + now.minute;
    final todayIso = now.weekday;
    ClassReminder? next;
    int? bestDiff;

    for (final c in _classes) {
      if (!c.enabled || !c.days.contains(todayIso)) continue;
      final cMin = c.hour * 60 + c.minute;
      final diff = cMin - nowMin;
      if (diff > 0 && (bestDiff == null || diff < bestDiff)) {
        bestDiff = diff;
        next = c;
      }
    }
    if (next == null || bestDiff == null) return null;
    final h = bestDiff ~/ 60;
    final m = bestDiff % 60;
    final inStr = h == 0 ? '${m}m' : (m == 0 ? '${h}h' : '${h}h ${m}m');
    final name = next.title.isEmpty ? 'Class' : next.title;
    return '$name in Room ${next.room}  |  in $inStr';
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: AppColors.accent,
          ),
        ),
      );
    }

    final status = _status;
    final missingPerms = status != null &&
        (!status.hasDndPermission ||
            !status.canExactAlarm ||
            !status.ignoringBatteryOptimizations);
    final nowMillis = DateTime.now().millisecondsSinceEpoch;
    final isDelayed = status != null && status.delayedUntilMillis > nowMillis;
    final isSkipped = status != null && status.skipUntilMillis > nowMillis;
    final nextClassText = _nextClassTodayText();

    String statusSubtitle;
    if (!_schedule.enabled) {
      statusSubtitle = 'Paused';
    } else if (status?.dndActive == true && (status?.nextWakeMillis ?? 0) > 0) {
      statusSubtitle =
          'DND active  |  Alarm in ${_formatCountdown(status!.nextWakeMillis)}';
    } else if ((status?.nextBedtimeMillis ?? 0) > 0) {
      statusSubtitle =
          'Bedtime in ${_formatCountdown(status!.nextBedtimeMillis)}';
    } else {
      statusSubtitle = 'Active  |  ${_durationLabel()}';
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Row(
          children: [
            const Text('Hypnos'),
            const SizedBox(width: 10),
            TactilePress(
              onTap: _openProfileSwitcher,
              child: FrostedGlass(
                borderRadius: AppColors.radiusPill,
                padding:
                    const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                borderColor: AppColors.accentBlue.withValues(alpha: 0.4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _activeProfileName(),
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.accentBlue,
                      ),
                    ),
                    const SizedBox(width: 3),
                    const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 14,
                      color: AppColors.accentBlue,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: Icon(
              _schedule.themeMode == 'bevelDaylight'
                  ? Icons.dark_mode_outlined
                  : Icons.light_mode_outlined,
              size: 20,
              color: AppColors.textSecondary,
            ),
            tooltip: _schedule.themeMode == 'bevelDaylight'
                ? 'Switch to Dark Mode'
                : 'Switch to Bevel Daylight (Light Mode)',
            onPressed: () {
              final nextMode = _schedule.themeMode == 'bevelDaylight'
                  ? 'obsidianLime'
                  : 'bevelDaylight';
              _updateSchedule(_schedule.copyWith(themeMode: nextMode));
            },
          ),
          IconButton(
            icon: const Icon(
              Icons.history,
              size: 20,
              color: AppColors.textSecondary,
            ),
            tooltip: 'Sleep history',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const HistoryScreen()),
              );
            },
          ),
          IconButton(
            icon: const Icon(
              Icons.shield_outlined,
              size: 20,
              color: AppColors.textSecondary,
            ),
            tooltip: 'Permissions and diagnostics',
            onPressed: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const PermissionsScreen()),
              );
              _refreshStatus();
            },
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 114),
        children: [
          StaggeredEntrance(
            index: 0,
            child: _buildGreetingHeader(),
          ),
          if (nextClassText != null) ...[
            const SizedBox(height: 10),
            StaggeredEntrance(
              index: 0,
              child: FrostedGlass(
                borderRadius: AppColors.radiusPill,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                tintColor: AppColors.accentBlueDim.withValues(alpha: 0.7),
                borderColor: AppColors.accentBlue.withValues(alpha: 0.45),
                child: Row(
                  children: [
                    const PulseDot(color: AppColors.accentBlue, size: 7),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        nextClassText,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.accentBlue,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          StaggeredEntrance(
            index: 1,
            child: Builder(
              builder: (_) {
                final sleepMins = ((_schedule.wakeHour * 60 +
                            _schedule.wakeMinute) -
                        (_schedule.bedHour * 60 + _schedule.bedMinute) +
                        1440) %
                    1440;
                final todayWd = DateTime.now().weekday;
                final todayClasses = _classes
                    .where((c) => c.enabled && c.days.contains(todayWd))
                    .length;
                return BevelReadinessRow(
                  sleepProgress: (sleepMins / 480.0).clamp(0.1, 1.0),
                  sleepValue: _durationLabel(),
                  guardianProgress: status?.dndActive == true
                      ? 1.0
                      : (_schedule.enabled
                          ? (_schedule.activeDays.length / 7.0).clamp(0.15, 1.0)
                          : 0.0),
                  guardianValue: status?.dndActive == true
                      ? 'LIVE'
                      : (_schedule.enabled
                          ? '${_schedule.activeDays.length}/7 d'
                          : 'Off'),
                  loadProgress: todayClasses == 0
                      ? 0.15
                      : (todayClasses / 6.0).clamp(0.2, 1.0),
                  loadValue: todayClasses == 0 ? 'Free' : '$todayClasses cls',
                  onSleepTap: () => _pickTime(isBedtime: true),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          StaggeredEntrance(
            index: 1,
            child: LumySkyRhythmBanner(
              bedHour: _schedule.bedHour,
              bedMinute: _schedule.bedMinute,
              wakeHour: _schedule.wakeHour,
              wakeMinute: _schedule.wakeMinute,
              dndActive: status?.dndActive == true,
              onTap: () => _pickTime(isBedtime: true),
            ),
          ),
          const SizedBox(height: 12),
          StaggeredEntrance(
            index: 1,
            child: _buildPowerNapCard(),
          ),
          const SizedBox(height: 12),
          if (missingPerms) ...[
            StaggeredEntrance(
              index: 1,
              child: _BannerCard(
                message: 'Permissions or battery settings need setup.',
                actionLabel: 'Setup',
                isWarning: true,
                onAction: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const PermissionsScreen(),
                    ),
                  );
                  _refreshStatus();
                },
              ),
            ),
            const SizedBox(height: 10),
          ],
          if (status?.dndActive == true) ...[
            StaggeredEntrance(
              index: 1,
              child: _BannerCard(
                message: 'Do Not Disturb is active.',
                actionLabel: 'Turn off',
                isWarning: false,
                onAction: () async {
                  await NightModeBridge.disableDndNow();
                  _refreshStatus();
                },
              ),
            ),
            const SizedBox(height: 10),
          ] else if (isSkipped) ...[
            StaggeredEntrance(
              index: 1,
              child: _BannerCard(
                message: 'Skipped for tonight.',
                actionLabel: 'Restore',
                isWarning: false,
                onAction: () async {
                  await _updateSchedule(_schedule);
                },
              ),
            ),
            const SizedBox(height: 10),
          ] else if (isDelayed) ...[
            StaggeredEntrance(
              index: 1,
              child: _BannerCard(
                message:
                    'Delayed tonight until ${_formatDelayedTime(status.delayedUntilMillis)}.',
                actionLabel: 'Reset',
                isWarning: false,
                onAction: () async {
                  await _updateSchedule(_schedule);
                },
              ),
            ),
            const SizedBox(height: 10),
          ],
          StaggeredEntrance(
            index: 2,
            child: _buildCompactSummaryCard(
              statusSubtitle,
              status?.dndActive == true,
            ),
          ),
          const SizedBox(height: 12),
          StaggeredEntrance(
            index: 3,
            child: _buildDaysAndWeekendCard(),
          ),
          const SizedBox(height: 12),
          StaggeredEntrance(
            index: 4,
            child: _buildQuickTilesRow(),
          ),
        ],
      ),
    );
  }

  String _activeProfileName() {
    for (final p in _profiles) {
      if (p.id == _activeProfileId) return p.name;
    }
    return 'Regular Semester';
  }

  Future<void> _openProfileSwitcher() async {
    final presets = [
      'Regular Semester',
      'Ramadan Timings',
      'Summer Term',
      'Finals / Exams',
    ];
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius:
            BorderRadius.vertical(top: Radius.circular(AppColors.radiusSheet)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Schedule Profiles',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Switch between saved timetables & bedtime schedules in one tap.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 14),
                ..._profiles.map((p) {
                  final active = p.id == _activeProfileId;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: TactilePress(
                      onTap: () async {
                        if (!active) {
                          await NightModeBridge.switchProfile(p.id);
                          await _loadAll();
                        }
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 13,
                        ),
                        decoration: BoxDecoration(
                          color: active
                              ? AppColors.accentBlueDim
                              : AppColors.surfaceElevated.withValues(alpha: 0.72),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: active
                                ? AppColors.accentBlue.withValues(alpha: 0.85)
                                : AppColors.glassBorderSoft,
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    p.name,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: active
                                          ? AppColors.accentBlue
                                          : AppColors.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${p.classes.length} classes  •  Bedtime ${NightSchedule.formatTime(p.schedule.bedHour, p.schedule.bedMinute)}',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (active)
                              const Icon(
                                Icons.check_circle,
                                size: 18,
                                color: AppColors.accentBlue,
                              )
                            else if (_profiles.length > 1)
                              IconButton(
                                icon: const Icon(
                                  Icons.delete_outline,
                                  size: 18,
                                  color: AppColors.danger,
                                ),
                                onPressed: () async {
                                  await NightModeBridge.deleteProfile(p.id);
                                  final reloaded =
                                      await NightModeBridge.loadProfiles();
                                  final activeId =
                                      await NightModeBridge.getActiveProfileId();
                                  if (mounted) {
                                    setState(() {
                                      _profiles = reloaded;
                                      _activeProfileId = activeId;
                                    });
                                  }
                                  setSheetState(() {});
                                },
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 8),
                const Text(
                  'QUICK ADD PRESET',
                  style: TextStyle(
                    fontSize: 10.5,
                    letterSpacing: 1.3,
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ...presets
                        .where((name) => !_profiles
                            .any((p) => p.name.toLowerCase() == name.toLowerCase()))
                        .map(
                          (preset) => GestureDetector(
                            onTap: () async {
                              final created = await NightModeBridge.createProfile(
                                preset,
                                cloneCurrent: false,
                              );
                              await NightModeBridge.switchProfile(created.id);
                              await _loadAll();
                              if (ctx.mounted) Navigator.pop(ctx);
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.background,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Text(
                                '+ $preset',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                          ),
                        ),
                    GestureDetector(
                      onTap: () async {
                        final ctrl = TextEditingController();
                        final customName = await showDialog<String>(
                          context: ctx,
                          builder: (dCtx) => AlertDialog(
                            backgroundColor: AppColors.surface,
                            title: const Text(
                              'New Profile',
                              style: TextStyle(
                                fontSize: 16,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            content: TextField(
                              controller: ctrl,
                              autofocus: true,
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                              ),
                              decoration: const InputDecoration(
                                hintText: 'e.g. Spring 2027',
                                hintStyle:
                                    TextStyle(color: AppColors.textMuted),
                              ),
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(dCtx),
                                child: const Text(
                                  'Cancel',
                                  style: TextStyle(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: () =>
                                    Navigator.pop(dCtx, ctrl.text.trim()),
                                child: const Text(
                                  'Create',
                                  style: TextStyle(color: AppColors.accent),
                                ),
                              ),
                            ],
                          ),
                        );
                        ctrl.dispose();
                        if (customName != null && customName.isNotEmpty) {
                          final created = await NightModeBridge.createProfile(
                            customName,
                            cloneCurrent: false,
                          );
                          await NightModeBridge.switchProfile(created.id);
                          await _loadAll();
                          if (ctx.mounted) Navigator.pop(ctx);
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.accent,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          '+ Custom',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.onAccent,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _startSmartPowerNap(int requestedMinutes) async {
    final now = DateTime.now();
    final todayKey = ClassReminder.dateKey(now);
    final nowMin = now.hour * 60 + now.minute;

    // Timetable-aware cap: wake at least 15 mins before next class today
    final nextClasses = _classes
        .where((c) =>
            c.enabled &&
            !c.isCancelledOn(todayKey) &&
            c.occursOnDate(now) &&
            c.effectiveStartMinutes(todayKey) > nowMin)
        .toList()
      ..sort((a, b) => a
          .effectiveStartMinutes(todayKey)
          .compareTo(b.effectiveStartMinutes(todayKey)));

    int finalMinutes = requestedMinutes;
    String? capNotice;
    if (nextClasses.isNotEmpty) {
      final next = nextClasses.first;
      final available = next.effectiveStartMinutes(todayKey) - nowMin - 15;
      final nextStartStr = NightSchedule.formatTime(
        next.effectiveHour(todayKey),
        next.effectiveMinute(todayKey),
      );
      if (available <= 5) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                '${next.title} starts too soon ($nextStartStr in ${next.effectiveRoom(todayKey)}) for a nap.',
              ),
              backgroundColor: AppColors.surface,
            ),
          );
        }
        return;
      }
      if (available < requestedMinutes) {
        finalMinutes = available;
        capNotice =
            'Capped to ${finalMinutes}m so you wake 15m before ${next.title} ($nextStartStr).';
      }
    }

    await NightModeBridge.startPowerNap(finalMinutes);
    await _refreshStatus();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            capNotice ?? 'Power-Nap started for ${finalMinutes}m with DND.',
          ),
          backgroundColor: AppColors.surface,
        ),
      );
    }
  }

  Widget _buildPowerNapCard() {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final napEnd = _status?.napEndMillis ?? 0;
    final napActive = napEnd > nowMs;

    if (napActive) {
      final minsLeft = ((napEnd - nowMs) / 60000).ceil().clamp(1, 240);
      return FrostedGlass(
        borderRadius: AppColors.radiusCard,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        tintColor: AppColors.accentBlueDim.withValues(alpha: 0.72),
        borderColor: AppColors.accentBlue.withValues(alpha: 0.55),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: AppColors.accentBlue.withValues(alpha: 0.18),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.bolt_rounded,
                size: 19,
                color: AppColors.accentBlue,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Power-Nap Active',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  Text(
                    'DND enabled  •  Alarm in ${minsLeft}m',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            TactilePress(
              onTap: () async {
                await NightModeBridge.cancelPowerNap();
                await _refreshStatus();
              },
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                decoration: BoxDecoration(
                  color: AppColors.danger.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(AppColors.radiusPill),
                  border: Border.all(
                    color: AppColors.danger.withValues(alpha: 0.45),
                  ),
                ),
                child: const Text(
                  'Cancel',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.danger,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return FrostedGlass(
      borderRadius: AppColors.radiusCard,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.bolt_rounded,
                size: 16,
                color: AppColors.accent,
              ),
              SizedBox(width: 6),
              Text(
                'SMART POWER-NAP',
                style: TextStyle(
                  fontSize: 11,
                  letterSpacing: 1.3,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textMuted,
                ),
              ),
              Spacer(),
              Text(
                'Timetable-aware',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: AppColors.accentBlue,
                ),
              ),
            ],
          ),
          const SizedBox(height: 11),
          Row(
            children: [
              for (final preset in const [
                (20, '20m NASA'),
                (45, '45m Recharge'),
                (90, '90m Cycle'),
              ])
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(right: preset.$1 == 90 ? 0 : 8),
                    child: TactilePress(
                      onTap: () => _startSmartPowerNap(preset.$1),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppColors.surfaceElevated.withValues(alpha: 0.72),
                          borderRadius:
                              BorderRadius.circular(AppColors.radiusPill),
                          border: Border.all(color: AppColors.glassBorderSoft),
                        ),
                        child: Text(
                          preset.$2,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildGreetingHeader() {
    return TactilePress(
      onTap: () => _pickRandomGreeting(),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 280),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, anim) {
            return FadeTransition(
              opacity: anim,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.12),
                  end: Offset.zero,
                ).animate(anim),
                child: child,
              ),
            );
          },
          child: Column(
            key: ValueKey('$_sarcasticName|$_sarcasticMessage'),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Text(
                    'Hello, ',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w300,
                      letterSpacing: -0.4,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      _sarcasticName,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.4,
                        color: AppColors.accent,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                _sarcasticMessage,
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.35,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCompactSummaryCard(String subtitle, bool dndActive) {
    final active = _schedule.enabled || dndActive;
    final tagLabel = dndActive ? 'LIVE' : (_schedule.enabled ? 'ARMED' : 'OFF');

    return AmbientGlowCard(
      active: active,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                PulseDot(color: AppColors.accent, active: active),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                  decoration: BoxDecoration(
                    color: active
                        ? AppColors.accentDim
                        : AppColors.surfaceElevated.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(AppColors.radiusPill),
                    border: Border.all(
                      color: active
                          ? AppColors.accent.withValues(alpha: 0.4)
                          : AppColors.glassBorderSoft,
                    ),
                  ),
                  child: Text(
                    tagLabel,
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.1,
                      color: active ? AppColors.accent : AppColors.textMuted,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      key: ValueKey(subtitle),
                      child: Text(
                        subtitle,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textPrimary,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                ),
                Switch(
                  value: _schedule.enabled,
                  onChanged: (val) =>
                      _updateSchedule(_schedule.copyWith(enabled: val)),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                SleepDial(
                  bedHour: _schedule.bedHour,
                  bedMinute: _schedule.bedMinute,
                  wakeHour: _schedule.wakeHour,
                  wakeMinute: _schedule.wakeMinute,
                  enabled: _schedule.enabled,
                  centerLabel: _durationLabel(),
                  size: 102,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    children: [
                      _CompactTimeSlot(
                        label: 'BEDTIME',
                        time: NightSchedule.formatTime(
                          _schedule.bedHour,
                          _schedule.bedMinute,
                        ),
                        dotColor: AppColors.accentBlue,
                        onTap: () => _pickTime(isBedtime: true),
                      ),
                      const SizedBox(height: 8),
                      _CompactTimeSlot(
                        label: 'WAKE UP',
                        time: NightSchedule.formatTime(
                          _schedule.wakeHour,
                          _schedule.wakeMinute,
                        ),
                        dotColor: AppColors.accent,
                        onTap: () => _pickTime(isBedtime: false),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SleepWindowBar(
              bedHour: _schedule.bedHour,
              bedMinute: _schedule.bedMinute,
              wakeHour: _schedule.wakeHour,
              wakeMinute: _schedule.wakeMinute,
              enabled: _schedule.enabled,
            ),
            if (!dndActive) ...[
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: ShimmerGlowButton(
                      height: 44,
                      onTap: () async {
                        await NightModeBridge.startBedtimeNow();
                        _refreshStatus();
                      },
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.bedtime_rounded,
                            size: 16,
                            color: AppColors.onAccent,
                          ),
                          SizedBox(width: 7),
                          Text(
                            'Start Bedtime Now',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.onAccent,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_schedule.enabled) ...[
                    const SizedBox(width: 10),
                    TactilePress(
                      onTap: () async {
                        await NightModeBridge.skipTonight();
                        _refreshStatus();
                      },
                      child: Container(
                        height: 44,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppColors.surfaceElevated.withValues(alpha: 0.75),
                          borderRadius:
                              BorderRadius.circular(AppColors.radiusPill),
                          border: Border.all(color: AppColors.glassBorderSoft),
                        ),
                        child: const Text(
                          'Skip Tonight',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildDaysAndWeekendCard() {
    return AnimatedSize(
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: FrostedGlass(
        borderRadius: AppColors.radiusCard,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'ACTIVE DAYS',
                  style: TextStyle(
                    fontSize: 11,
                    letterSpacing: 1.4,
                    color: AppColors.textMuted,
                  ),
                ),
                Row(
                  children: [
                    _PresetLink(
                      label: 'Weekdays',
                      onTap: () => _updateSchedule(
                        _schedule.copyWith(activeDays: [1, 2, 3, 4, 5]),
                      ),
                    ),
                    const SizedBox(width: 14),
                    _PresetLink(
                      label: 'All',
                      onTap: () => _updateSchedule(
                        _schedule.copyWith(activeDays: [1, 2, 3, 4, 5, 6, 7]),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: List.generate(7, (index) {
                final day = index + 1;
                final selected = _schedule.activeDays.contains(day);
                return _DayPill(
                  label: _dayLabels[index],
                  selected: selected,
                  onTap: () => _toggleDay(day),
                );
              }),
            ),
            const SizedBox(height: 14),
            const Divider(height: 1, color: AppColors.border),
            const SizedBox(height: 10),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Weekend Override',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                Switch(
                  value: _schedule.weekendEnabled,
                  onChanged: (v) =>
                      _updateSchedule(_schedule.copyWith(weekendEnabled: v)),
                ),
              ],
            ),
            if (_schedule.weekendEnabled) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _MiniTimeButton(
                      label: 'BEDTIME',
                      time: NightSchedule.formatTime(
                        _schedule.weekendBedHour,
                        _schedule.weekendBedMinute,
                      ),
                      onTap: () => _pickTime(isBedtime: true, isWeekend: true),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _MiniTimeButton(
                      label: 'WAKE UP',
                      time: NightSchedule.formatTime(
                        _schedule.weekendWakeHour,
                        _schedule.weekendWakeMinute,
                      ),
                      onTap: () => _pickTime(isBedtime: false, isWeekend: true),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(7, (index) {
                  final day = index + 1;
                  final selected = _schedule.weekendDays.contains(day);
                  return _DayPill(
                    label: _dayLabels[index],
                    selected: selected,
                    onTap: () => _toggleWeekendDay(day),
                  );
                }),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildQuickTilesRow() {
    final count = _whitelist.length;
    final contactsValue = count == 0 ? 'None' : '$count allowed';
    final puzzleValue =
        '${_schedule.puzzleType.name} / ${_schedule.puzzleDifficulty.name}';

    return Row(
      children: [
        Expanded(
          child: TactilePress(
            onTap: () async {
              final updated =
                  await Navigator.of(context).push<List<WhitelistedContact>>(
                MaterialPageRoute(
                  builder: (_) => ContactsScreen(initialContacts: _whitelist),
                ),
              );
              if (updated != null && mounted) {
                setState(() => _whitelist = updated);
              }
            },
            child: FrostedGlass(
              borderRadius: AppColors.radiusCard,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(
                        Icons.shield_outlined,
                        size: 14,
                        color: AppColors.accentBlue,
                      ),
                      SizedBox(width: 6),
                      Text(
                        'DND CONTACTS',
                        style: TextStyle(
                          fontSize: 10,
                          letterSpacing: 1.3,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    contactsValue,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color:
                          count > 0 ? AppColors.accent : AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: TactilePress(
            onTap: () async {
              final updated = await Navigator.of(context).push<NightSchedule>(
                MaterialPageRoute(
                  builder: (_) => SettingsScreen(initialSchedule: _schedule),
                ),
              );
              if (updated != null && mounted) {
                setState(() => _schedule = updated);
              }
            },
            child: FrostedGlass(
              borderRadius: AppColors.radiusCard,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(
                        Icons.extension_outlined,
                        size: 14,
                        color: AppColors.accent,
                      ),
                      SizedBox(width: 6),
                      Text(
                        'PUZZLE MODE',
                        style: TextStyle(
                          fontSize: 10,
                          letterSpacing: 1.3,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    puzzleValue,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _CompactTimeSlot extends StatelessWidget {
  final String label;
  final String time;
  final Color dotColor;
  final VoidCallback onTap;

  const _CompactTimeSlot({
    required this.label,
    required this.time,
    required this.dotColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return TactilePress(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: AppColors.surfaceElevated.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.glassBorderSoft),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: dotColor,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: dotColor.withValues(alpha: 0.6),
                        blurRadius: 6,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.2,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
            Text(
              time,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w500,
                letterSpacing: -0.5,
                color: AppColors.textPrimary,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DayPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _DayPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return TactilePress(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutBack,
        width: 38,
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected
              ? AppColors.accent
              : AppColors.surfaceElevated.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(AppColors.radiusPill),
          border: Border.all(
            color: selected ? AppColors.accent : AppColors.glassBorderSoft,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: AppColors.accent.withValues(alpha: 0.38),
                    blurRadius: 12,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: selected ? AppColors.onAccent : AppColors.textMuted,
          ),
        ),
      ),
    );
  }
}

class _MiniTimeButton extends StatelessWidget {
  final String label;
  final String time;
  final VoidCallback onTap;

  const _MiniTimeButton({
    required this.label,
    required this.time,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return TactilePress(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.surfaceElevated.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(AppColors.radiusPill),
          border: Border.all(color: AppColors.glassBorderSoft),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 10,
                letterSpacing: 1.2,
                color: AppColors.textMuted,
              ),
            ),
            Text(
              time,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w400,
                color: AppColors.textPrimary,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BannerCard extends StatelessWidget {
  final String message;
  final String actionLabel;
  final bool isWarning;
  final VoidCallback onAction;

  const _BannerCard({
    required this.message,
    required this.actionLabel,
    required this.isWarning,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return FrostedGlass(
      borderRadius: 20,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      borderColor: isWarning
          ? AppColors.danger.withValues(alpha: 0.65)
          : AppColors.accent.withValues(alpha: 0.65),
      child: Row(
        children: [
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          const SizedBox(width: 12),
          TactilePress(
            onTap: onAction,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                color: isWarning ? AppColors.danger : AppColors.accent,
                borderRadius: BorderRadius.circular(AppColors.radiusPill),
              ),
              child: Text(
                actionLabel,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.onAccent,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PresetLink extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _PresetLink({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: AppColors.accent,
        ),
      ),
    );
  }
}
