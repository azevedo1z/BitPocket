import 'package:dynamic_color/dynamic_color.dart';
import 'package:material_ui/material_ui.dart';

@immutable
class StatusColors extends ThemeExtension<StatusColors> {
  const new({
    required this.success,
    required this.failure,
    required this.warning,
    required this.running,
    required this.neutral,
    required this.merged,
  });

  static const light = StatusColors(
    success: Color(0xFF1A7F37),
    failure: Color(0xFFCF222E),
    warning: Color(0xFF9A6700),
    running: Color(0xFF0969DA),
    neutral: Color(0xFF6E7781),
    merged: Color(0xFF8250DF),
  );

  static const dark = StatusColors(
    success: Color(0xFF3FB950),
    failure: Color(0xFFF85149),
    warning: Color(0xFFD29922),
    running: Color(0xFF58A6FF),
    neutral: Color(0xFF8B949E),
    merged: Color(0xFFA371F7),
  );

  static StatusColors of(BuildContext context) =>
      Theme.of(context).extension<StatusColors>()!;

  final Color success;
  final Color failure;
  final Color warning;
  final Color running;
  final Color neutral;
  final Color merged;

  StatusColors harmonizedWith(Color color) => StatusColors(
    success: success.harmonizeWith(color),
    failure: failure.harmonizeWith(color),
    warning: warning.harmonizeWith(color),
    running: running.harmonizeWith(color),
    neutral: neutral.harmonizeWith(color),
    merged: merged.harmonizeWith(color),
  );

  @override
  StatusColors copyWith({
    Color? success,
    Color? failure,
    Color? warning,
    Color? running,
    Color? neutral,
    Color? merged,
  }) => StatusColors(
    success: success ?? this.success,
    failure: failure ?? this.failure,
    warning: warning ?? this.warning,
    running: running ?? this.running,
    neutral: neutral ?? this.neutral,
    merged: merged ?? this.merged,
  );

  @override
  StatusColors lerp(StatusColors? other, double t) {
    if (other == null) return this;
    return StatusColors(
      success: Color.lerp(success, other.success, t)!,
      failure: Color.lerp(failure, other.failure, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      running: Color.lerp(running, other.running, t)!,
      neutral: Color.lerp(neutral, other.neutral, t)!,
      merged: Color.lerp(merged, other.merged, t)!,
    );
  }
}
