import 'package:bitpocket/core/http/http_providers.dart';
import 'package:bitpocket/features/pipelines/data/bitbucket_pipeline_repository.dart';
import 'package:bitpocket/features/pipelines/domain/pipeline_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final pipelineRepositoryProvider = Provider<PipelineRepository>(
  (ref) => BitbucketPipelineRepository(
    ref.watch(pageIteratorProvider),
    ref.watch(requestCoordinatorProvider),
  ),
);
