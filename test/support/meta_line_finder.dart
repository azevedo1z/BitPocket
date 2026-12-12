import 'package:bitpocket/core/widgets/meta_line.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Finder findMetaLine(List<String> parts) => find.byWidgetPredicate(
  (widget) =>
      widget is MetaLine &&
      listEquals([
        for (final part in widget.parts)
          switch (part) {
            Text(:final data) => data,
            IdText(:final id) => id,
            _ => null,
          },
      ], parts),
  description: 'meta line ${parts.join(' | ')}',
);
