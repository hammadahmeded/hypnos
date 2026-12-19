import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'models/night_schedule.dart';
import 'screens/alarm_puzzle_screen.dart';
import 'screens/main_shell.dart';
import 'services/night_mode_bridge.dart';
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
  bool _showPuzzle = false;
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
    _loadPrefs();
    _checkAlarmState();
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
        final filter = AppTheme.colorFilterFor(mode);
        return MaterialApp(
          title: 'Hypnos',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.forMode(mode),
          builder: (context, child) {
            if (child == null) return const SizedBox.shrink();
            if (filter == null) return child;
            return ColorFiltered(colorFilter: filter, child: child);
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
              : const MainShell(),
        );
      },
    );
  }
}
