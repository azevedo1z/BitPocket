import 'package:bitpocket/core/l10n/formatters.dart';
import 'package:bitpocket/core/l10n/generated/app_localizations.dart';
import 'package:bitpocket/core/widgets/markdown_text.dart';
import 'package:bitpocket/features/pull_requests/domain/comments.dart';
import 'package:material_ui/material_ui.dart';

/// A comment thread with Reply and, where Bitbucket allows it (inline
/// threads), Resolve or Unresolve. A thread on an earlier revision can be
/// opened in the browser, where its own code is shown.
class CommentThreadCard extends StatelessWidget {
  const new({
    required this.thread,
    required this.busy,
    required this.onReply,
    this.onToggleResolved,
    this.onOpenInBrowser,
    super.key,
  });

  final CommentThread thread;

  /// Another comment action is in flight: the buttons wait.
  final bool busy;
  final VoidCallback onReply;
  final VoidCallback? onToggleResolved;
  final VoidCallback? onOpenInBrowser;

  static const _replyIndent = 16.0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final resolved = thread.root.isResolved;
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 4, 8, 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (thread.isOutdated)
              Text(
                l10n.earlierRevision,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.tertiary,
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
                    Text(
                      l10n.commentByline(
                        comment.author,
                        formatDateTime(context, comment.createdOn),
                      ),
                      style: theme.textTheme.labelSmall,
                    ),
                    MarkdownText(comment.text),
                  ],
                ),
              ),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (onOpenInBrowser case final open?)
                  TextButton(onPressed: open, child: Text(l10n.openInBrowser)),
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
        ),
      ),
    );
  }
}
