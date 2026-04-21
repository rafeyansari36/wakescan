import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

import '../constants/app_constants.dart';
import '../utils/logger.dart';
import '../../features/alarm/domain/entities/alarm.dart';
import 'notification_service.dart';

/// Bridge to native Android alarm scheduling, foreground service, and
/// full-screen activity. iOS path falls back to local notifications.
class AlarmPlatformService {
  AlarmPlatformService._();
  static final AlarmPlatformService instance = AlarmPlatformService._();

  static const MethodChannel _method = MethodChannel(AppConstants.alarmChannel);
  static const EventChannel _events = EventChannel(AppConstants.alarmEventChannel);

  final StreamController<AlarmEvent> _controller =
      StreamController<AlarmEvent>.broadcast();

  /// Last TRIGGERED alarm id received from native, retained until a consumer
  /// calls [consumePendingTrigger]. Required for cold starts where the event
  /// arrives before any Dart subscriber attaches to the broadcast stream.
  int? _pendingTrigger;

  Stream<AlarmEvent> get events => _controller.stream;

  int? consumePendingTrigger() {
    final int? t = _pendingTrigger;
    _pendingTrigger = null;
    return t;
  }

  Future<void> init() async {
    if (Platform.isAndroid) {
      _events.receiveBroadcastStream().listen(_onNativeEvent, onError: (Object e) {
        AppLogger.e('event channel error', e);
      });
    }
  }

  void _onNativeEvent(dynamic data) {
    if (data is! Map) return;
    final String type = data['type']?.toString() ?? '';
    final int? id = data['alarmId'] is int ? data['alarmId'] as int : null;
    AppLogger.i('native event type=$type id=$id');
    if (id == null) return;
    switch (type) {
      case 'TRIGGERED':
        _pendingTrigger = id;
        _controller.add(AlarmEvent.triggered(id));
        break;
      case 'STOPPED':
        if (_pendingTrigger == id) _pendingTrigger = null;
        _controller.add(AlarmEvent.stopped(id));
        break;
      case 'BOOT_RESTORED':
        _controller.add(AlarmEvent.bootRestored(id));
        break;
    }
  }

  // ---------------- Public API ----------------
  Future<bool> scheduleAlarm(Alarm alarm, DateTime when) async {
    if (Platform.isAndroid) {
      try {
        final bool ok = await _method.invokeMethod<bool>('scheduleAlarm', <String, Object?>{
          'alarmId': alarm.numericId,
          'triggerAtMillis': when.millisecondsSinceEpoch,
          'label': alarm.label,
          'vibrate': alarm.vibrate,
          'volume': alarm.volume,
          'soundUri': alarm.soundUri,
        }) ??
            false;
        AppLogger.i('scheduled alarm ${alarm.id} at $when -> $ok');
        return ok;
      } on PlatformException catch (e) {
        AppLogger.e('scheduleAlarm failed', e);
        return false;
      }
    } else {
      await NotificationService.instance.scheduleIosFallback(
        id: alarm.numericId,
        when: when,
        title: 'Alarm — ${alarm.label}',
        body: 'Open WakeScan Pro and scan your code to dismiss.',
      );
      return true;
    }
  }

  Future<void> cancelAlarm(int alarmId) async {
    if (Platform.isAndroid) {
      try {
        await _method.invokeMethod<void>('cancelAlarm', <String, Object?>{
          'alarmId': alarmId,
        });
      } on PlatformException catch (e) {
        AppLogger.e('cancelAlarm failed', e);
      }
    } else {
      await NotificationService.instance.cancel(alarmId);
    }
  }

  Future<void> stopRinging(int alarmId) async {
    if (Platform.isAndroid) {
      try {
        await _method.invokeMethod<void>('stopAlarm', <String, Object?>{
          'alarmId': alarmId,
        });
      } on PlatformException catch (e) {
        AppLogger.e('stopAlarm failed', e);
      }
    }
    _controller.add(AlarmEvent.stopped(alarmId));
  }

  Future<bool> isIgnoringBatteryOptimizations() async {
    if (!Platform.isAndroid) return true;
    try {
      return await _method.invokeMethod<bool>('isIgnoringBatteryOptimizations') ??
          false;
    } on PlatformException {
      return false;
    }
  }

  Future<void> requestIgnoreBatteryOptimizations() async {
    if (!Platform.isAndroid) return;
    await _method.invokeMethod<void>('requestIgnoreBatteryOptimizations');
  }

  Future<bool> canScheduleExactAlarms() async {
    if (!Platform.isAndroid) return true;
    try {
      return await _method.invokeMethod<bool>('canScheduleExactAlarms') ?? true;
    } on PlatformException {
      return true;
    }
  }

  Future<void> openExactAlarmSettings() async {
    if (!Platform.isAndroid) return;
    await _method.invokeMethod<void>('openExactAlarmSettings');
  }

  Future<bool> canUseFullScreenIntent() async {
    if (!Platform.isAndroid) return true;
    try {
      return await _method.invokeMethod<bool>('canUseFullScreenIntent') ?? true;
    } on PlatformException {
      return true;
    }
  }

  Future<void> openFullScreenIntentSettings() async {
    if (!Platform.isAndroid) return;
    await _method.invokeMethod<void>('openFullScreenIntentSettings');
  }

  Future<void> openBackgroundPopupsSettings() async {
    if (!Platform.isAndroid) return;
    await _method.invokeMethod<void>('openBackgroundPopupsSettings');
  }

  Future<String?> getDeviceManufacturer() async {
    if (!Platform.isAndroid) return null;
    return _method.invokeMethod<String>('getManufacturer');
  }

  Future<void> openOemAutostartSettings() async {
    if (!Platform.isAndroid) return;
    await _method.invokeMethod<void>('openOemAutostartSettings');
  }

  /// Launches the system ringtone picker. Returns null if user cancelled.
  Future<PickedSound?> pickSystemRingtone() async {
    if (!Platform.isAndroid) return null;
    try {
      final Map<Object?, Object?>? res =
          await _method.invokeMethod<Map<Object?, Object?>>('pickSystemRingtone');
      if (res == null) return null;
      final String? uri = res['uri'] as String?;
      if (uri == null || uri.isEmpty) return null;
      return PickedSound(uri: uri, title: (res['title'] as String?) ?? 'Ringtone');
    } on PlatformException catch (e) {
      AppLogger.e('pickSystemRingtone failed', e);
      return null;
    }
  }

  /// Opens the SAF document picker filtered to audio. Takes persistable URI
  /// permission so the alarm can read the file days/reboots later.
  Future<PickedSound?> pickAudioFile() async {
    if (!Platform.isAndroid) return null;
    try {
      final Map<Object?, Object?>? res =
          await _method.invokeMethod<Map<Object?, Object?>>('pickAudioFile');
      if (res == null) return null;
      final String? uri = res['uri'] as String?;
      if (uri == null || uri.isEmpty) return null;
      return PickedSound(uri: uri, title: (res['title'] as String?) ?? 'Audio file');
    } on PlatformException catch (e) {
      AppLogger.e('pickAudioFile failed', e);
      return null;
    }
  }
}

class PickedSound {
  const PickedSound({required this.uri, required this.title});
  final String uri;
  final String title;
}

class AlarmEvent {
  AlarmEvent._(this.type, this.alarmId);
  final AlarmEventType type;
  final int alarmId;

  factory AlarmEvent.triggered(int id) => AlarmEvent._(AlarmEventType.triggered, id);
  factory AlarmEvent.stopped(int id) => AlarmEvent._(AlarmEventType.stopped, id);
  factory AlarmEvent.bootRestored(int id) =>
      AlarmEvent._(AlarmEventType.bootRestored, id);
}

enum AlarmEventType { triggered, stopped, bootRestored }
