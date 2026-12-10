import 'package:bitpocket/core/domain/repository_ref.dart';

String repositoryPath(RepositoryRef repository) =>
    'repositories/${Uri.encodeComponent(repository.workspace)}/'
    '${Uri.encodeComponent(repository.slug)}';
