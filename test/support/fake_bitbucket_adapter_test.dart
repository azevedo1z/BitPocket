import 'package:flutter_test/flutter_test.dart';

import 'fake_bitbucket_adapter.dart';

void main() {
  const body = {
    'pagelen': 10,
    'next': 'https://api.bitbucket.org/2.0/x?page=2',
    'values': [
      {
        'id': 1,
        'title': 'One',
        'author': {'uuid': '{a}', 'display_name': 'Ana'},
      },
    ],
  };

  test('a JSON response keeps only what the fields selector asks for, as '
      'Bitbucket does', () {
    final selected = FakeResponse.json(body)
        .selecting('next,values.id,values.author.uuid');

    expect(
      selected.body,
      '{"next":"https://api.bitbucket.org/2.0/x?page=2",'
      '"values":[{"id":1,"author":{"uuid":"{a}"}}]}',
    );
  });

  test('a path that stops at an object selects all of it', () {
    final selected = FakeResponse.json(body).selecting('values.author');

    expect(
      selected.body,
      '{"values":[{"author":{"uuid":"{a}","display_name":"Ana"}}]}',
    );
  });

  test(
    'without a selector, and for errors and text, the body is untouched',
    () {
      final error = FakeResponse.json({
        'error': {'message': 'No.'},
      }, status: 409);

      expect(FakeResponse.json(body).selecting(null).body, contains('pagelen'));
      expect(error.selecting('values.id').body, contains('No.'));
      expect(FakeResponse.text('+line').selecting('values.id').body, '+line');
    },
  );
}
