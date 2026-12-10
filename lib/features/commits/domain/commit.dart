/// A commit as lists and the commit screen show it.
final class Commit {
  const new({
    required this.hash,
    required this.message,
    required this.author,
    required this.date,
  });

  final String hash;
  final String message;

  /// A display name, never an email address.
  final String author;
  final DateTime date;

  /// The first line of the message.
  String get title => message.split('\n').first.trim();

  String get shortHash => abbreviate(hash);
}

/// A hash as people quote it.
String abbreviate(String hash) => hash.length <= _shortHashLength
    ? hash
    : hash.substring(0, _shortHashLength);

const _shortHashLength = 7;

final class Branch {
  const new({required this.name, required this.head});

  final String name;

  /// Its latest commit; the message is not loaded with the list.
  final Commit head;
}

/// Part of a commit history; [next] asks for the part after it.
final class CommitPage {
  const new(this.commits, {this.next});

  final List<Commit> commits;

  /// Opaque: only the repository that gave it can use it.
  final String? next;
}

final _nameAndEmail = RegExp(r'^\s*(.*?)\s*<[^>]*>\s*$');

/// The name in git's `Name <email>` author line. The address is personal
/// data and is never shown.
String authorNameOf(String rawAuthor) =>
    _nameAndEmail.firstMatch(rawAuthor)?.group(1) ?? rawAuthor.trim();
