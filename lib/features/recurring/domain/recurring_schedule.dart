import 'package:mizaniya/core/database/domain_enums.dart';
import 'package:mizaniya/core/helpers/date_formatters.dart';

/// Result of computing due recurring occurrences up to a reference date.
final class DueScheduleResult {
  const DueScheduleResult({
    required this.dueDates,
    required this.nextRunDateAfter,
    required this.reachedEndDate,
  });

  /// Ordered ISO `YYYY-MM-DD` dates that should be posted.
  final List<String> dueDates;

  /// Next scheduled `YYYY-MM-DD` run date after [dueDates] are processed.
  final String nextRunDateAfter;

  /// `true` when [nextRunDateAfter] exceeds the rule's `endDate`.
  final bool reachedEndDate;
}

/// Pure, timezone-safe ISO calendar schedule calculator for recurring rules.
///
/// Handles end-of-month clamping (e.g. Jan 31 + 1 month -> Feb 28/29) and
/// leap-year clamping (Feb 29 + 1 year -> Feb 28).
abstract final class RecurringSchedule {
  /// Advances [isoDate] by [interval] units of [cadence].
  static String nextOccurrence(
    String isoDate,
    RecurringCadence cadence,
    int interval,
  ) {
    assert(interval >= 1);
    final parsed = DateFormatters.tryParseIsoDate(isoDate);
    if (parsed == null) return isoDate;

    final DateTime next = switch (cadence) {
      RecurringCadence.daily => DateTime(
        parsed.year,
        parsed.month,
        parsed.day + interval,
      ),
      RecurringCadence.weekly => DateTime(
        parsed.year,
        parsed.month,
        parsed.day + (interval * 7),
      ),
      RecurringCadence.monthly => _addMonthsClamped(parsed, interval),
      RecurringCadence.yearly => _addMonthsClamped(parsed, interval * 12),
    };

    return DateFormatters.toIsoDate(next);
  }

  /// Computes every due occurrence `<= asOfDate` (and `<= endDate` if set),
  /// capped at [maxOccurrences] to guard against runaway catch-up loops.
  static DueScheduleResult dueDatesUpTo({
    required String nextRunDate,
    required RecurringCadence cadence,
    required int interval,
    required String asOfDate,
    String? endDate,
    int maxOccurrences = 60,
  }) {
    final due = <String>[];
    var cursor = nextRunDate;

    while (due.length < maxOccurrences && cursor.compareTo(asOfDate) <= 0) {
      if (endDate != null && cursor.compareTo(endDate) > 0) {
        return DueScheduleResult(
          dueDates: due,
          nextRunDateAfter: cursor,
          reachedEndDate: true,
        );
      }
      due.add(cursor);
      cursor = nextOccurrence(cursor, cadence, interval);
    }

    final reachedEnd = endDate != null && cursor.compareTo(endDate) > 0;
    return DueScheduleResult(
      dueDates: due,
      nextRunDateAfter: cursor,
      reachedEndDate: reachedEnd,
    );
  }

  static String cadenceLabel(RecurringCadence cadence, int interval) {
    if (interval <= 1) {
      return switch (cadence) {
        RecurringCadence.daily => 'Daily',
        RecurringCadence.weekly => 'Weekly',
        RecurringCadence.monthly => 'Monthly',
        RecurringCadence.yearly => 'Yearly',
      };
    }
    final unit = switch (cadence) {
      RecurringCadence.daily => 'days',
      RecurringCadence.weekly => 'weeks',
      RecurringCadence.monthly => 'months',
      RecurringCadence.yearly => 'years',
    };
    return 'Every $interval $unit';
  }

  static DateTime _addMonthsClamped(DateTime date, int monthsToAdd) {
    final totalMonths = (date.year * 12 + (date.month - 1)) + monthsToAdd;
    final targetYear = totalMonths ~/ 12;
    final targetMonth = (totalMonths % 12) + 1;
    final lastDay = _daysInMonth(targetYear, targetMonth);
    final clampedDay = date.day > lastDay ? lastDay : date.day;
    return DateTime(targetYear, targetMonth, clampedDay);
  }

  static int _daysInMonth(int year, int month) {
    // Day 0 of the following month gives the exact last day of [month].
    return DateTime(year, month + 1, 0).day;
  }
}
