import 'package:bitpocket/core/theme/app_fonts.dart';
import 'package:bitpocket/core/theme/app_tokens.dart';
import 'package:material_ui/material_ui.dart';

class MetaLine extends StatelessWidget {
  const new(this.parts, {super.key});

  final List<Widget> parts;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: Spacing.md,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: parts,
  );
}

class IdText extends StatelessWidget {
  const new(this.id, {this.style, super.key});

  final String id;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) =>
      Text(id, style: AppFonts.code.merge(style));
}
