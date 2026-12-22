import 'package:intl/intl.dart';

/// Timezone-safe local calendar date helpers using ISO `YYYY-MM-DD` strings.
abstract final class DateFormatters {
  static String toIsoDate(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static String toYearMonth(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    return '$y-$m';
  }

  static String todayIso() => toIsoDate(DateTime.now());

  static String currentYearMonth() => toYearMonth(DateTime.now());

  static DateTime? tryParseIsoDate(String iso) {
    final parts = iso.split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    return DateTime(y, m, d);
  }

  /// Friendly header label (`Today`, `Yesterday`, or `Dec 21, 2026`).
  static String formatFriendlyDate(String iso, {DateTime? now}) {
    final parsed = tryParseIsoDate(iso);
    if (parsed == null) return iso;

    final ref = now ?? DateTime.now();
    final today = DateTime(ref.year, ref.month, ref.day);
    final yesterday = today.subtract(const Duration(days: 1));

    if (parsed == today) return 'Today';
    if (parsed == yesterday) return 'Yesterday';
    return DateFormat('MMM d, y').format(parsed);
  }

  /// Friendly month label (`December 2026`).
  static String formatYearMonth(String yearMonth) {
    final parsed = tryParseIsoDate('$yearMonth-01');
    if (parsed == null) return yearMonth;
    return DateFormat('MMMM y').format(parsed);
  }

  /// Shifts a `YYYY-MM` string by [deltaMonths] (e.g. `-1` for previous month,
  /// `+1` for next month).
  static String shiftYearMonth(String yearMonth, int deltaMonths) {
    final parsed = tryParseIsoDate('$yearMonth-01');
    if (parsed == null) return yearMonth;
    final shifted = DateTime(parsed.year, parsed.month + deltaMonths, 1);
    return toYearMonth(shifted);
  }
}
