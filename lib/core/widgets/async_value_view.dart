import 'package:bitpocket/core/clock.dart';
import 'package:bitpocket/core/errors/api_failure.dart';
import 'package:bitpocket/core/l10n/failure_message.dart';
import 'package:bitpocket/core/l10n/generated/app_localizations.dart';
import 'package:bitpocket/core/theme/app_tokens.dart';
import 'package:bitpocket/core/widgets/pixel_art.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class AsyncValueView<T> extends StatelessWidget {
  const new({
    required this.value,
    required this.data,
    required this.onRetry,
    this.isEmpty,
    this.empty,
    super.key,
  });

  final AsyncValue<T> value;
  final Widget Function(T data) data;
  final VoidCallback onRetry;

  final bool Function(T data)? isEmpty;
  final Widget? empty;

  @override
  Widget build(BuildContext context) {
    if (value.hasError && value.isLoading) return const LoadingView();
    return value.when(
      data: (loaded) => isEmpty?.call(loaded) ?? false
          ? empty ?? const SizedBox()
          : data(loaded),
      error: (error, _) => ErrorView(error: error, onRetry: onRetry),
      loading: () => const LoadingView(),
    );
  }
}

class LoadingView extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) =>
      const Center(child: CircularProgressIndicator());
}

class ErrorView extends StatelessWidget {
  const new({required this.error, required this.onRetry, super.key});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _CenteredMessage(
      artwork: error is Network ? PixelArtwork.offline : PixelArtwork.alert,
      message: failureMessage(l10n, error, now: currentTime(context)),
      action: FilledButton.tonal(onPressed: onRetry, child: Text(l10n.retry)),
    );
  }
}

class EmptyView extends StatelessWidget {
  const new({
    required this.message,
    this.artwork = PixelArtwork.bucket,
    super.key,
  });

  final String message;
  final PixelArtwork artwork;

  @override
  Widget build(BuildContext context) =>
      _CenteredMessage(artwork: artwork, message: message);
}

class _CenteredMessage extends StatelessWidget {
  const new({required this.artwork, required this.message, this.action});

  final PixelArtwork artwork;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(Spacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PixelArt(artwork),
            const SizedBox(height: Spacing.lg),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge,
            ),
            if (action case final action?) ...[
              const SizedBox(height: Spacing.lg),
              action,
            ],
          ],
        ),
      ),
    );
  }
}
