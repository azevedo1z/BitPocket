import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

abstract final class AppFonts {
  static const monoFamily = 'JetBrainsMono';
  static const displayFamily = 'PressStart2P';

  static const code = TextStyle(
    fontFamily: monoFamily,
    fontFeatures: [FontFeature.disable('liga'), FontFeature.disable('calt')],
  );

  static const wordmark = TextStyle(
    fontFamily: displayFamily,
    fontWeight: FontWeight.w400,
  );
}

void registerFontLicenses() => LicenseRegistry.addLicense(_fontLicenses);

Stream<LicenseEntry> _fontLicenses() async* {
  yield await _license('JetBrains Mono', 'assets/fonts/JetBrainsMono-OFL.txt');
  yield await _license('Press Start 2P', 'assets/fonts/PressStart2P-OFL.txt');
}

Future<LicenseEntry> _license(String font, String asset) async =>
    LicenseEntryWithLineBreaks([font], await rootBundle.loadString(asset));
