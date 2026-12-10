import 'package:bitpocket/core/http/http_providers.dart';
import 'package:bitpocket/features/auth/data/bitbucket_auth_repository.dart';
import 'package:bitpocket/features/auth/domain/auth_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => BitbucketAuthRepository(
    ref.watch(coordinatorFactoryProvider),
    () => ref.read(requestCoordinatorProvider),
  ),
);
