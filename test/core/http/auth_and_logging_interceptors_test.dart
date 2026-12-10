import 'package:bitpocket/core/auth/credentials.dart';
import 'package:bitpocket/core/http/bitbucket_dio.dart';
import 'package:bitpocket/core/logging/app_logger.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_bitbucket_adapter.dart';
import '../../support/http_harness.dart';

void main() {
  late FakeBitbucketAdapter adapter;
  late AppLogger logger;
  late Dio dio;

  setUp(() {
    adapter = FakeBitbucketAdapter();
    logger = AppLogger();
    dio = createBitbucketDio(
      credentials: testCredentials,
      logger: logger,
      httpClientAdapter: adapter,
    );
  });

  group('auth interceptor', () {
    test('adds Basic credentials to API requests', () async {
      adapter.onJson('GET', 'user', <String, Object>{});

      await dio.get<Object?>('user');

      expect(
        adapter.requests.single.headers['Authorization'],
        testCredentials.basicAuthorization,
      );
    });

    test('never sends credentials to another host', () async {
      const signedLogUrl =
          'https://files.s3.amazonaws.com/log?X-Amz-Signature=x';
      adapter.on('GET', signedLogUrl, (_) => FakeResponse.text('log line'));

      await dio.get<Object?>(signedLogUrl);

      expect(adapter.requests.single.headers, isNot(contains('Authorization')));
    });
  });

  group('logging interceptor', () {
    test('logs method, path, status and duration only', () async {
      adapter.onJson('GET', 'repositories/ws?q=secret-query', {'body': 'code'});

      await dio.get<Object?>(
        'repositories/ws',
        queryParameters: {'q': 'secret-query'},
      );

      expect(logger.lines, hasLength(1));
      final line = logger.lines.single;
      expect(line, contains('GET /2.0/repositories/ws -> 200'));
      expect(line, isNot(contains('secret-query')));
      expect(line, isNot(contains('code')));
      expect(line, isNot(contains('Basic')));
    });

    test('logs failures with their status', () async {
      adapter.on('GET', 'user', (_) => FakeResponse.empty(404));

      await dio
          .get<Object?>('user')
          .catchError(
            (Object _) => Response<Object?>(requestOptions: RequestOptions()),
          );

      expect(logger.lines.single, contains('GET /2.0/user -> 404'));
    });
  });

  test('Credentials.toString does not reveal email or token', () {
    const credentials = Credentials(email: 'a@b.com', apiToken: 'xyz-token');

    expect(credentials.toString(), isNot(contains('a@b.com')));
    expect(credentials.toString(), isNot(contains('xyz-token')));
  });
}
