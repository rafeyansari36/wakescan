import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';

class DaySelector extends StatelessWidget {
  const DaySelector({super.key, required this.selected, required this.onChanged});

  final Set<int> selected;
  final ValueChanged<Set<int>> onChanged;

  static const List<String> _labels = <String>['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: List<Widget>.generate(7, (int i) {
        final int weekday = i + 1;
        final bool on = selected.contains(weekday);
        return GestureDetector(
          onTap: () {
            final Set<int> next = <int>{...selected};
            if (on) {
              next.remove(weekday);
            } else {
              next.add(weekday);
            }
            onChanged(next);
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: on ? AppColors.primary : Colors.transparent,
              border: Border.all(
                color: on ? AppColors.primary : Colors.white24,
              ),
            ),
            alignment: Alignment.center,
            child: Text(
              _labels[i],
              style: TextStyle(
                color: on ? Colors.white : AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        );
      }),
    );
  }
}
