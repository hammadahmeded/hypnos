import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../models/class_reminder.dart';
import '../models/friend_timetable.dart';
import '../services/free_together_service.dart';
import '../services/night_mode_bridge.dart';
import '../services/timetable_ocr_service.dart';
import '../services/timetable_qr_service.dart';
import '../theme/app_theme.dart';
import '../widgets/animated_components.dart';

class FreeTogetherScreen extends StatefulWidget {
  const FreeTogetherScreen({super.key});

  @override
  State<FreeTogetherScreen> createState() => _FreeTogetherScreenState();
}

class _FreeTogetherScreenState extends State<FreeTogetherScreen> {
  List<ClassReminder> _myClasses = [];
  List<FriendTimetable> _friends = [];
  final Set<String> _selectedFriendIds = {};
  bool _loading = true;
  bool _scanning = false;

  static const _dayNames = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final mine = await NightModeBridge.loadClasses();
    final friends = await NightModeBridge.loadFriends();
    if (!mounted) return;
    setState(() {
      _myClasses = mine;
      _friends = friends;
      if (_selectedFriendIds.isEmpty && friends.isNotEmpty) {
        _selectedFriendIds.add(friends.first.id);
      }
      _loading = false;
    });
  }

  Future<void> _saveFriends(List<FriendTimetable> updated) async {
    await NightModeBridge.saveFriends(updated);
    if (mounted) {
      setState(() => _friends = updated);
    }
  }

  Future<void> _showMyQr() async {
    if (_myClasses.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Add your own classes first to share your QR code.'),
        ),
      );
      return;
    }
    final payload = TimetableQrService.encodeClasses(_myClasses);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text(
          'Your Timetable QR',
          style: TextStyle(fontSize: 16, color: AppColors.textPrimary),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Have your friend scan this from "Free Together" to compare free slots offline.',
              style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
              ),
              child: QrImageView(
                data: payload,
                version: QrVersions.auto,
                size: 220,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text(
              'Done',
              style: TextStyle(color: AppColors.accent),
            ),
          ),
        ],
      ),
    );
  }

  Future<ImageSource?> _pickImageSource(String title, String subtitle) {
    return showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TactilePress(
                    onTap: () => Navigator.pop(ctx, ImageSource.camera),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(
                        color: AppColors.accentBlueDim,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppColors.accentBlue.withValues(alpha: 0.45),
                        ),
                      ),
                      child: const Column(
                        children: [
                          Icon(Icons.camera_alt_outlined,
                              color: AppColors.accentBlue),
                          SizedBox(height: 6),
                          Text(
                            'Camera',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.accentBlue,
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
                    onTap: () => Navigator.pop(ctx, ImageSource.gallery),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: const Column(
                        children: [
                          Icon(Icons.photo_library_outlined,
                              color: AppColors.textPrimary),
                          SizedBox(height: 6),
                          Text(
                            'Gallery',
                            style: TextStyle(
                              fontSize: 13,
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
            ),
          ],
        ),
      ),
    );
  }

  Future<String?> _askFriendName(int classCount) async {
    final ctrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text(
          'Name This Friend',
          style: TextStyle(fontSize: 16, color: AppColors.textPrimary),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Detected $classCount class${classCount == 1 ? '' : 'es'}. Enter your friend\'s name to save their timetable separately.',
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              autofocus: true,
              style: const TextStyle(fontSize: 14, color: AppColors.textPrimary),
              decoration: InputDecoration(
                hintText: 'e.g. Ali, Jabbar, Sara',
                hintStyle: const TextStyle(color: AppColors.textMuted),
                filled: true,
                fillColor: AppColors.background,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, null),
            child: const Text('Cancel',
                style: TextStyle(color: AppColors.textSecondary)),
          ),
          TextButton(
            onPressed: () {
              final t = ctrl.text.trim();
              Navigator.pop(ctx, t.isEmpty ? 'Friend' : t);
            },
            child: const Text('Save', style: TextStyle(color: AppColors.accent)),
          ),
        ],
      ),
    );
    ctrl.dispose();
    return name;
  }

  Future<void> _addFriendViaQr() async {
    if (_scanning) return;
    final source = await _pickImageSource(
      'Scan Friend\'s Hypnos QR',
      'Imports their timetable into Free Together without touching your classes.',
    );
    if (source == null) return;
    final picked = await ImagePicker().pickImage(source: source);
    if (picked == null) return;

    setState(() => _scanning = true);
    try {
      final classes = await TimetableQrService.scanQrImage(picked.path);
      if (!mounted) return;
      setState(() => _scanning = false);
      if (classes == null || classes.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No valid Hypnos timetable QR found in that image.'),
          ),
        );
        return;
      }
      final name = await _askFriendName(classes.length);
      if (name == null) return;

      final friend = FriendTimetable(
        id: 'fr_${DateTime.now().millisecondsSinceEpoch}',
        name: name,
        classes: classes,
        addedAtMillis: DateTime.now().millisecondsSinceEpoch,
      );
      final updated = [..._friends, friend];
      await _saveFriends(updated);
      setState(() => _selectedFriendIds.add(friend.id));
    } catch (e) {
      if (mounted) {
        setState(() => _scanning = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('QR scan failed: $e')),
        );
      }
    }
  }

  Future<void> _addFriendViaOcr() async {
    if (_scanning) return;
    final source = await _pickImageSource(
      'Scan Friend\'s Timetable (OCR)',
      'Pick a screenshot or photo of your friend\'s university timetable to find shared free gaps.',
    );
    if (source == null) return;
    final picked = await ImagePicker().pickImage(source: source);
    if (picked == null) return;

    setState(() => _scanning = true);
    try {
      final result = await TimetableOcrService.scanImage(picked.path);
      if (!mounted) return;
      setState(() => _scanning = false);
      if (result.classes.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result.warning ?? 'No classes detected in your friend\'s timetable.',
            ),
          ),
        );
        return;
      }
      final name = await _askFriendName(result.classes.length);
      if (name == null) return;

      final friend = FriendTimetable(
        id: 'fr_${DateTime.now().millisecondsSinceEpoch}',
        name: name,
        classes: result.classes,
        addedAtMillis: DateTime.now().millisecondsSinceEpoch,
      );
      final updated = [..._friends, friend];
      await _saveFriends(updated);
      setState(() => _selectedFriendIds.add(friend.id));
    } catch (e) {
      if (mounted) {
        setState(() => _scanning = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('OCR scan failed: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final selectedFriends = _friends
        .where((f) => _selectedFriendIds.contains(f.id))
        .toList();

    final sharedMap = FreeTogetherService.computeSharedFreeSlots(
      timetables: [
        _myClasses,
        ...selectedFriends.map((f) => f.classes),
      ],
    );
    final todayIso = DateTime.now().weekday;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Free Together'),
        actions: [
          IconButton(
            tooltip: 'Show My QR',
            icon: const Icon(Icons.qr_code_2, size: 22),
            onPressed: _showMyQr,
          ),
        ],
      ),
      body: AmbientGlassBackground(
        child: _loading
            ? const Center(
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.accent,
                ),
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
                children: [
                  // Action cards: Show My QR, Scan Friend QR, Scan Friend OCR
                  Tilt3DCard(
                    glowColor: AppColors.accentBlue,
                    borderRadius:
                        const BorderRadius.all(Radius.circular(AppColors.radiusCard)),
                    child: FrostedGlass(
                      borderRadius: AppColors.radiusCard,
                      padding: const EdgeInsets.all(16),
                      child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.groups_outlined,
                                size: 18, color: AppColors.accent),
                            SizedBox(width: 8),
                            Text(
                              'MATCH FREE GAPS OFFLINE',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.2,
                                color: AppColors.accent,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Compare your timetable with friends via QR or OCR screenshot — your own classes stay untouched.',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: _ActionTile(
                                icon: Icons.qr_code_2,
                                label: 'My QR',
                                accent: AppColors.textPrimary,
                                onTap: _showMyQr,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _ActionTile(
                                icon: Icons.qr_code_scanner,
                                label: 'Scan QR',
                                accent: AppColors.accent,
                                onTap: _scanning ? null : _addFriendViaQr,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _ActionTile(
                                icon: Icons.document_scanner_outlined,
                                label: 'Scan OCR',
                                accent: AppColors.accentBlue,
                                onTap: _scanning ? null : _addFriendViaOcr,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                if (_scanning) ...[
                  const SizedBox(height: 14),
                  const LinearProgressIndicator(
                    color: AppColors.accent,
                    backgroundColor: AppColors.border,
                  ),
                ],
                const SizedBox(height: 18),
                const Text(
                  'COMPARE WITH',
                  style: TextStyle(
                    fontSize: 11,
                    letterSpacing: 1.4,
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(height: 8),
                if (_friends.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: const Text(
                      'No friends added yet. Scan a friend\'s Hypnos QR code or their timetable image above to see when you\'re both free on campus.',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  )
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _friends.map((f) {
                      final sel = _selectedFriendIds.contains(f.id);
                      return GestureDetector(
                        onTap: () {
                          setState(() {
                            if (sel) {
                              _selectedFriendIds.remove(f.id);
                            } else {
                              _selectedFriendIds.add(f.id);
                            }
                          });
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: sel
                                ? AppColors.accentDim
                                : AppColors.glassFill,
                            borderRadius:
                                BorderRadius.circular(AppColors.radiusPill),
                            border: Border.all(
                              color: sel
                                  ? AppColors.accent
                                  : AppColors.glassBorderSoft,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '${f.name} (${f.classes.length})',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: sel
                                      ? AppColors.accent
                                      : AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(width: 6),
                              GestureDetector(
                                onTap: () async {
                                  final next = List<FriendTimetable>.from(_friends)
                                    ..removeWhere((x) => x.id == f.id);
                                  _selectedFriendIds.remove(f.id);
                                  await _saveFriends(next);
                                },
                                child: const Icon(
                                  Icons.close,
                                  size: 14,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                const SizedBox(height: 20),
                Text(
                  selectedFriends.isEmpty
                      ? 'YOUR FREE GAPS (08:30 – 16:30)'
                      : 'FREE TOGETHER WITH ${selectedFriends.map((f) => f.name.toUpperCase()).join(', ')}',
                  style: const TextStyle(
                    fontSize: 11,
                    letterSpacing: 1.3,
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(height: 10),
                for (int day = 1; day <= 5; day++) ...[
                  _buildDayFreeCard(
                    dayName: _dayNames[day - 1],
                    isToday: day == todayIso,
                    slots: sharedMap[day] ?? const [],
                  ),
                  const SizedBox(height: 10),
                ],
              ],
            ),
      ),
    );
  }

  Widget _buildDayFreeCard({
    required String dayName,
    required bool isToday,
    required List<FreeSlot> slots,
  }) {
    return FrostedGlass(
      borderRadius: 22,
      padding: const EdgeInsets.all(14),
      borderColor: isToday
          ? AppColors.accent.withValues(alpha: 0.55)
          : AppColors.glassBorderSoft,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                dayName,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: isToday ? AppColors.accent : AppColors.textPrimary,
                ),
              ),
              if (isToday) ...[
                const SizedBox(width: 8),
                const NeonStatusPill(label: 'TODAY', pulsing: false),
              ],
              const Spacer(),
              Text(
                slots.isEmpty
                    ? 'No shared gap'
                    : '${slots.length} slot${slots.length == 1 ? '' : 's'}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
          if (slots.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: slots.map((s) {
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.accentBlueDim,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(
                      color: AppColors.accentBlue.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Text(
                    '${s.timeRangeLabel}  (${s.durationLabel})',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.accentBlue,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color accent;
  final VoidCallback? onTap;

  const _ActionTile({
    required this.icon,
    required this.label,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return TactilePress(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          color: AppColors.glassFill,
          borderRadius: BorderRadius.circular(AppColors.radiusPill),
          border: Border.all(color: AppColors.glassBorderSoft),
        ),
        child: Column(
          children: [
            Icon(icon, size: 19, color: accent),
            const SizedBox(height: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: accent,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
