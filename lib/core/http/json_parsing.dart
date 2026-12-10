import 'package:bitpocket/core/errors/api_failure.dart';
import 'package:json_annotation/json_annotation.dart';

T parseOrServerFailure<T>(
  Object? json,
  T Function(Map<String, dynamic> json) parse,
) {
  if (json is! Map<String, dynamic>) throw const Server();
  try {
    return parse(json);
  } on CheckedFromJsonException {
    throw const Server();
  }
}
