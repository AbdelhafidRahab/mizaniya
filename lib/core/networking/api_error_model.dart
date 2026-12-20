import 'package:json_annotation/json_annotation.dart';

part 'api_error_model.g.dart';

/// Standard error envelope stub for future optional sync adapters.
@JsonSerializable()
class ApiErrorModel {
  const ApiErrorModel({this.code, this.message});

  final int? code;
  final String? message;

  factory ApiErrorModel.fromJson(Map<String, dynamic> json) =>
      _$ApiErrorModelFromJson(json);

  Map<String, dynamic> toJson() => _$ApiErrorModelToJson(this);
}
