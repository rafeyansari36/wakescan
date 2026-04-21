import 'package:flutter/material.dart';

import '../../data/models/alarm_model.dart';

// Sentinel lets copyWith distinguish "clear the field to null" from "leave unchanged".
const Object _sentinel = Object();

/// Domain entity for an alarm. Immutable; mutations create copies.
@immutable
class Alarm {
  const Alarm({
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

  final String id;
  final int hour;
  final int minute;
  final String label;

  /// ISO weekday set (Mon=1 ... Sun=7). Empty when [repeatMode] is [AlarmRepeatMode.once] or daily.
  final Set<int> repeatDays;
  final AlarmRepeatMode repeatMode;
  final bool enabled;
  final bool vibrate;
  final int maxSnoozes;
  final int snoozeMinutes;
  final int usedSnoozes;
  final double volume;

  /// null = system default alarm tone. Otherwise a content:// or file:// URI
  /// playable by Android MediaPlayer (ringtone or SAF-picked audio file).
  final String? soundUri;

  /// Human-readable name shown in the alarm edit UI (e.g. "Morning Breeze"
  /// for a ringtone or the filename for a device-picked audio file).
  final String? soundLabel;

  /// Stable numeric ID for the AlarmManager / notification system.
  int get numericId => id.hashCode & 0x7fffffff;

  Alarm copyWith({
    int? hour,
    int? minute,
    String? label,
    Set<int>? repeatDays,
    AlarmRepeatMode? repeatMode,
    bool? enabled,
    bool? vibrate,
    int? maxSnoozes,
    int? snoozeMinutes,
    int? usedSnoozes,
    double? volume,
    Object? soundUri = _sentinel,
    Object? soundLabel = _sentinel,
  }) =>
      Alarm(
        id: id,
        hour: hour ?? this.hour,
        minute: minute ?? this.minute,
        label: label ?? this.label,
        repeatDays: repeatDays ?? this.repeatDays,
        repeatMode: repeatMode ?? this.repeatMode,
        enabled: enabled ?? this.enabled,
        vibrate: vibrate ?? this.vibrate,
        maxSnoozes: maxSnoozes ?? this.maxSnoozes,
        snoozeMinutes: snoozeMinutes ?? this.snoozeMinutes,
        usedSnoozes: usedSnoozes ?? this.usedSnoozes,
        volume: volume ?? this.volume,
        soundUri: identical(soundUri, _sentinel) ? this.soundUri : soundUri as String?,
        soundLabel: identical(soundLabel, _sentinel) ? this.soundLabel : soundLabel as String?,
      );

  Set<int> get effectiveWeekdays => switch (repeatMode) {
        AlarmRepeatMode.once => <int>{},
        AlarmRepeatMode.daily => <int>{1, 2, 3, 4, 5, 6, 7},
        AlarmRepeatMode.custom => repeatDays,
      };
}
