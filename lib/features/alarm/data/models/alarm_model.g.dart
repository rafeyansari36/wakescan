// GENERATED CODE - shipped hand-written so the project builds without running
// `dart run build_runner build`. Re-run build_runner if the model changes to
// regenerate this file.

part of 'alarm_model.dart';

class AlarmModelAdapter extends TypeAdapter<AlarmModel> {
  @override
  final int typeId = 0;

  @override
  AlarmModel read(BinaryReader reader) {
    final int numOfFields = reader.readByte();
    final Map<int, dynamic> fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return AlarmModel(
      id: fields[0] as String,
      hour: fields[1] as int,
      minute: fields[2] as int,
      label: fields[3] as String,
      repeatDays: (fields[4] as List).cast<int>(),
      enabled: fields[5] as bool,
      repeatMode: fields[6] as AlarmRepeatMode,
      vibrate: fields[7] as bool? ?? true,
      maxSnoozes: fields[8] as int? ?? 3,
      snoozeMinutes: fields[9] as int? ?? 5,
      usedSnoozes: fields[10] as int? ?? 0,
      volume: fields[11] as double? ?? 1.0,
      soundUri: fields[12] as String?,
      soundLabel: fields[13] as String?,
    );
  }

  @override
  void write(BinaryWriter writer, AlarmModel obj) {
    writer
      ..writeByte(14)
      ..writeByte(0)..write(obj.id)
      ..writeByte(1)..write(obj.hour)
      ..writeByte(2)..write(obj.minute)
      ..writeByte(3)..write(obj.label)
      ..writeByte(4)..write(obj.repeatDays)
      ..writeByte(5)..write(obj.enabled)
      ..writeByte(6)..write(obj.repeatMode)
      ..writeByte(7)..write(obj.vibrate)
      ..writeByte(8)..write(obj.maxSnoozes)
      ..writeByte(9)..write(obj.snoozeMinutes)
      ..writeByte(10)..write(obj.usedSnoozes)
      ..writeByte(11)..write(obj.volume)
      ..writeByte(12)..write(obj.soundUri)
      ..writeByte(13)..write(obj.soundLabel);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AlarmModelAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

class AlarmRepeatModeAdapter extends TypeAdapter<AlarmRepeatMode> {
  @override
  final int typeId = 1;

  @override
  AlarmRepeatMode read(BinaryReader reader) {
    switch (reader.readByte()) {
      case 0:
        return AlarmRepeatMode.once;
      case 1:
        return AlarmRepeatMode.daily;
      case 2:
        return AlarmRepeatMode.custom;
      default:
        return AlarmRepeatMode.once;
    }
  }

  @override
  void write(BinaryWriter writer, AlarmRepeatMode obj) {
    switch (obj) {
      case AlarmRepeatMode.once:
        writer.writeByte(0);
        break;
      case AlarmRepeatMode.daily:
        writer.writeByte(1);
        break;
      case AlarmRepeatMode.custom:
        writer.writeByte(2);
        break;
    }
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AlarmRepeatModeAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
