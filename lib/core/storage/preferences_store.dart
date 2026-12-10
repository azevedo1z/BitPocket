import 'package:shared_preferences/shared_preferences.dart';

/// Small local preferences (D2), keyed per account as `acct.<uuid>.<name>`.
class PreferencesStore {
  new(this._preferences);

  final SharedPreferences _preferences;

  static String _prefix(String accountUuid) => 'acct.$accountUuid.';

  String? string(String accountUuid, String name) =>
      _preferences.getString('${_prefix(accountUuid)}$name');

  Future<void> setString(String accountUuid, String name, String value) =>
      _preferences.setString('${_prefix(accountUuid)}$name', value);

  List<String> stringList(String accountUuid, String name) =>
      _preferences.getStringList('${_prefix(accountUuid)}$name') ?? const [];

  Future<void> setStringList(
    String accountUuid,
    String name,
    List<String> values,
  ) => _preferences.setStringList('${_prefix(accountUuid)}$name', values);

  /// Deletes every preference of the account (logout).
  Future<void> clearAccount(String accountUuid) async {
    final prefix = _prefix(accountUuid);
    final keys = _preferences.getKeys().where((key) => key.startsWith(prefix));
    for (final key in keys.toList()) {
      await _preferences.remove(key);
    }
  }
}
