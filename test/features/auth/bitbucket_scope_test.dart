import 'package:bitpocket/features/auth/domain/bitbucket_scope.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final everyScope = {for (final s in BitbucketScope.values) s.apiName};

  test('nothing is missing when every scope is granted', () {
    expect(BitbucketScope.missingFrom(everyScope), isEmpty);
  });

  test('lists the scopes the token lacks', () {
    final granted = everyScope.difference({'read:pipeline:bitbucket'});

    expect(BitbucketScope.missingFrom(granted), [BitbucketScope.readPipeline]);
  });

  test('extra scopes do not matter', () {
    expect(
      BitbucketScope.missingFrom({...everyScope, 'read:wiki:bitbucket'}),
      isEmpty,
    );
  });

  test('an unknown grant (no header) is not treated as missing scopes', () {
    expect(BitbucketScope.missingFrom(null), isEmpty);
  });
}
