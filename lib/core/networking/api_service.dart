import 'package:dio/dio.dart';

/// Placeholder HTTP client wrapper — intentionally not registered in DI
/// because Mizaniya is 100% offline.
class ApiService {
  const ApiService(this._dio);

  final Dio _dio;

  Dio get client => _dio;
}
