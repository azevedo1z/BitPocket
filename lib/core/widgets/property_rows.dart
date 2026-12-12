import 'package:bitpocket/core/theme/app_tokens.dart';
import 'package:material_ui/material_ui.dart';

class PropertyRows extends StatelessWidget {
  const new(this.rows, {super.key});

  final List<Widget> rows;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Divider(height: 1),
      for (final row in rows) ...[row, const Divider(height: 1)],
    ],
  );
}

class PropertyRow extends StatelessWidget {
  const new({required this.label, required this.value, this.onTap, super.key});

  static const double _minHeight = 48;

  final String label;
  final Widget value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final row = InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: _minHeight),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: Spacing.sm),
          child: Row(
            spacing: Spacing.md,
            children: [
              Expanded(
                child: OverflowBar(
                  alignment: MainAxisAlignment.spaceBetween,
                  spacing: Spacing.md,
                  overflowSpacing: Spacing.xs,
                  children: [
                    Text(
                      label,
                      style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                    ),
                    value,
                  ],
                ),
              ),
              if (onTap != null)
                Icon(Icons.chevron_right_rounded, color: muted),
            ],
          ),
        ),
      ),
    );
    return onTap == null ? row : MergeSemantics(child: row);
  }
}
