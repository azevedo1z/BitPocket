import 'package:bitpocket/core/auth/session_notifier.dart';
import 'package:bitpocket/features/auth/data/auth_data_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final FutureProvider<Uri?> accountAvatarProvider =
    FutureProvider.autoDispose<Uri?>((ref) {
      final account = ref.watch(
        sessionProvider.select((session) => session.value?.account.uuid),
      );
      return account == null
          ? null
          : ref.watch(authRepositoryProvider).signedInAvatar();
    });
