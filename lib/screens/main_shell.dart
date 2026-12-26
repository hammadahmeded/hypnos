import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/night_mode_bridge.dart';
import '../theme/app_theme.dart';
import '../widgets/animated_components.dart';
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
  int _previousIndex = 0;

  @override
  void initState() {
    super.initState();
    NightModeBridge.isActiveProfileExams();
  }

  static List<_NavItem> _tabsFor(bool isExams) => [
        const _NavItem(
          icon: Icons.bedtime_outlined,
          activeIcon: Icons.bedtime_rounded,
          label: 'Bedtime',
        ),
        _NavItem(
          icon: isExams ? Icons.school_outlined : Icons.schedule_outlined,
          activeIcon: isExams ? Icons.school_rounded : Icons.schedule_rounded,
          label: isExams ? 'Exams' : 'Classes',
        ),
        const _NavItem(
          icon: Icons.tune_outlined,
          activeIcon: Icons.tune_rounded,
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

  void _selectTab(int index) {
    if (_currentIndex == index) return;
    HapticFeedback.selectionClick();
    setState(() {
      _previousIndex = _currentIndex;
      _currentIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: NightModeBridge.isExamsProfileNotifier,
      builder: (context, isExams, _) {
        final tabs = _tabsFor(isExams);
        final slideDir = _currentIndex >= _previousIndex ? 1.0 : -1.0;

        return PopScope(
          canPop: _currentIndex == 0,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && _currentIndex != 0) {
              _selectTab(0);
            }
          },
          child: Scaffold(
            extendBody: true,
            backgroundColor: AppColors.background,
            body: AmbientGlassBackground(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 280),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, anim) {
                  final offsetAnim = Tween<Offset>(
                    begin: Offset(0.04 * slideDir, 0),
                    end: Offset.zero,
                  ).animate(anim);
                  return FadeTransition(
                    opacity: anim,
                    child: SlideTransition(
                      position: offsetAnim,
                      child: child,
                    ),
                  );
                },
                child: KeyedSubtree(
                  key: ValueKey('$_currentIndex-$isExams'),
                  child: _screenFor(_currentIndex, isExams),
                ),
              ),
            ),
            bottomNavigationBar: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppColors.radiusPill),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.45),
                        blurRadius: 28,
                        offset: const Offset(0, 10),
                      ),
                      BoxShadow(
                        color: AppColors.accent.withValues(alpha: 0.08),
                        blurRadius: 24,
                        spreadRadius: -4,
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppColors.radiusPill),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              AppColors.glassFillLight.withValues(alpha: 0.48),
                              AppColors.glassFill.withValues(alpha: 0.36),
                            ],
                          ),
                          borderRadius:
                              BorderRadius.circular(AppColors.radiusPill),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.24),
                            width: 1.0,
                          ),
                        ),
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final itemWidth =
                                constraints.maxWidth / tabs.length;
                            return SizedBox(
                              height: 50,
                              child: Stack(
                                children: [
                                  Positioned(
                                    top: 0,
                                    left: 24,
                                    right: 24,
                                    child: IgnorePointer(
                                      child: Container(
                                        height: 1,
                                        decoration: BoxDecoration(
                                          gradient: LinearGradient(
                                            colors: [
                                              Colors.white.withValues(alpha: 0),
                                              Colors.white
                                                  .withValues(alpha: 0.28),
                                              Colors.white.withValues(alpha: 0),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  AnimatedPositioned(
                                    duration: const Duration(milliseconds: 340),
                                    curve: Curves.easeOutBack,
                                    left: _currentIndex * itemWidth + 2,
                                    top: 2,
                                    bottom: 2,
                                    width: itemWidth - 4,
                                    child: Container(
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                          colors: [
                                            AppColors.accent,
                                            AppColors.accent
                                                .withValues(alpha: 0.88),
                                          ],
                                        ),
                                        borderRadius: BorderRadius.circular(
                                          AppColors.radiusPill,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: AppColors.accent
                                                .withValues(alpha: 0.42),
                                            blurRadius: 18,
                                            offset: const Offset(0, 3),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  Row(
                                    children:
                                        List.generate(tabs.length, (index) {
                                      final item = tabs[index];
                                      final selected = _currentIndex == index;
                                      return Expanded(
                                        child: GestureDetector(
                                          behavior: HitTestBehavior.opaque,
                                          onTap: () => _selectTab(index),
                                          child: Center(
                                            child: Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                AnimatedScale(
                                                  scale: selected ? 1.12 : 0.96,
                                                  duration: const Duration(
                                                    milliseconds: 260,
                                                  ),
                                                  curve: Curves.easeOutBack,
                                                  child: Icon(
                                                    selected
                                                        ? item.activeIcon
                                                        : item.icon,
                                                    size: 19,
                                                    color: selected
                                                        ? AppColors.onAccent
                                                        : AppColors
                                                            .textSecondary,
                                                  ),
                                                ),
                                                const SizedBox(width: 7),
                                                AnimatedDefaultTextStyle(
                                                  duration: const Duration(
                                                    milliseconds: 220,
                                                  ),
                                                  style: TextStyle(
                                                    fontSize: 13,
                                                    fontWeight: selected
                                                        ? FontWeight.w700
                                                        : FontWeight.w500,
                                                    color: selected
                                                        ? AppColors.onAccent
                                                        : AppColors
                                                            .textSecondary,
                                                  ),
                                                  child: Text(item.label),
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
