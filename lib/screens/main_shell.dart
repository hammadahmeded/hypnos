import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/night_mode_bridge.dart';
import '../theme/app_theme.dart';
import 'classes_screen.dart';
import 'exams_hub_screen.dart';
import 'home_screen.dart';
import 'settings_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    NightModeBridge.isActiveProfileExams();
  }

  static List<_NavItem> _tabsFor(bool isExams) => [
        const _NavItem(
          icon: Icons.bedtime_outlined,
          activeIcon: Icons.bedtime,
          label: 'Bedtime',
        ),
        _NavItem(
          icon: isExams ? Icons.school_outlined : Icons.schedule_outlined,
          activeIcon: isExams ? Icons.school : Icons.schedule,
          label: isExams ? 'Exams' : 'Classes',
        ),
        const _NavItem(
          icon: Icons.tune_outlined,
          activeIcon: Icons.tune,
          label: 'Settings',
        ),
      ];

  Widget _screenFor(int index, bool isExams) {
    switch (index) {
      case 0:
        return const HomeScreen();
      case 1:
        return isExams
            ? const ExamsHubScreen(isTab: true)
            : const ClassesScreen();
      default:
        return const SettingsScreen(isTab: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: NightModeBridge.isExamsProfileNotifier,
      builder: (context, isExams, _) {
        final tabs = _tabsFor(isExams);
        return PopScope(
          canPop: _currentIndex == 0,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && _currentIndex != 0) {
              HapticFeedback.selectionClick();
              setState(() => _currentIndex = 0);
            }
          },
          child: Scaffold(
            body: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, anim) {
                return FadeTransition(opacity: anim, child: child);
              },
              child: KeyedSubtree(
                key: ValueKey('$_currentIndex-$isExams'),
                child: _screenFor(_currentIndex, isExams),
              ),
            ),
            bottomNavigationBar: Container(
              decoration: const BoxDecoration(
                color: AppColors.surface,
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final itemWidth = constraints.maxWidth / tabs.length;
                      return SizedBox(
                        height: 42,
                        child: Stack(
                          children: [
                            AnimatedPositioned(
                              duration: const Duration(milliseconds: 240),
                              curve: Curves.easeOutCubic,
                              left: _currentIndex * itemWidth + 4,
                              top: 0,
                              bottom: 0,
                              width: itemWidth - 8,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: AppColors.accent,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                            Row(
                              children: List.generate(tabs.length, (index) {
                                final item = tabs[index];
                                final selected = _currentIndex == index;
                                return Expanded(
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () {
                                      if (_currentIndex != index) {
                                        HapticFeedback.selectionClick();
                                        setState(() => _currentIndex = index);
                                      }
                                    },
                                    child: Center(
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Icon(
                                            selected
                                                ? item.activeIcon
                                                : item.icon,
                                            size: 18,
                                            color: selected
                                                ? AppColors.onAccent
                                                : AppColors.textSecondary,
                                          ),
                                          const SizedBox(width: 7),
                                          Text(
                                            item.label,
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: selected
                                                  ? FontWeight.w600
                                                  : FontWeight.w500,
                                              color: selected
                                                  ? AppColors.onAccent
                                                  : AppColors.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              }),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _NavItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;

  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
  });
}
