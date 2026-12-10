import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

typedef Clock = DateTime Function();

final clockProvider = Provider<Clock>((ref) => DateTime.now);

DateTime currentTime(BuildContext context) =>
    ProviderScope.containerOf(context).read(clockProvider)();
