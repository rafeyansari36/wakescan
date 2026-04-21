import 'package:hive/hive.dart';

import '../../domain/entities/alarm.dart';

part 'alarm_model.g.dart';

@HiveType(typeId: 1)
enum AlarmRepeatMode {
  @HiveField(0)
  once,
  @HiveField(1)
  daily,
  @HiveField(2)
  custom,
}

@HiveType(typeId: 0)
class AlarmModel extends HiveObject {
  AlarmModel({
    required this.id,
    required this.hour,
    required this.minute,
    required this.label,
    required this.repeatDays,
    required this.enabled,
    required this.repeatMode,
    this.vibrate = true,
    this.maxSnoozes = 3,
    this.snoozeMinutes = 5,
    this.usedSnoozes = 0,
    this.volume = 1.0,
    this.soundUri,
    this.soundLabel,
  });

  @HiveField(0)
  String id;

  @HiveField(1)
  int hour;

  @HiveField(2)
  int minute;

  @HiveField(3)
  String label;

  @HiveField(4)
  List<int> repeatDays;

  @HiveField(5)
  bool enabled;

  @HiveField(6)
  AlarmRepeatMode repeatMode;

  @HiveField(7)
  bool vibrate;

  @HiveField(8)
  int maxSnoozes;

  @HiveField(9)
  int snoozeMinutes;

  @HiveField(10)
  int usedSnoozes;

  @HiveField(11)
  double volume;

  @HiveField(12)
  String? soundUri;

  @HiveField(13)
  String? soundLabel;

  Alarm toEntity() => Alarm(
        id: id,
        hour: hour,
        minute: minute,
        label: label,
        repeatDays: repeatDays.toSet(),
        enabled: enabled,
        repeatMode: repeatMode,
        vibrate: vibrate,
        maxSnoozes: maxSnoozes,
        snoozeMinutes: snoozeMinutes,
        usedSnoozes: usedSnoozes,
        volume: volume,
        soundUri: soundUri,
        soundLabel: soundLabel,
      );

  static AlarmModel fromEntity(Alarm a) => AlarmModel(
        id: a.id,
        hour: a.hour,
        minute: a.minute,
        label: a.label,
        repeatDays: a.repeatDays.toList(),
        enabled: a.enabled,
        repeatMode: a.repeatMode,
        vibrate: a.vibrate,
        maxSnoozes: a.maxSnoozes,
        snoozeMinutes: a.snoozeMinutes,
        usedSnoozes: a.usedSnoozes,
        volume: a.volume,
        soundUri: a.soundUri,
        soundLabel: a.soundLabel,
      );
}
