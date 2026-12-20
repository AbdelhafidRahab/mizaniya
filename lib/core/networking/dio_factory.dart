import 'package:dio/dio.dart';

import 'package:mizaniya/core/networking/api_constants.dart';

/// Factory for configuring [Dio] — unused while Mizaniya is offline-only.
abstract final class DioFactory {
  static Dio create() {
    return Dio(
      BaseOptions(
        baseUrl: ApiConstants.baseUrl,
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 15),
      ),
    );
  }
}
