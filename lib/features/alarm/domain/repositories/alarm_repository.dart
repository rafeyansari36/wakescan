import '../entities/alarm.dart';

abstract class AlarmRepository {
  List<Alarm> getAll();
  Alarm? getById(String id);
  Future<void> upsert(Alarm alarm);
  Future<void> delete(String id);
  Stream<List<Alarm>> watch();
}
