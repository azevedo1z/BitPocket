import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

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
