import 'package:logger/logger.dart';

class AppLogger {
  AppLogger._();

  static final Logger _logger = Logger(
    printer: PrettyPrinter(
      methodCount: 0,
      colors: true,
      printEmojis: false,
      dateTimeFormat: DateTimeFormat.onlyTimeAndSinceStart,
    ),
  );

  static void d(Object? msg) => _logger.d(msg);
  static void i(Object? msg) => _logger.i(msg);
  static void w(Object? msg) => _logger.w(msg);
  static void e(Object? msg, [Object? error, StackTrace? st]) =>
      _logger.e(msg, error: error, stackTrace: st);
}
