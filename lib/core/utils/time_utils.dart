import 'package:intl/intl.dart';

class TimeUtils {
  TimeUtils._();

  static String formatTime(DateTime time, {bool use24h = false}) {
    final DateFormat fmt = use24h ? DateFormat.Hm() : DateFormat('h:mm a');
    return fmt.format(time);
  }

  static String formatDate(DateTime date) =>
      DateFormat('EEE, MMM d').format(date);

  static String relativeUntil(DateTime target) {
    final Duration diff = target.difference(DateTime.now());
    if (diff.isNegative) return 'overdue';
    if (diff.inMinutes < 1) return 'in <1 min';
    if (diff.inHours < 1) return 'in ${diff.inMinutes} min';
    if (diff.inDays < 1) return 'in ${diff.inHours}h ${diff.inMinutes % 60}m';
    return 'in ${diff.inDays}d ${diff.inHours % 24}h';
  }

  static DateTime nextOccurrence(int hour, int minute, Set<int> weekdays) {
    final DateTime now = DateTime.now();
    DateTime candidate = DateTime(now.year, now.month, now.day, hour, minute);

    if (weekdays.isEmpty) {
      if (!candidate.isAfter(now)) {
        candidate = candidate.add(const Duration(days: 1));
      }
      return candidate;
    }

    for (int i = 0; i < 8; i++) {
      final DateTime c = candidate.add(Duration(days: i));
      if (weekdays.contains(c.weekday) && c.isAfter(now)) return c;
    }
    return candidate.add(const Duration(days: 1));
  }
}
