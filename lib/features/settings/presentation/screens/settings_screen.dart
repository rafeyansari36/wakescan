import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/services/alarm_platform_service.dart';
import '../../../../core/services/storage_service.dart';
import '../../../alarm/presentation/providers/alarm_providers.dart';
import '../../../permissions/presentation/screens/permissions_screen.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  String? _version;
  String? _manufacturer;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final PackageInfo info = await PackageInfo.fromPlatform();
    final String? mfg = await AlarmPlatformService.instance.getDeviceManufacturer();
    if (!mounted) return;
    setState(() {
      _version = '${info.version}+${info.buildNumber}';
      _manufacturer = mfg;
    });
  }

  Future<void> _clearScanCode() async {
    await StorageService.instance.clearScanCode();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Stored scan code cleared.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        children: <Widget>[
          _SectionHeader(text: 'Permissions & reliability'),
          _Tile(
            icon: Icons.lock_open_outlined,
            title: 'Permissions',
            subtitle: 'Camera, notifications, exact alarms…',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const PermissionsScreen(),
              ),
            ),
          ),
          _Tile(
            icon: Icons.battery_saver_outlined,
            title: 'Disable battery optimization',
            subtitle: 'Recommended on $_manufacturer-class devices',
            onTap: () =>
                AlarmPlatformService.instance.requestIgnoreBatteryOptimizations(),
          ),
          _Tile(
            icon: Icons.bolt_outlined,
            title: 'OEM autostart settings',
            subtitle: 'Xiaomi, Vivo, Oppo, Realme — open manually',
            onTap: () => AlarmPlatformService.instance.openOemAutostartSettings(),
          ),
          const SizedBox(height: 16),
          _SectionHeader(text: 'Scan code'),
          _Tile(
            icon: Icons.delete_sweep_outlined,
            title: 'Clear stored scan code',
            subtitle: 'Forces you to set a new target on next alarm.',
            onTap: _clearScanCode,
          ),
          const SizedBox(height: 16),
          _SectionHeader(text: 'About'),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: const Text('Version'),
            subtitle: Text(_version ?? '—'),
          ),
          Consumer(
            builder: (BuildContext context, WidgetRef ref, _) => ListTile(
              leading: const Icon(Icons.refresh),
              title: const Text('Reschedule all alarms'),
              subtitle: const Text('Useful after re-enabling permissions.'),
              onTap: () async {
                await ref.read(alarmControllerProvider.notifier).rescheduleAll();
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Alarms rescheduled.')),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 16, 8, 8),
        child: Text(
          text.toUpperCase(),
          style: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: 12,
            letterSpacing: 1.2,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.cardDark,
        borderRadius: BorderRadius.circular(16),
      ),
      child: ListTile(
        leading: Icon(icon, color: AppColors.primary),
        title: Text(title),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}
