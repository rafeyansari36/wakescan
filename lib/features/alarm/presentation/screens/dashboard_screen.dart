import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/services/alarm_platform_service.dart';
import '../../../../core/utils/time_utils.dart';
import '../../domain/entities/alarm.dart';
import '../providers/alarm_providers.dart';
import '../widgets/alarm_card.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  StreamSubscription<AlarmEvent>? _subscription;

  @override
  void initState() {
    super.initState();
    // App-level router handles TRIGGERED and routes straight to the scanner.
    // Dashboard only needs to react to BOOT_RESTORED so it can re-arm alarms.
    _subscription = AlarmPlatformService.instance.events.listen(_handleEvent);
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  void _handleEvent(AlarmEvent e) {
    if (!mounted) return;
    if (e.type == AlarmEventType.bootRestored) {
      ref.read(alarmControllerProvider.notifier).rescheduleAll();
    }
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<List<Alarm>> alarmsAsync = ref.watch(alarmsStreamProvider);

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _Header(onSettings: () => context.push('/settings')),
            Expanded(
              child: alarmsAsync.when(
                data: (List<Alarm> alarms) => _AlarmList(alarms: alarms),
                error: (Object e, _) => Center(child: Text('Error: $e')),
                loading: () => const Center(child: CircularProgressIndicator()),
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        onPressed: () => context.push('/edit'),
        icon: const Icon(Icons.add),
        label: const Text('Add alarm'),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.onSettings});
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 16, 8),
      child: Row(
        children: <Widget>[
          ShaderMask(
            shaderCallback: (Rect r) => AppColors.primaryGradient.createShader(r),
            child: const Text(
              'WakeScan',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: Colors.white,
                letterSpacing: -0.5,
              ),
            ),
          ),
          const Spacer(),
          IconButton(
            onPressed: onSettings,
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
    );
  }
}

class _AlarmList extends ConsumerWidget {
  const _AlarmList({required this.alarms});
  final List<Alarm> alarms;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (alarms.isEmpty) return const _EmptyState();

    final Alarm? next = _nextUpcoming(alarms);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
      children: <Widget>[
        if (next != null) _NextUpBanner(alarm: next),
        const SizedBox(height: 16),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          child: Text(
            'Your alarms',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
        ),
        ...alarms.map(
          (Alarm a) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: AlarmCard(
              alarm: a,
              onTap: () => context.push('/edit?id=${a.id}'),
              onToggle: (bool v) =>
                  ref.read(alarmControllerProvider.notifier).toggle(a.id, v),
              onDelete: () =>
                  ref.read(alarmControllerProvider.notifier).delete(a.id),
            ),
          ),
        ),
      ],
    );
  }

  Alarm? _nextUpcoming(List<Alarm> list) {
    Alarm? best;
    DateTime? bestTime;
    for (final Alarm a in list.where((Alarm a) => a.enabled)) {
      final DateTime when = TimeUtils.nextOccurrence(a.hour, a.minute, a.effectiveWeekdays);
      if (bestTime == null || when.isBefore(bestTime)) {
        bestTime = when;
        best = a;
      }
    }
    return best;
  }
}

class _NextUpBanner extends StatelessWidget {
  const _NextUpBanner({required this.alarm});
  final Alarm alarm;

  @override
  Widget build(BuildContext context) {
    final DateTime when =
        TimeUtils.nextOccurrence(alarm.hour, alarm.minute, alarm.effectiveWeekdays);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text('Next alarm',
              style: TextStyle(color: Colors.white70, fontSize: 12, letterSpacing: 1)),
          const SizedBox(height: 6),
          Text(
            TimeUtils.formatTime(when),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 40,
              fontWeight: FontWeight.w700,
              letterSpacing: -1,
            ),
          ),
          Text(
            '${alarm.label.isEmpty ? "Alarm" : alarm.label} • ${TimeUtils.relativeUntil(when)}',
            style: const TextStyle(color: Colors.white),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.primary.withOpacity(0.15),
              ),
              child: const Icon(Icons.qr_code_scanner_rounded,
                  size: 48, color: AppColors.primary),
            ),
            const SizedBox(height: 24),
            const Text('No alarms yet',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            const Text(
              'Set an alarm and choose a QR or barcode you must scan to dismiss it.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}
