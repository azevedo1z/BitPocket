import 'package:bitpocket/core/domain/repository_ref.dart';

/// `repositories/{workspace}/{slug}` with both segments encoded.
String repositoryPath(RepositoryRef repository) =>
    'repositories/${Uri.encodeComponent(repository.workspace)}/'
    '${Uri.encodeComponent(repository.slug)}';
