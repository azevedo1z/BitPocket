import 'package:shared_preferences/shared_preferences.dart';

class PreferencesStore {
  new(this._preferences);

  final SharedPreferences _preferences;

  static const _appPrefix = 'app.';

  static String _prefix(String accountUuid) => 'acct.$accountUuid.';

  String? appString(String name) => _preferences.getString('$_appPrefix$name');

  Future<void> setAppString(String name, String value) =>
      _preferences.setString('$_appPrefix$name', value);

  bool appFlag(String name) =>
      _preferences.getBool('$_appPrefix$name') ?? false;

  Future<void> setAppFlag(String name, {required bool enabled}) =>
      _preferences.setBool('$_appPrefix$name', enabled);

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

  Future<void> clearAccount(String accountUuid) async {
    final prefix = _prefix(accountUuid);
    final keys = _preferences.getKeys().where((key) => key.startsWith(prefix));
    for (final key in keys.toList()) {
      await _preferences.remove(key);
    }
  }
}
