import 'package:bitpocket/core/l10n/formatters.dart';
import 'package:bitpocket/core/l10n/generated/app_localizations.dart';
import 'package:bitpocket/core/theme/app_tokens.dart';
import 'package:bitpocket/core/widgets/markdown_text.dart';
import 'package:bitpocket/core/widgets/meta_line.dart';
import 'package:bitpocket/features/pull_requests/domain/comments.dart';
import 'package:material_ui/material_ui.dart';

class CommentThreadCard extends StatelessWidget {
  const new({
    required this.thread,
    required this.busy,
    required this.onReply,
    this.onToggleResolved,
    super.key,
  });

  final CommentThread thread;

  final bool busy;
  final VoidCallback onReply;
  final VoidCallback? onToggleResolved;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.symmetric(
      horizontal: Spacing.md,
      vertical: Spacing.xs,
    ),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(
        Spacing.md,
        Spacing.md,
        Spacing.md,
        Spacing.xs,
      ),
      child: CommentThreadView(
        thread: thread,
        busy: busy,
        onReply: onReply,
        onToggleResolved: onToggleResolved,
      ),
    ),
  );
}

class CommentThreadView extends StatelessWidget {
  const new({
    required this.thread,
    required this.busy,
    required this.onReply,
    this.onToggleResolved,
    super.key,
  });

  final CommentThread thread;

  final bool busy;
  final VoidCallback onReply;
  final VoidCallback? onToggleResolved;

  static const double _replyIndent = Spacing.lg;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final resolved = thread.root.isResolved;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (thread.isOutdated)
          Text(
            l10n.earlierRevision,
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        if (resolved)
          Text(l10n.threadResolved, style: theme.textTheme.labelMedium),
        for (final comment in [thread.root, ...thread.replies])
          Padding(
            padding: EdgeInsets.only(
              top: 6,
              left: identical(comment, thread.root) ? 0 : _replyIndent,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DefaultTextStyle.merge(
                  style: theme.textTheme.labelSmall,
                  child: MetaLine([
                    Text(
                      comment.author,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    Text(formatRelativeTime(context, comment.createdOn)),
                  ]),
                ),
                MarkdownText(comment.text),
              ],
            ),
          ),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            if (onToggleResolved case final toggle?)
              TextButton(
                onPressed: busy ? null : toggle,
                child: Text(resolved ? l10n.unresolve : l10n.resolve),
              ),
            TextButton(
              onPressed: busy ? null : onReply,
              child: Text(l10n.reply),
            ),
          ],
        ),
      ],
    );
  }
}
