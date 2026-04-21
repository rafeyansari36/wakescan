import 'dart:async';

import '../../../../core/services/storage_service.dart';
import '../../domain/entities/alarm.dart';
import '../../domain/repositories/alarm_repository.dart';
import '../models/alarm_model.dart';

class AlarmRepositoryImpl implements AlarmRepository {
  AlarmRepositoryImpl(this._storage);

  final StorageService _storage;

  @override
  Future<void> delete(String id) async {
    await _storage.alarms.delete(id);
  }

  @override
  List<Alarm> getAll() => _storage.alarms.values.map((AlarmModel m) => m.toEntity()).toList()
    ..sort((Alarm a, Alarm b) {
      final int aMin = a.hour * 60 + a.minute;
      final int bMin = b.hour * 60 + b.minute;
      return aMin.compareTo(bMin);
    });

  @override
  Alarm? getById(String id) => _storage.alarms.get(id)?.toEntity();

  @override
  Future<void> upsert(Alarm alarm) async {
    await _storage.alarms.put(alarm.id, AlarmModel.fromEntity(alarm));
  }

  @override
  Stream<List<Alarm>> watch() async* {
    yield getAll();
    yield* _storage.alarms.watch().map((_) => getAll());
  }
}
