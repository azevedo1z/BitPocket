import 'package:bitpocket/core/errors/api_failure.dart';
import 'package:json_annotation/json_annotation.dart';

/// Parses an API object, turning a payload that does not match the model
/// into [Server] instead of letting the parse error escape.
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
