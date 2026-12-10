import 'package:material_ui/material_ui.dart';

/// A message shown above a list, with an optional action (such as Retry).
class NoticeCard extends StatelessWidget {
  const new(this.message, {this.action, super.key});

  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      child: Row(
        children: [
          Expanded(child: Text(message)),
          ?action,
        ],
      ),
    ),
  );
}
