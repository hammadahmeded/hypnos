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

class _MainShellState extends State<MainShell>
    with SingleTickerProviderStateMixin {
  int _currentIndex = 0;
  double _slideDir = 1.0;

  // Lazy-initialized tab cache: each tab is built once on first visit and kept
  // warm in memory (with TickerMode disabled when offstage) so switching tabs
  // is O(1) instant with zero disk reads, zero JSON re-parsing, and zero jank.
  final Set<int> _visitedTabs = {0};
  late final AnimationController _switchCtrl;
  late final Animation<double> _fadeAnim;
  late final Animation<double> _slideAnim;

  @override
  void initState() {
    super.initState();
    NightModeBridge.isActiveProfileExams();
    _switchCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 190),
      value: 1.0,
    );
    _fadeAnim = CurvedAnimation(
      parent: _switchCtrl,
      curve: Curves.easeOutCubic,
    );
    _slideAnim = CurvedAnimation(
      parent: _switchCtrl,
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _switchCtrl.dispose();
    super.dispose();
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

  Widget _buildTabContent(int index, bool isExams) {
    switch (index) {
      case 0:
        return const HomeScreen();
      case 1:
        return isExams
            ? const ExamsHubScreen(
                key: ValueKey('exams-tab'),
                isTab: true,
              )
            : const ClassesScreen(
                key: ValueKey('classes-tab'),
              );
      default:
        return const SettingsScreen(isTab: true);
    }
  }

  void _selectTab(int index) {
    if (_currentIndex == index) return;
    HapticFeedback.selectionClick();
    setState(() {
      _slideDir = index > _currentIndex ? 1.0 : -1.0;
      _currentIndex = index;
      _visitedTabs.add(index);
    });
    _switchCtrl.forward(from: 0.0);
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
              _selectTab(0);
            }
          },
          child: Scaffold(
            extendBody: true,
            backgroundColor: AppColors.background,
            body: AmbientGlassBackground(
              child: Stack(
                fit: StackFit.expand,
                children: List.generate(3, (index) {
                  if (!_visitedTabs.contains(index)) {
                    return const SizedBox.shrink();
                  }
                  final isCurrent = _currentIndex == index;
                  final tabChild = RepaintBoundary(
                    child: _buildTabContent(index, isExams),
                  );
                  return Offstage(
                    offstage: !isCurrent,
                    child: TickerMode(
                      enabled: isCurrent,
                      child: isCurrent
                          ? AnimatedBuilder(
                              animation: _switchCtrl,
                              builder: (context, child) {
                                final t = _slideAnim.value;
                                return Opacity(
                                  opacity: 0.35 + 0.65 * _fadeAnim.value,
                                  child: Transform.translate(
                                    offset: Offset(
                                      (1.0 - t) * 14.0 * _slideDir,
                                      0,
                                    ),
                                    child: child,
                                  ),
                                );
                              },
                              child: tabChild,
                            )
                          : tabChild,
                    ),
                  );
                }),
              ),
            ),
            bottomNavigationBar: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                child: RepaintBoundary(
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppColors.radiusPill),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.42),
                          blurRadius: 24,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(AppColors.radiusPill),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                AppColors.glassFillLight
                                    .withValues(alpha: 0.46),
                                AppColors.glassFill.withValues(alpha: 0.34),
                              ],
                            ),
                            borderRadius:
                                BorderRadius.circular(AppColors.radiusPill),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.22),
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
                                    AnimatedPositioned(
                                      duration:
                                          const Duration(milliseconds: 280),
                                      curve: Curves.easeOutCubic,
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
                                                  .withValues(alpha: 0.36),
                                              blurRadius: 14,
                                              offset: const Offset(0, 2),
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
                                                    scale:
                                                        selected ? 1.10 : 0.96,
                                                    duration: const Duration(
                                                      milliseconds: 220,
                                                    ),
                                                    curve: Curves.easeOutCubic,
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
                                                      milliseconds: 180,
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
