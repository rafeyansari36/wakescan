class AppConstants {
  AppConstants._();

  static const String appName = 'WakeScan Pro';
  static const String alarmHiveBox = 'alarms_box';
  static const String settingsHiveBox = 'settings_box';

  // Platform channel
  static const String alarmChannel = 'com.wakescan.pro/alarm';
  static const String alarmEventChannel = 'com.wakescan.pro/alarm_events';

  // Notification channels
  static const String alarmNotifChannelId = 'wakescan_alarm_channel';
  static const String alarmNotifChannelName = 'Alarm';
  static const String foregroundChannelId = 'wakescan_foreground_channel';
  static const String foregroundChannelName = 'Alarm Service';

  // Defaults
  static const int defaultMaxSnoozes = 3;
  static const int defaultSnoozeMinutes = 5;

  // Secure storage keys
  static const String kStoredScanCode = 'wakescan_scan_code';
  static const String kOnboardingComplete = 'wakescan_onboarding_done';
}
