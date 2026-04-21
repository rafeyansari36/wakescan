import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../domain/entities/app_permission.dart';

class PermissionTile extends StatelessWidget {
  const PermissionTile({
    super.key,
    required this.permission,
    required this.granted,
    required this.onTap,
  });

  final AppPermission permission;
  final bool granted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.cardDark,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: granted ? AppColors.success.withOpacity(0.5) : Colors.white12,
        ),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: (granted ? AppColors.success : AppColors.primary).withOpacity(0.18),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(permission.icon,
              color: granted ? AppColors.success : AppColors.primary),
        ),
        title: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                permission.title,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            if (permission.required && !granted)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.danger.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text('Required',
                    style: TextStyle(
                      color: AppColors.danger,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    )),
              ),
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(permission.description,
              style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
        ),
        trailing: granted
            ? const Icon(Icons.check_circle, color: AppColors.success)
            : const Icon(Icons.chevron_right),
        onTap: granted ? null : onTap,
      ),
    );
  }
}
