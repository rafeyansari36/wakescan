import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../../core/services/alarm_platform_service.dart';
import '../../domain/entities/app_permission.dart';

class PermissionStateInfo {
  const PermissionStateInfo({required this.kind, required this.granted});
  final PermissionKind kind;
  final bool granted;
}

class PermissionsController extends StateNotifier<List<PermissionStateInfo>> {
  PermissionsController() : super(const <PermissionStateInfo>[]);

  Future<void> refresh() async {
    final List<PermissionStateInfo> next = <PermissionStateInfo>[];
    for (final AppPermission p in kAppPermissions) {
      next.add(PermissionStateInfo(kind: p.kind, granted: await _check(p.kind)));
    }
    state = next;
  }

  Future<bool> _check(PermissionKind kind) async {
    switch (kind) {
      case PermissionKind.camera:
        return Permission.camera.isGranted;
      case PermissionKind.notifications:
        return Permission.notification.isGranted;
      case PermissionKind.exactAlarm:
        if (!Platform.isAndroid) return true;
        return AlarmPlatformService.instance.canScheduleExactAlarms();
      case PermissionKind.fullScreenIntent:
        if (!Platform.isAndroid) return true;
        return AlarmPlatformService.instance.canUseFullScreenIntent();
      case PermissionKind.ignoreBatteryOptimizations:
        if (!Platform.isAndroid) return true;
        return AlarmPlatformService.instance.isIgnoringBatteryOptimizations();
      case PermissionKind.backgroundPopups:
        return true; // user-driven; we just open the OEM editor on tap
      case PermissionKind.oemAutostart:
        return true; // user-driven; we surface a button instead
    }
  }

  Future<void> request(PermissionKind kind) async {
    switch (kind) {
      case PermissionKind.camera:
        await Permission.camera.request();
        break;
      case PermissionKind.notifications:
        await Permission.notification.request();
        break;
      case PermissionKind.exactAlarm:
        await AlarmPlatformService.instance.openExactAlarmSettings();
        break;
      case PermissionKind.fullScreenIntent:
        await AlarmPlatformService.instance.openFullScreenIntentSettings();
        break;
      case PermissionKind.ignoreBatteryOptimizations:
        await AlarmPlatformService.instance.requestIgnoreBatteryOptimizations();
        break;
      case PermissionKind.backgroundPopups:
        await AlarmPlatformService.instance.openBackgroundPopupsSettings();
        break;
      case PermissionKind.oemAutostart:
        await AlarmPlatformService.instance.openOemAutostartSettings();
        break;
    }
    await refresh();
  }

  bool get allRequiredGranted {
    for (final AppPermission p in kAppPermissions.where((AppPermission p) => p.required)) {
      final PermissionStateInfo? s = state.where((PermissionStateInfo s) => s.kind == p.kind).firstOrNull;
      if (s == null || !s.granted) return false;
    }
    return true;
  }

  List<AppPermission> get missingRequired => <AppPermission>[
        for (final AppPermission p in kAppPermissions.where((AppPermission p) => p.required))
          if (!(state
                  .where((PermissionStateInfo s) => s.kind == p.kind)
                  .firstOrNull
                  ?.granted ??
              false))
            p,
      ];
}

final StateNotifierProvider<PermissionsController, List<PermissionStateInfo>>
    permissionsControllerProvider =
    StateNotifierProvider<PermissionsController, List<PermissionStateInfo>>(
  (Ref ref) => PermissionsController()..refresh(),
);
