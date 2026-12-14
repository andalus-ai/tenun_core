import 'package:flutter/foundation.dart';

import 'chart_animation_system.dart';

/// Binds an optional visibility signal to an enabled chart animation.
///
/// A false value pauses the animation without resetting its progress; a true
/// value resumes only if the animation was running when paused. The binding
/// does not create an animation controller and should only be created for an
/// already-enabled animation.
///
/// Visibility is intentionally supplied by the host application. This keeps
/// Tenun free of a mandatory visibility-detection dependency and lets
/// dashboards, slivers, tabs, and custom viewports choose their own policy.
///
/// If a renderer also observes [TickerMode], it must combine both conditions
/// before resuming motion. A chart must never resume while either lifecycle
/// boundary says it is inactive.
class ChartAnimationVisibilityBinding {
  final ValueListenable<bool> visibility;
  ChartAnimationController _animation;
  bool _disposed = false;

  ChartAnimationVisibilityBinding({
    required this.visibility,
    required ChartAnimationController animation,
  }) : _animation = animation {
    visibility.addListener(_handleVisibilityChanged);
    _applyVisibility();
  }

  /// Rebinds when a renderer replaces its animation controller.
  ///
  /// The previous controller is not disposed; ownership remains with the
  /// renderer. The new controller is immediately synchronized to visibility.
  void updateAnimation(ChartAnimationController animation) {
    if (_disposed || identical(_animation, animation)) return;
    _animation = animation;
    _applyVisibility();
  }

  void _handleVisibilityChanged() => _applyVisibility();

  void _applyVisibility() {
    if (_disposed || !_animation.isAnimationEnabled) return;
    if (visibility.value) {
      _animation.resume();
    } else {
      _animation.pause();
    }
  }

  /// Stops listening. The animation controller remains renderer-owned.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    visibility.removeListener(_handleVisibilityChanged);
  }
}
