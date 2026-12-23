import 'package:mizaniya/features/analytics/domain/analytics_calculator.dart';

/// Immutable UI state for [AnalyticsCubit].
final class AnalyticsState {
  const AnalyticsState({
    this.isLoading = true,
    this.focusYearMonth = '',
    this.selectedCurrencyCode,
    this.snapshot,
    this.errorMessage,
  });

  final bool isLoading;
  final String focusYearMonth;
  final String? selectedCurrencyCode;
  final AnalyticsSnapshot? snapshot;
  final String? errorMessage;

  AnalyticsState copyWith({
    bool? isLoading,
    String? focusYearMonth,
    String? selectedCurrencyCode,
    AnalyticsSnapshot? snapshot,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AnalyticsState(
      isLoading: isLoading ?? this.isLoading,
      focusYearMonth: focusYearMonth ?? this.focusYearMonth,
      selectedCurrencyCode: selectedCurrencyCode ?? this.selectedCurrencyCode,
      snapshot: snapshot ?? this.snapshot,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}
