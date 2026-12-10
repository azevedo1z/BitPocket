import 'package:flutter_test/flutter_test.dart';

/// Pulls the list holding [target] down and pumps until the refresh
/// indicator has settled and called `onRefresh`.
Future<void> pullToRefresh(WidgetTester tester, Finder target) async {
  await tester.fling(target, const Offset(0, 400), 1000);
  for (var frame = 0; frame < 3; frame++) {
    await tester.pump(const Duration(seconds: 1));
  }
}
