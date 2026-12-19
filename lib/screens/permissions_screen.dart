import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import '../services/night_mode_bridge.dart';
import '../theme/app_theme.dart';

class PermissionsScreen extends StatefulWidget {
  const PermissionsScreen({super.key});

  @override
  State<PermissionsScreen> createState() => _PermissionsScreenState();
}

class _PermissionsScreenState extends State<PermissionsScreen>
    with WidgetsBindingObserver {
  bool _dndGranted = false;
  bool _exactAlarmGranted = false;
  bool _batteryUnrestricted = false;
  bool _notifGranted = false;
  bool _phoneGranted = false;
  bool _contactsGranted = false;
  bool _dndActive = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refresh();
    }
  }

  Future<void> _refresh() async {
    final native = await NightModeBridge.getStatus();
    final notif = await Permission.notification.isGranted;
    final phone = await Permission.phone.isGranted;
    final contacts = await Permission.contacts.isGranted;

    if (mounted) {
      setState(() {
        _dndGranted = native.hasDndPermission;
        _exactAlarmGranted = native.canExactAlarm;
        _batteryUnrestricted = native.ignoringBatteryOptimizations;
        _dndActive = native.dndActive;
        _notifGranted = notif;
        _phoneGranted = phone;
        _contactsGranted = contacts;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Permissions and Diagnostics')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'REQUIRED ACCESS',
            style: TextStyle(
              fontSize: 11,
              letterSpacing: 1.4,
              color: AppColors.textMuted,
            ),
          ),
          const SizedBox(height: 10),
          _PermissionTile(
            title: 'Do Not Disturb Access',
            subtitle: 'Allows automatic DND activation at bedtime',
            granted: _dndGranted,
            onTap: () async {
              await NightModeBridge.requestDndPermission();
            },
          ),
          _PermissionTile(
            title: 'Exact Alarms',
            subtitle: 'Triggers bedtime, 15m reminder, and wake alarm on time',
            granted: _exactAlarmGranted,
            onTap: () async {
              await NightModeBridge.requestExactAlarmPermission();
            },
          ),
          _PermissionTile(
            title: 'Unrestricted Battery',
            subtitle: 'Prevents the system from stopping background alarms',
            granted: _batteryUnrestricted,
            onTap: () async {
              await NightModeBridge.requestIgnoreBatteryOptimizations();
            },
          ),
          _PermissionTile(
            title: 'Notifications',
            subtitle: 'Shows the 15-minute pre-bedtime reminder',
            granted: _notifGranted,
            onTap: () async {
              await Permission.notification.request();
              _refresh();
            },
          ),
          _PermissionTile(
            title: 'Phone State',
            subtitle: 'Detects incoming calls from allowed contacts during DND',
            granted: _phoneGranted,
            onTap: () async {
              await Permission.phone.request();
              _refresh();
            },
          ),
          _PermissionTile(
            title: 'Contacts',
            subtitle: 'Lets you pick contacts whose calls bypass DND',
            granted: _contactsGranted,
            onTap: () async {
              await Permission.contacts.request();
              _refresh();
            },
          ),
          const SizedBox(height: 24),
          const Text(
            'DIAGNOSTICS',
            style: TextStyle(
              fontSize: 11,
              letterSpacing: 1.4,
              color: AppColors.textMuted,
            ),
          ),
          const SizedBox(height: 10),
          _ActionTile(
            title: _dndActive ? 'Disable DND Now' : 'Test DND Now',
            subtitle: _dndActive
                ? 'Restores previous interruption filter'
                : 'Enables Bedtime DND immediately',
            onTap: () async {
              if (_dndActive) {
                await NightModeBridge.disableDndNow();
              } else {
                await NightModeBridge.enableDndNow();
              }
              _refresh();
            },
          ),
          _ActionTile(
            title: 'Test 15-Minute Reminder',
            subtitle: 'Posts the notification with Delay, Start, and Skip actions',
            onTap: () async {
              await NightModeBridge.triggerTestReminder();
            },
          ),
          _ActionTile(
            title: 'Test Wake-Up Alarm and Puzzle',
            subtitle: 'Starts the alarm tone and opens the puzzle screen',
            onTap: () async {
              await NightModeBridge.triggerTestAlarm();
            },
          ),
          _ActionTile(
            title: 'Test Class Reminder Notification',
            subtitle: 'Posts a sample 15-minute class notification',
            onTap: () async {
              await NightModeBridge.triggerTestClassNotification(
                title: 'Algorithms',
                room: '302',
              );
            },
          ),
        ],
      ),
    );
  }
}

class _PermissionTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool granted;
  final VoidCallback onTap;

  const _PermissionTile({
    required this.title,
    required this.subtitle,
    required this.granted,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        title: Text(
          title,
          style: const TextStyle(fontSize: 15, color: AppColors.textPrimary),
        ),
        subtitle: Text(
          subtitle,
          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: granted ? AppColors.accentDim : AppColors.accent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            granted ? 'Granted' : 'Enable',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: granted ? AppColors.accent : AppColors.onAccent,
            ),
          ),
        ),
        onTap: granted ? null : onTap,
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ActionTile({
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        title: Text(
          title,
          style: const TextStyle(fontSize: 15, color: AppColors.textPrimary),
        ),
        subtitle: Text(
          subtitle,
          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
        trailing: const Icon(
          Icons.chevron_right,
          size: 18,
          color: AppColors.textSecondary,
        ),
        onTap: onTap,
      ),
    );
  }
}
