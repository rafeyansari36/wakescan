import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/utils/time_utils.dart';
import '../../data/models/alarm_model.dart';
import '../../domain/entities/alarm.dart';

class AlarmCard extends StatelessWidget {
  const AlarmCard({
    super.key,
    required this.alarm,
    required this.onTap,
    required this.onToggle,
    required this.onDelete,
  });

  final Alarm alarm;
  final VoidCallback onTap;
  final ValueChanged<bool> onToggle;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final DateTime time = DateTime(2000, 1, 1, alarm.hour, alarm.minute);
    return Dismissible(
      key: ValueKey<String>('alarm-${alarm.id}'),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => onDelete(),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        decoration: BoxDecoration(
          color: AppColors.danger.withOpacity(0.2),
          borderRadius: BorderRadius.circular(20),
        ),
        child: const Icon(Icons.delete_outline, color: AppColors.danger),
      ),
      child: Material(
        color: AppColors.cardDark,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        TimeUtils.formatTime(time),
                        style: const TextStyle(
                          fontSize: 36,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -1,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        alarm.label.isEmpty ? 'Alarm' : alarm.label,
                        style: const TextStyle(color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _summary(),
                        style: const TextStyle(
                          color: AppColors.accent,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                Switch.adaptive(
                  value: alarm.enabled,
                  onChanged: onToggle,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _summary() => switch (alarm.repeatMode) {
        AlarmRepeatMode.once => 'Once',
        AlarmRepeatMode.daily => 'Every day',
        AlarmRepeatMode.custom => _customSummary(),
      };

  String _customSummary() {
    const List<String> map = <String>['Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa', 'Su'];
    final List<int> picks = alarm.repeatDays.toList()..sort();
    if (picks.isEmpty) return 'Once';
    return picks.map((int d) => map[d - 1]).join(' • ');
  }
}
