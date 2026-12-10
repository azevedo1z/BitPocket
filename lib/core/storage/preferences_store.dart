import 'package:shared_preferences/shared_preferences.dart';

class PreferencesStore {
  new(this._preferences);

  final SharedPreferences _preferences;

  static String _prefix(String accountUuid) => 'acct.$accountUuid.';

  static String _key(String accountUuid, String name) =>
      '${_prefix(accountUuid)}$name';

  static String _appKey(String name) => 'app.$name';

  String? appString(String name) => _preferences.getString(_appKey(name));

  Future<void> setAppString(String name, String value) =>
      _preferences.setString(_appKey(name), value);

  String? string(String accountUuid, String name) =>
      _preferences.getString(_key(accountUuid, name));

  Future<void> setString(String accountUuid, String name, String value) =>
      _preferences.setString(_key(accountUuid, name), value);

  List<String> stringList(String accountUuid, String name) =>
      _preferences.getStringList(_key(accountUuid, name)) ?? const [];

  Future<void> setStringList(
    String accountUuid,
    String name,
    List<String> values,
  ) => _preferences.setStringList(_key(accountUuid, name), values);

  Future<void> clearAccount(String accountUuid) async {
    final prefix = _prefix(accountUuid);
    final keys = _preferences.getKeys().where((key) => key.startsWith(prefix));
    for (final key in keys.toList()) {
      await _preferences.remove(key);
    }
  }
}
