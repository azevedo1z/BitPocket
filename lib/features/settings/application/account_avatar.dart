import 'package:bitpocket/core/http/http_providers.dart';
import 'package:bitpocket/core/http/link_dtos.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const accountAvatarFields = 'links.avatar.href';

final FutureProvider<Uri?> accountAvatarProvider =
    FutureProvider.autoDispose<Uri?>((ref) async {
      final user = await ref
          .watch(requestCoordinatorProvider)
          .getJson('user', query: {'fields': accountAvatarFields});
      final links = user['links'];
      return links is Map<String, dynamic>
          ? AvatarLinksDto.fromJson(links).avatarUri
          : null;
    });
