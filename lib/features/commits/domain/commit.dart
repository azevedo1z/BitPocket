final class Commit {
  const new({
    required this.hash,
    required this.message,
    required this.author,
    required this.date,
  });

  final String hash;
  final String message;

  final String author;
  final DateTime date;

  String get title => message.split('\n').first.trim();

  String get shortHash => abbreviate(hash);
}

String abbreviate(String hash) => hash.length <= _shortHashLength
    ? hash
    : hash.substring(0, _shortHashLength);

const _shortHashLength = 7;

final class Branch {
  const new({required this.name, required this.head});

  final String name;

  final Commit head;
}

final class CommitPage {
  const new(this.commits, {this.next});

  final List<Commit> commits;

  final String? next;
}

final _nameAndEmail = RegExp(r'^\s*(.*?)\s*<[^>]*>\s*$');

String authorNameOf(String rawAuthor) =>
    _nameAndEmail.firstMatch(rawAuthor)?.group(1) ?? rawAuthor.trim();
