import 'package:flutter/material.dart';

enum PermissionKind {
  camera,
  notifications,
  exactAlarm,
  fullScreenIntent,
  ignoreBatteryOptimizations,
  backgroundPopups,
  oemAutostart,
}

class AppPermission {
  const AppPermission({
    required this.kind,
    required this.title,
    required this.description,
    required this.icon,
    required this.required,
  });

  final PermissionKind kind;
  final String title;
  final String description;
  final IconData icon;
  final bool required;
}

const List<AppPermission> kAppPermissions = <AppPermission>[
  AppPermission(
    kind: PermissionKind.camera,
    title: 'Camera',
    description: 'Required to scan the QR / barcode that dismisses the alarm.',
    icon: Icons.camera_alt_outlined,
    required: true,
  ),
  AppPermission(
    kind: PermissionKind.notifications,
    title: 'Notifications',
    description: 'Shows the alarm even when the screen is off or the app is closed.',
    icon: Icons.notifications_active_outlined,
    required: true,
  ),
  AppPermission(
    kind: PermissionKind.exactAlarm,
    title: 'Exact alarms',
    description: 'Fires alarms at the exact moment you choose (Android 12+).',
    icon: Icons.alarm_on_outlined,
    required: true,
  ),
  AppPermission(
    kind: PermissionKind.fullScreenIntent,
    title: 'Full-screen alarm',
    description:
        'Required on Android 14+ so the scanner can auto-launch when the alarm fires. Tap to enable in settings.',
    icon: Icons.fullscreen_outlined,
    required: true,
  ),
  AppPermission(
    kind: PermissionKind.ignoreBatteryOptimizations,
    title: 'Ignore battery optimizations',
    description: 'Prevents Android from killing the alarm in the background.',
    icon: Icons.battery_charging_full_outlined,
    required: true,
  ),
  AppPermission(
    kind: PermissionKind.backgroundPopups,
    title: 'Background pop-ups (Xiaomi / MIUI / Vivo / Oppo)',
    description:
        'If the scanner doesn\'t open when an alarm fires, enable "Display pop-up windows while running in the background" here.',
    icon: Icons.open_in_new_rounded,
    required: false,
  ),
  AppPermission(
    kind: PermissionKind.oemAutostart,
    title: 'Autostart (Xiaomi / Vivo / Oppo / Realme)',
    description: 'Some manufacturers require you to enable autostart manually.',
    icon: Icons.bolt_outlined,
    required: false,
  ),
];
