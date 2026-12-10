import 'package:bitpocket/app/app_router.dart';
import 'package:bitpocket/core/l10n/generated/app_localizations.dart';
import 'package:bitpocket/core/theme/app_theme.dart';
import 'package:bitpocket/core/theme/appearance.dart';
import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

Duration? noRetry(int retryCount, Object error) => null;

class BitPocketApp extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    final themeMode = ref.watch(themeModeProvider);
    final wallpaperColors = ref.watch(wallpaperColorsProvider);
    return DynamicColorBuilder(
      builder: (lightWallpaper, darkWallpaper) => MaterialApp.router(
        routerConfig: router,
        themeMode: themeMode,
        theme: AppTheme.light(
          wallpaper: wallpaperColors ? lightWallpaper : null,
        ),
        darkTheme: AppTheme.dark(
          wallpaper: wallpaperColors ? darkWallpaper : null,
        ),
        onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
      ),
    );
  }
}
