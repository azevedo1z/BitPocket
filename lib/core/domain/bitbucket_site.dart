const _bitbucketDomain = 'bitbucket.org';

bool isBitbucketHost(String host) {
  final name = host.toLowerCase();
  return name == _bitbucketDomain || name.endsWith('.$_bitbucketDomain');
}
