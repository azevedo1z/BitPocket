enum BitbucketScope {
  readUser('read:user:bitbucket'),
  readWorkspace('read:workspace:bitbucket'),
  readRepository('read:repository:bitbucket'),
  readPullRequest('read:pullrequest:bitbucket'),
  writePullRequest('write:pullrequest:bitbucket'),
  readPipeline('read:pipeline:bitbucket');

  new(this.apiName);

  final String apiName;

  static List<BitbucketScope> missingFrom(Set<String>? granted) =>
      granted == null
      ? const []
      : [
          for (final scope in values)
            if (!granted.contains(scope.apiName)) scope,
        ];
}
