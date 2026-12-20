import 'package:freezed_annotation/freezed_annotation.dart';

part 'api_result.freezed.dart';

/// Discriminated union for fallible operations — avoids throwing across layers.
@freezed
sealed class ApiResult<T> with _$ApiResult<T> {
  const factory ApiResult.success(T data) = Success<T>;
  const factory ApiResult.failure(String message) = Failure<T>;
}
