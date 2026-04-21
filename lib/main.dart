import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'app.dart';
import 'core/services/alarm_platform_service.dart';
import 'core/services/notification_service.dart';
import 'core/services/storage_service.dart';
import 'core/utils/logger.dart';
import 'features/alarm/data/models/alarm_model.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
    DeviceOrientation.portraitUp,
  ]);

  await Hive.initFlutter();
  Hive.registerAdapter(AlarmModelAdapter());
  Hive.registerAdapter(AlarmRepeatModeAdapter());

  await StorageService.instance.init();
  await NotificationService.instance.init();
  await AlarmPlatformService.instance.init();

  AppLogger.i('WakeScan Pro booted');

  runApp(const ProviderScope(child: WakeScanApp()));
}
