import 'package:bitpocket/core/theme/app_fonts.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the licenses page lists the bundled fonts', () async {
    registerFontLicenses();

    final packages = await LicenseRegistry.licenses
        .expand((license) => license.packages)
        .toSet();

    expect(packages, containsAll(['JetBrains Mono', 'Press Start 2P']));
  });
}
