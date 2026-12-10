import 'package:bitpocket/app/app.dart';
import 'package:bitpocket/core/storage/storage_providers.dart';
import 'package:bitpocket/core/theme/app_fonts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerFontLicenses();
  final preferences = await SharedPreferences.getInstance();
  runApp(
    ProviderScope(
      retry: noRetry,
      overrides: [sharedPreferencesProvider.overrideWithValue(preferences)],
      child: const BitPocketApp(),
    ),
  );
}
