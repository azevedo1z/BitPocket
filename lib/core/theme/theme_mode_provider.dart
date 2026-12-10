import 'package:bitpocket/core/storage/storage_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

final themeModeProvider = NotifierProvider<ThemeModeSetting, ThemeMode>(
  ThemeModeSetting.new,
);

class ThemeModeSetting extends Notifier<ThemeMode> {
  static const _preference = 'theme';

  @override
  ThemeMode build() {
    final stored = ref.read(preferencesStoreProvider).appString(_preference);
    return ThemeMode.values.asNameMap()[stored] ?? ThemeMode.system;
  }

  Future<void> choose(ThemeMode mode) async {
    state = mode;
    await ref
        .read(preferencesStoreProvider)
        .setAppString(_preference, mode.name);
  }
}
