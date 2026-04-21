import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/services/alarm_platform_service.dart';
import '../../../../core/services/storage_service.dart';
import '../../../../core/utils/logger.dart';
import '../../../../core/utils/time_utils.dart';
import '../../data/models/alarm_model.dart';
import '../../data/repositories/alarm_repository_impl.dart';
import '../../domain/entities/alarm.dart';
import '../../domain/repositories/alarm_repository.dart';

final Provider<AlarmRepository> alarmRepositoryProvider = Provider<AlarmRepository>(
  (Ref ref) => AlarmRepositoryImpl(StorageService.instance),
);

final StreamProvider<List<Alarm>> alarmsStreamProvider =
    StreamProvider<List<Alarm>>((Ref ref) {
  return ref.watch(alarmRepositoryProvider).watch();
});

final StateNotifierProvider<AlarmController, AsyncValue<void>>
    alarmControllerProvider =
    StateNotifierProvider<AlarmController, AsyncValue<void>>((Ref ref) {
  return AlarmController(
    ref.watch(alarmRepositoryProvider),
    AlarmPlatformService.instance,
  );
});

class AlarmController extends StateNotifier<AsyncValue<void>> {
  AlarmController(this._repo, this._platform) : super(const AsyncValue<void>.data(null));

  final AlarmRepository _repo;
  final AlarmPlatformService _platform;
  static const Uuid _uuid = Uuid();

  Future<Alarm> createOrUpdate({
    String? id,
    required int hour,
    required int minute,
    required String label,
    required AlarmRepeatMode mode,
    required Set<int> repeatDays,
    bool enabled = true,
    bool vibrate = true,
    int maxSnoozes = 3,
    int snoozeMinutes = 5,
    double volume = 1.0,
    String? soundUri,
    String? soundLabel,
  }) async {
    state = const AsyncValue<void>.loading();
    final Alarm alarm = Alarm(
      id: id ?? _uuid.v4(),
      hour: hour,
      minute: minute,
      label: label,
      repeatDays: repeatDays,
      enabled: enabled,
      repeatMode: mode,
      vibrate: vibrate,
      maxSnoozes: maxSnoozes,
      snoozeMinutes: snoozeMinutes,
      usedSnoozes: 0,
      volume: volume,
      soundUri: soundUri,
      soundLabel: soundLabel,
    );
    await _repo.upsert(alarm);
    if (alarm.enabled) {
      await _scheduleNext(alarm);
    } else {
      await _platform.cancelAlarm(alarm.numericId);
    }
    state = const AsyncValue<void>.data(null);
    return alarm;
  }

  Future<void> toggle(String id, bool on) async {
    final Alarm? a = _repo.getById(id);
    if (a == null) return;
    final Alarm updated = a.copyWith(enabled: on, usedSnoozes: 0);
    await _repo.upsert(updated);
    if (on) {
      await _scheduleNext(updated);
    } else {
      await _platform.cancelAlarm(updated.numericId);
    }
  }

  Future<void> delete(String id) async {
    final Alarm? a = _repo.getById(id);
    if (a == null) return;
    await _platform.cancelAlarm(a.numericId);
    await _repo.delete(id);
  }

  /// Result of a snooze attempt — lets callers show appropriate UI feedback.
  Future<SnoozeResult> snooze(String id) async {
    final Alarm? a = _repo.getById(id);
    if (a == null) return SnoozeResult.notFound;
    if (a.maxSnoozes <= 0) {
      AppLogger.w('Snooze disabled for ${a.id}');
      return SnoozeResult.disabled;
    }
    if (a.usedSnoozes >= a.maxSnoozes) {
      AppLogger.w('Snooze limit reached for ${a.id}');
      return SnoozeResult.limitReached;
    }
    final Alarm updated = a.copyWith(usedSnoozes: a.usedSnoozes + 1);
    await _repo.upsert(updated);
    await _platform.stopRinging(updated.numericId);
    final DateTime when = DateTime.now().add(Duration(minutes: a.snoozeMinutes));
    await _platform.scheduleAlarm(updated, when);
    AppLogger.i('Snoozed ${a.id} until $when (${updated.usedSnoozes}/${a.maxSnoozes})');
    return SnoozeResult.scheduled(when, updated.usedSnoozes, a.maxSnoozes);
  }

  Future<SnoozeResult> snoozeByNumericId(int numericId) async {
    final Iterable<Alarm> matches = _repo.getAll().where((Alarm a) => a.numericId == numericId);
    if (matches.isEmpty) return SnoozeResult.notFound;
    return snooze(matches.first.id);
  }

  Future<void> rescheduleAll() async {
    for (final Alarm a in _repo.getAll().where((Alarm a) => a.enabled)) {
      await _scheduleNext(a);
    }
  }

  Future<void> _scheduleNext(Alarm a) async {
    final DateTime when = TimeUtils.nextOccurrence(a.hour, a.minute, a.effectiveWeekdays);
    await _platform.scheduleAlarm(a, when);
  }
}

enum SnoozeStatus { scheduled, disabled, limitReached, notFound }

class SnoozeResult {
  const SnoozeResult._(this.status, {this.when, this.usedSnoozes = 0, this.maxSnoozes = 0});

  final SnoozeStatus status;
  final DateTime? when;
  final int usedSnoozes;
  final int maxSnoozes;

  static const SnoozeResult notFound = SnoozeResult._(SnoozeStatus.notFound);
  static const SnoozeResult disabled = SnoozeResult._(SnoozeStatus.disabled);
  static const SnoozeResult limitReached = SnoozeResult._(SnoozeStatus.limitReached);

  factory SnoozeResult.scheduled(DateTime when, int used, int max) =>
      SnoozeResult._(SnoozeStatus.scheduled, when: when, usedSnoozes: used, maxSnoozes: max);
}
