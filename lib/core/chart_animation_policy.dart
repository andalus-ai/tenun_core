import 'package:flutter/widgets.dart';

import 'chart_animation_system.dart';

/// Resolves a chart's requested animation against platform accessibility policy.
///
/// Reduced motion is authoritative: a chart-level request cannot override the
/// platform's request to minimize animations. Returning [ChartAnimationPreset.none]
/// lets renderers take their existing zero-controller static path.
class ChartAnimationPolicy {
  const ChartAnimationPolicy._();

  static ChartAnimationPreset resolvePreset({
    required ChartAnimationPreset requested,
    required bool disableAnimations,
  }) {
    if (disableAnimations ||
        requested.type == ChartAnimationType.none ||
        requested.duration <= Duration.zero) {
      return ChartAnimationPreset.none;
    }
    return requested;
  }

  /// Convenience resolver for widgets that have a BuildContext.
  static ChartAnimationPreset resolveForContext(
    BuildContext context, {
    required ChartAnimationPreset requested,
  }) {
    return resolvePreset(
      requested: requested,
      disableAnimations:
          MediaQuery.maybeOf(context)?.disableAnimations ?? false,
    );
  }
}
