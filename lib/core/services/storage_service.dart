import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../constants/app_constants.dart';
import '../utils/obfuscation.dart';
import '../../features/alarm/data/models/alarm_model.dart';

class StorageService {
  StorageService._();
  static final StorageService instance = StorageService._();

  late Box<AlarmModel> _alarmsBox;
  late Box<dynamic> _settingsBox;
  final FlutterSecureStorage _secure = const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  Box<AlarmModel> get alarms => _alarmsBox;
  Box<dynamic> get settings => _settingsBox;

  Future<void> init() async {
    _alarmsBox = await Hive.openBox<AlarmModel>(AppConstants.alarmHiveBox);
    _settingsBox = await Hive.openBox(AppConstants.settingsHiveBox);
  }

  // ---- Secure scan-code storage ----
  Future<void> saveScanCode(String code) async {
    final String obf = CodeObfuscator.obfuscate(code);
    await _secure.write(key: AppConstants.kStoredScanCode, value: obf);
  }

  Future<String?> getScanCode() async {
    final String? obf = await _secure.read(key: AppConstants.kStoredScanCode);
    if (obf == null) return null;
    try {
      return CodeObfuscator.deobfuscate(obf);
    } catch (_) {
      return null;
    }
  }

  Future<void> clearScanCode() => _secure.delete(key: AppConstants.kStoredScanCode);

  // ---- Onboarding flag ----
  bool get onboardingComplete =>
      _settingsBox.get(AppConstants.kOnboardingComplete, defaultValue: false) as bool;

  Future<void> setOnboardingComplete(bool v) =>
      _settingsBox.put(AppConstants.kOnboardingComplete, v);
}
