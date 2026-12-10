import 'package:bitpocket/core/theme/app_theme.dart';
import 'package:bitpocket/core/widgets/pixel_art.dart';
import 'package:material_ui/material_ui.dart';

class SplashScreen extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) => const Scaffold(
    backgroundColor: AppTheme.brand,
    body: Center(child: BrandMark.plain(size: 128)),
  );
}
