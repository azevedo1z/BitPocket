import 'package:bitpocket/core/http/link_dtos.dart';
import 'package:bitpocket/core/theme/avatar_colors.dart';
import 'package:bitpocket/core/widgets/avatar.dart';
import 'package:bitpocket/features/pull_requests/data/pull_request_dtos.dart';
import 'package:bitpocket/features/repositories/data/repository_dtos.dart';
import 'package:bitpocket/features/repositories/domain/repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('initials', () {
    for (final (name, initials) in [
      ('Ana de Souza', 'AS'),
      ('ana', 'A'),
      ('  Rui   Lima ', 'RL'),
      ('mobile_design_system', 'MS'),
      ('web-app', 'WA'),
      ('Élcio Ávila', 'ÉÁ'),
      ('', '?'),
    ]) {
      test('"$name" is $initials', () {
        expect(Avatar.initialsOf(name), initials);
      });
    }
  });

  test(
    'the color comes from the name alone, so it is the same on every run',
    () {
      expect(
        AvatarColors.light.forName('Ana Author'),
        AvatarColors.light.pairs[1],
      );
      expect(
        AvatarColors.light.forName('Rui Lima'),
        AvatarColors.light.pairs[3],
      );
    },
  );

  testWidgets('without a picture it shows the initials', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Avatar(name: 'Ana Author')),
    );

    expect(find.text('AA'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('a screen reader does not read the initials', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      const MaterialApp(home: Avatar(name: 'Ana Author')),
    );

    expect(find.text('AA'), findsOneWidget);
    expect(find.bySemanticsLabel('AA'), findsNothing);
    semantics.dispose();
  });

  testWidgets('a picture that cannot be fetched falls back to the initials', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Avatar(
          name: 'Ana Author',
          image: Uri.parse('https://avatars.example.com/ana.png'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('AA'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('the picture address from the API', () {
    Uri? avatarOf(String? href) => AvatarLinksDto.fromJson({
      'avatar': {'href': ?href},
    }).avatarUri;

    test('is kept when it is https', () {
      expect(
        avatarOf('https://avatars.example.com/a.png'),
        Uri.parse('https://avatars.example.com/a.png'),
      );
    });

    for (final href in [
      'http://avatars.example.com/a.png',
      'data:x',
      '',
      null,
    ]) {
      test('is dropped when it is "$href"', () {
        expect(avatarOf(href), isNull);
      });
    }

    test('reaches a pull request author', () {
      final author = UserRefDto.fromJson({
        'uuid': '{u}',
        'display_name': 'Ana Author',
        'links': {
          'avatar': {'href': 'https://avatars.example.com/ana.png'},
        },
      }).toEntity();

      expect(author.avatar, Uri.parse('https://avatars.example.com/ana.png'));
    });

    test('reaches a repository', () {
      final repository = RepositoryDto.fromJson({
        'name': 'Web App',
        'full_name': 'acme/web-app',
        'links': {
          'avatar': {'href': 'https://avatars.example.com/web-app.png'},
        },
      }).toEntity(const Workspace(slug: 'acme'));

      expect(
        repository.avatar,
        Uri.parse('https://avatars.example.com/web-app.png'),
      );
    });

    test('is absent when the API sends no links', () {
      final author = UserRefDto.fromJson({
        'uuid': '{u}',
        'display_name': 'Ana Author',
      }).toEntity();

      expect(author.avatar, isNull);
    });
  });
}
