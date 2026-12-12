import 'package:bitpocket/core/theme/app_tokens.dart';
import 'package:material_ui/material_ui.dart';

class SectionHeader extends StatelessWidget {
  const new(this.title, {this.inset = true, super.key});

  final String title;

  final bool inset;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        inset ? Spacing.screenEdge : 0,
        Spacing.lg,
        inset ? Spacing.screenEdge : 0,
        Spacing.xs,
      ),
      child: Semantics(
        header: true,
        child: Text(
          title,
          style: theme.textTheme.titleSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}
