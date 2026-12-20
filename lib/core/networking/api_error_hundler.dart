import 'package:dio/dio.dart';

import 'package:mizaniya/core/networking/api_error_model.dart';

/// Maps [DioException] or unknown errors into a user-safe [ApiErrorModel].
/// Offline stub — unused while Mizaniya operates strictly locally.
abstract final class ApiErrorHandler {
  static ApiErrorModel handle(Object error) {
    if (error is DioException) {
      return ApiErrorModel(
        code: error.response?.statusCode,
        message: error.message ?? 'Unexpected network error.',
      );
    }
    return const ApiErrorModel(message: 'Unexpected error occurred.');
  }
}
