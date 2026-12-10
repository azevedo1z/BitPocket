import 'package:bitpocket/core/routing/app_routes.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class BackArrow extends StatelessWidget {
  const new({required this.parent, super.key});

  final AppRoute parent;

  @override
  Widget build(BuildContext context) => BackButton(
    onPressed: () =>
        context.canPop() ? context.pop() : context.go(parent.location),
  );
}
