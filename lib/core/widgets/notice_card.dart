import 'package:bitpocket/core/theme/app_tokens.dart';
import 'package:material_ui/material_ui.dart';

class NoticeCard extends StatelessWidget {
  const new(this.message, {this.action, this.inset = true, super.key});

  final String message;
  final Widget? action;

  final bool inset;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.symmetric(
      horizontal: inset ? Spacing.screenEdge : 0,
      vertical: Spacing.sm,
    ),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(
        Spacing.lg,
        Spacing.md,
        Spacing.sm,
        Spacing.md,
      ),
      child: Row(
        children: [
          Expanded(child: Text(message)),
          ?action,
        ],
      ),
    ),
  );
}
