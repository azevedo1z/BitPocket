/// Removes credentials and personal data from text before it is stored.
class Redactor {
  static final _authorizationHeader = RegExp(
    r'authorization\s*[:=]\s*\S+(\s+\S+)?',
    caseSensitive: false,
  );
  static final _credentialScheme = RegExp(
    r'\b(Basic|Bearer)\s+[A-Za-z0-9+/=._-]+',
  );
  static final _email = RegExp(r'[\w.+-]+@[\w-]+(\.[\w-]+)+');

  final Set<String> _secrets = {};

  /// Registers a value, such as the API token, to be removed verbatim.
  void addSecret(String secret) {
    if (secret.isNotEmpty) _secrets.add(secret);
  }

  String redact(String text) {
    var redacted = text;
    for (final secret in _secrets) {
      redacted = redacted.replaceAll(secret, '<secret>');
    }
    return redacted
        .replaceAll(_authorizationHeader, 'Authorization: <redacted>')
        .replaceAll(_credentialScheme, '<redacted>')
        .replaceAll(_email, '<email>');
  }
}
