import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

/// Hands a text file to another app through the system share sheet, behind
/// an interface so screens stay testable and platform-neutral (P3).
abstract interface class TextFileSharer {
  Future<void> share({required String fileName, required String text});
}

class SystemTextFileSharer implements TextFileSharer {
  const new();

  @override
  Future<void> share({required String fileName, required String text}) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(utf8.encode(text), mimeType: 'text/plain')],
        fileNameOverrides: [fileName],
      ),
    );
  }
}

final textFileSharerProvider = Provider<TextFileSharer>(
  (ref) => const SystemTextFileSharer(),
);
