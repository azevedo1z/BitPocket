import 'dart:convert';

final class Credentials {
  const new({required this.email, required this.apiToken});

  final String email;
  final String apiToken;

  String get basicAuthorization =>
      'Basic ${base64Encode(utf8.encode('$email:$apiToken'))}';

  @override
  String toString() => 'Credentials(<redacted>)';
}
