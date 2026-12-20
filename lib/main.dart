import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'models/night_schedule.dart';
import 'screens/alarm_puzzle_screen.dart';
import 'screens/main_shell.dart';
import 'screens/onboarding_screen.dart';
import 'services/night_mode_bridge.dart';
import 'services/timetable_diff_service.dart';
import 'services/timetable_ocr_service.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    AppTheme.overlayStyleFor(AppThemeMode.obsidianLime),
  );
  runApp(const NightModeApp());
}

class NightModeApp extends StatefulWidget {
  const NightModeApp({super.key});

  @override
  State<NightModeApp> createState() => _NightModeAppState();
}

class _NightModeAppState extends State<NightModeApp> with WidgetsBindingObserver {
  final GlobalKey<NavigatorState> _navKey = GlobalKey<NavigatorState>();
  bool _showPuzzle = false;
  bool _showOnboarding = false;
  bool _checkedOnboarding = false;
  bool _handlingShare = false;
  PuzzleDifficulty _puzzleDifficulty = PuzzleDifficulty.medium;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    NightModeBridge.setOpenPuzzleHandler(() async {
      await _loadPrefs();
      if (mounted) {
        setState(() => _showPuzzle = true);
      }
    });
    NightModeBridge.setSharedImportHandler((path) {
      _handleSharedImport(path);
    });
    _initApp();
  }

  Future<void> _initApp() async {
    await _loadPrefs();
    await NightModeBridge.cleanupExpiredExamsIfFinished();
    await NightModeBridge.checkAndApplyExamAutoSwitch();
    final onboarded = await NightModeBridge.hasCompletedOnboarding();
    if (mounted) {
      setState(() {
        _showOnboarding = !onboarded;
        _checkedOnboarding = true;
      });
    }
    await _checkAlarmState();
    final pendingShare = await NightModeBridge.consumePendingSharedImport();
    if (pendingShare != null && pendingShare.isNotEmpty) {
      _handleSharedImport(pendingShare);
    }
  }

  Future<void> _handleSharedImport(String imagePath) async {
    if (_handlingShare) return;
    _handlingShare = true;
    try {
      final result = await TimetableOcrService.scanImage(imagePath);
      final ctx = _navKey.currentContext;
      if (ctx == null || !ctx.mounted) return;

      if (result.detectedExamSheet && result.detectedExams.isNotEmpty) {
        final examsProf =
            await NightModeBridge.addExamsToExamsProfile(result.detectedExams);
        if (!ctx.mounted) return;
        await showDialog<void>(
          context: ctx,
          builder: (dCtx) => AlertDialog(
            backgroundColor: AppColors.surface,
            title: const Text(
              'Shared Admit Card Imported',
              style: TextStyle(fontSize: 16, color: AppColors.textPrimary),
            ),
            content: Text(
              'Extracted ${result.detectedExams.length} exam${result.detectedExams.length == 1 ? '' : 's'} (Title, Date, Time, Room, Seat No) from the shared file and added them to "${examsProf.name}".',
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dCtx),
                child: const Text(
                  'Done',
                  style: TextStyle(color: AppColors.accent),
                ),
              ),
            ],
          ),
        );
        return;
      }

      if (result.classes.isNotEmpty) {
        final existing = await NightModeBridge.loadClasses();
        final diff = TimetableDiffService.computeDiff(
          existing: existing,
          scanned: result.classes,
        );
        if (!ctx.mounted) return;
        final confirm = await showDialog<bool>(
          context: ctx,
          builder: (dCtx) => AlertDialog(
            backgroundColor: AppColors.surface,
            title: const Text(
              'Shared Timetable Detected',
              style: TextStyle(fontSize: 16, color: AppColors.textPrimary),
            ),
            content: Text(
              existing.isEmpty
                  ? 'Found ${result.classes.length} classes in the shared file. Add them to your Classes schedule?'
                  : 'Found ${diff.moved.length} moved, ${diff.added.length} new, and ${diff.removed.length} removed classes compared to your current timetable. Apply these updates?',
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dCtx, false),
                child: const Text(
                  'Cancel',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ),
              TextButton(
                onPressed: () => Navigator.pop(dCtx, true),
                child: const Text(
                  'Import',
                  style: TextStyle(color: AppColors.accent),
                ),
              ),
            ],
          ),
        );
        if (confirm == true) {
          final updated = existing.isEmpty
              ? result.classes
              : TimetableDiffService.applyDiff(
                  existing: existing,
                  diff: diff,
                  acceptedMoveIds: diff.moved.map((m) => m.oldItem.id).toSet(),
                  acceptedAddIds: diff.added.map((a) => a.id).toSet(),
                  acceptedRemoveIds: diff.removed.map((r) => r.id).toSet(),
                );
          await NightModeBridge.saveAndSyncClasses(updated);
        }
      }
    } catch (_) {
    } finally {
      _handlingShare = false;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkAlarmState();
      NightModeBridge.cleanupExpiredExamsIfFinished();
      NightModeBridge.checkAndApplyExamAutoSwitch();
    }
  }

  Future<void> _loadPrefs() async {
    final sched = await NightModeBridge.loadSchedule();
    if (mounted) {
      setState(() {
        _puzzleDifficulty = sched.puzzleDifficulty;
      });
    }
  }

  Future<void> _checkAlarmState() async {
    final status = await NightModeBridge.getStatus();
    if (status.openPuzzle || status.alarmRinging) {
      await _loadPrefs();
      if (mounted) {
        setState(() => _showPuzzle = true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppThemeMode>(
      valueListenable: AppTheme.modeNotifier,
      builder: (context, mode, _) {
        return ValueListenableBuilder<AppAccentTheme>(
          valueListenable: AppTheme.accentNotifier,
          builder: (context, accent, _) {
            final modeFilter = AppTheme.colorFilterFor(mode);
            final accentFilter = AppTheme.accentColorFilterFor(accent);
            return MaterialApp(
              navigatorKey: _navKey,
              title: 'Hypnos',
              debugShowCheckedModeBanner: false,
              theme: AppTheme.forMode(mode),
              builder: (context, child) {
                if (child == null) return const SizedBox.shrink();
                Widget out = child;
                if (accentFilter != null) {
                  out = ColorFiltered(colorFilter: accentFilter, child: out);
                }
                if (modeFilter != null) {
                  out = ColorFiltered(colorFilter: modeFilter, child: out);
                }
                return out;
              },
              home: _showPuzzle
                  ? AlarmPuzzleScreen(
                      puzzleType: PuzzleType.math,
                      difficulty: _puzzleDifficulty,
                      onSolved: () {
                        if (mounted) {
                          setState(() => _showPuzzle = false);
                        }
                      },
                    )
                  : (!_checkedOnboarding
                      ? const Scaffold(
                          backgroundColor: AppColors.background,
                          body: Center(
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.accent,
                            ),
                          ),
                        )
                      : (_showOnboarding
                          ? OnboardingScreen(
                              onFinished: () {
                                if (mounted) {
                                  setState(() => _showOnboarding = false);
                                }
                              },
                            )
                          : const MainShell())),
            );
          },
        );
      },
    );
  }
}
