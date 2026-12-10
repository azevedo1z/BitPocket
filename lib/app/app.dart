import 'package:bitpocket/app/app_router.dart';
import 'package:bitpocket/core/l10n/generated/app_localizations.dart';
import 'package:bitpocket/core/theme/app_theme.dart';
import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Riverpod's automatic retry would spend the request budget behind the
/// rate-limit gate's back (D-3), so failed providers are never retried.
Duration? noRetry(int retryCount, Object error) => null;

class BitPocketApp extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    return DynamicColorBuilder(
      builder: (lightDynamic, darkDynamic) => MaterialApp.router(
        routerConfig: router,
        theme: AppTheme.light(lightDynamic),
        darkTheme: AppTheme.dark(darkDynamic),
        onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
        // Not AppLocalizations.localizationsDelegates: gen-l10n pairs it with
        // the framework's deprecated Material localizations, not material_ui's.
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
      ),
    );
  }
}
