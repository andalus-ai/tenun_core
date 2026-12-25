// Unified animation system for chart transitions.
//
// Provides:
//  - [ChartAnimationController]: manages entrance + update animations.
//  - [ChartAnimationPreset]: named presets (grow, fade, slide, morph).
//  - [AnimatedSeriesValue]: interpolates between old and new data frames.
//  - [ChartAnimationMixin]: drop-in mixin for [State] classes.
//
// Design principles:
//  - One [AnimationController] per chart — not one per series.
//  - Data morphing (old → new values) uses [Tween] + custom lerp,
//    so bar heights, line points and pie slices all animate smoothly
//    when the underlying data changes at runtime.
//  - Entrance animation plays once on first build.
//  - Data-change animation replays whenever the series data changes.

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:flutter/material.dart';

// ---------------------------------------------------------------------------
// ChartAnimationPreset
// ---------------------------------------------------------------------------

/// Named animation configuration for a chart.
class ChartAnimationPreset {
  final Duration duration;
  final Curve curve;
  final ChartAnimationType type;

  const ChartAnimationPreset({
    required this.duration,
    required this.curve,
    required this.type,
  });

  // ---- Built-ins ----

  /// Bars grow upward from the baseline (default for bar charts).
  static const ChartAnimationPreset grow = ChartAnimationPreset(
    duration: Duration(milliseconds: 600),
    curve: Curves.easeOutCubic,
    type: ChartAnimationType.grow,
  );

  /// Elements fade in from transparent (good for scatter / heatmap).
  static const ChartAnimationPreset fade = ChartAnimationPreset(
    duration: Duration(milliseconds: 500),
    curve: Curves.easeIn,
    type: ChartAnimationType.fade,
  );

  /// Line/area draws from left to right.
  static const ChartAnimationPreset draw = ChartAnimationPreset(
    duration: Duration(milliseconds: 800),
    curve: Curves.easeInOut,
    type: ChartAnimationType.draw,
  );

  /// Pie/donut sweeps the arc from 0°.
  static const ChartAnimationPreset sweep = ChartAnimationPreset(
    duration: Duration(milliseconds: 700),
    curve: Curves.easeOutBack,
    type: ChartAnimationType.sweep,
  );

  /// Data values morph from old to new when the series is updated.
  static const ChartAnimationPreset morph = ChartAnimationPreset(
    duration: Duration(milliseconds: 400),
    curve: Curves.easeInOut,
    type: ChartAnimationType.morph,
  );

  /// No animation.
  static const ChartAnimationPreset none = ChartAnimationPreset(
    duration: Duration.zero,
    curve: Curves.linear,
    type: ChartAnimationType.none,
  );

  /// Parses a preset for new/simple APIs, where omitted animation means static.
  ///
  /// [fromJson] intentionally retains its historical `grow` fallback for
  /// serialized-payload compatibility. Use this factory when absence should
  /// mean that animation was not requested.
  factory ChartAnimationPreset.fromJsonOrNone(Map<String, dynamic>? json) {
    if (json == null || json['type'] == null) return none;
    return ChartAnimationPreset.fromJson(json);
  }

  /// Parses a legacy serialized preset.
  ///
  /// A missing value historically selected [grow]. This behavior is retained
  /// so existing persisted chart configurations do not silently change.
  factory ChartAnimationPreset.fromJson(Map<String, dynamic>? json) {
    if (json == null) return grow;
    final typeStr = json['type']?.toString().toLowerCase() ?? 'grow';
    final type = switch (typeStr) {
      'fade' => ChartAnimationType.fade,
      'draw' => ChartAnimationType.draw,
      'sweep' => ChartAnimationType.sweep,
      'morph' => ChartAnimationType.morph,
      'none' => ChartAnimationType.none,
      _ => ChartAnimationType.grow,
    };
    final ms = (json['duration'] as int?) ?? 600;
    return ChartAnimationPreset(
      duration: Duration(milliseconds: ms),
      curve: Curves.easeOutCubic,
      type: type,
    );
  }
}

enum ChartAnimationType { grow, fade, draw, sweep, morph, none }

// ---------------------------------------------------------------------------
// ChartAnimationController
// ---------------------------------------------------------------------------

/// Manages entrance and data-update animations for one chart.
///
/// Attach to a [StatefulWidget] and call [forward()] in `initState`.
/// Listen via [addListener] — it calls the listener on every tick.
///
/// ```dart
/// late final _anim = ChartAnimationController(vsync: this);
///
/// @override
/// void initState() {
///   super.initState();
///   _anim.forward();
/// }
///
/// // In the painter, pass _anim.animation as CustomPainter(repaint: ...).
/// // The painter receives ticks without rebuilding the chart widget.
/// ```
class ChartAnimationController {
  final TickerProvider vsync;
  final ChartAnimationPreset preset;

  AnimationController? _ctrl;
  CurvedAnimation? _curved;
  bool _disposed = false;
  bool _paused = false;
  bool _resumeAfterPause = false;
  bool _hasStarted = false;
  Timer? _replayTimer;
  Completer<void>? _pendingReplayCompleter;

  /// Whether this instance owns a live Flutter animation controller/ticker.
  bool get hasController => _ctrl != null && !_disposed;

  /// Whether the preset requests actual motion.
  bool get isAnimationEnabled =>
      !_disposed &&
      preset.type != ChartAnimationType.none &&
      preset.duration > Duration.zero;

  ChartAnimationController({
    required this.vsync,
    this.preset = ChartAnimationPreset.grow,
  }) {
    // Resolve the static path before touching the TickerProvider. This is the
    // key Lite guarantee: disabled/zero-duration animation creates no ticker.
    if (preset.type == ChartAnimationType.none ||
        preset.duration <= Duration.zero) {
      return;
    }
    final controller = AnimationController(
      duration: preset.duration,
      vsync: vsync,
    );
    _ctrl = controller;
    _curved = CurvedAnimation(parent: controller, curve: preset.curve);
  }

  /// Whether this animation controller has been disposed.
  bool get isDisposed => _disposed;

  /// Current animation progress [0..1].
  double get progress => _curved?.value ?? 1.0;

  Animation<double> get animation =>
      _curved ?? const AlwaysStoppedAnimation<double>(1.0);

  /// The underlying controller for advanced integrations.
  ///
  /// Throws when the animation is static, because creating a placeholder
  /// controller would violate the zero-ticker guarantee.
  AnimationController get controller {
    final controller = _ctrl;
    if (controller == null) {
      throw StateError('This chart animation is static and has no controller.');
    }
    return controller;
  }

  bool get isCompleted => _disposed || _ctrl?.isCompleted != false;

  void addListener(VoidCallback cb) {
    if (_disposed) return;
    _ctrl?.addListener(cb);
  }

  void removeListener(VoidCallback cb) {
    if (_disposed) return;
    _ctrl?.removeListener(cb);
  }

  /// Play the entrance animation once from the beginning.
  Future<void> forward() {
    if (!isAnimationEnabled) {
      return Future.value();
    }
    _hasStarted = true;
    return _ctrl!.forward(from: 0);
  }

  /// Replay the animation (e.g., after data changes).
  ///
  /// A newer replay replaces any pending delayed replay. This bounds queued
  /// work when live data updates arrive faster than the animation can play.
  Future<void> replay({Duration? delay}) {
    if (!isAnimationEnabled || _paused) return Future<void>.value();
    _cancelPendingReplay();
    final wait = delay;
    if (wait == null || wait <= Duration.zero) return _startReplay();

    final completer = Completer<void>();
    _pendingReplayCompleter = completer;
    _replayTimer = Timer(wait, () {
      _replayTimer = null;
      if (identical(_pendingReplayCompleter, completer)) {
        _pendingReplayCompleter = null;
      }
      if (_disposed || _paused) {
        if (!completer.isCompleted) completer.complete();
        return;
      }
      _startReplay().then(
        (_) {
          if (!completer.isCompleted) completer.complete();
        },
        onError: (Object error, StackTrace stack) {
          if (!completer.isCompleted) completer.completeError(error, stack);
        },
      );
    });
    return completer.future;
  }

  Future<void> _startReplay() {
    if (!isAnimationEnabled || _paused) return Future<void>.value();
    _hasStarted = true;
    return _ctrl!.forward(from: 0);
  }

  void _cancelPendingReplay() {
    _replayTimer?.cancel();
    _replayTimer = null;
    final completer = _pendingReplayCompleter;
    _pendingReplayCompleter = null;
    if (completer != null && !completer.isCompleted) completer.complete();
  }

  /// Pause active motion and cancel any delayed replay while the chart is
  /// hidden or otherwise not useful to paint.
  void pause() {
    if (!isAnimationEnabled || _paused) return;
    // A requested animation can be paused before its first ticker callback.
    // Preserve that intent even if Flutter has not marked the ticker active yet.
    _resumeAfterPause =
        _ctrl!.isAnimating || (_hasStarted && !_ctrl!.isCompleted);
    _paused = true;
    _cancelPendingReplay();
    _ctrl!.stop(canceled: false);
  }

  /// Resume from the current progress only when motion was active at pause.
  Future<void> resume() {
    if (!isAnimationEnabled || !_paused || _disposed) {
      return Future<void>.value();
    }
    _paused = false;
    final shouldResume = _resumeAfterPause;
    _resumeAfterPause = false;
    if (!shouldResume) return Future<void>.value();

    // Restart from the preserved value with a fresh simulation. Reusing the
    // prior simulation after stop() can retain stale elapsed-time state and
    // produce negative elapsed durations when a paused ticker resumes.
    return _ctrl!.forward(from: _ctrl!.value);
  }

  void stop() {
    if (_disposed) return;
    _cancelPendingReplay();
    _resumeAfterPause = false;
    _hasStarted = false;
    _ctrl?.stop();
  }

  void reset() {
    if (_disposed) return;
    _cancelPendingReplay();
    _resumeAfterPause = false;
    _hasStarted = false;
    _ctrl?.reset();
  }

  void dispose() {
    if (_disposed) return;
    _cancelPendingReplay();
    _disposed = true;
    _curved?.dispose();
    _ctrl?.dispose();
    _curved = null;
    _ctrl = null;
  }
}

// ---------------------------------------------------------------------------
// AnimatedSeriesValue — interpolates old→new data for morph animation
// ---------------------------------------------------------------------------

/// Holds the current interpolated state between [oldValues] and [newValues].
///
/// Painters read [currentValues] rather than raw data during a morph animation.
///
/// ```dart
/// final animated = AnimatedSeriesValue(
///   oldValues: previousData,
///   newValues: currentData,
/// );
///
/// // In paint():
/// final vals = animated.evaluate(animProgress);
/// for (int i = 0; i < vals.length; i++) {
///   _drawBar(i, vals[i]);
/// }
/// ```
class AnimatedSeriesValue {
  final List<double> oldValues;
  final List<double> newValues;

  const AnimatedSeriesValue({required this.oldValues, required this.newValues});

  /// Interpolated values at [t] in [0..1].
  List<double> evaluate(double t) {
    final len = math.max(oldValues.length, newValues.length);
    return List.generate(len, (i) {
      final from = i < oldValues.length ? oldValues[i] : 0.0;
      final to = i < newValues.length ? newValues[i] : 0.0;
      return _lerp(from, to, t);
    });
  }

  static double _lerp(double a, double b, double t) => a + (b - a) * t;
}

// ---------------------------------------------------------------------------
// PathAnimator — draws a partial Path for line/draw animation
// ---------------------------------------------------------------------------

/// Reusable path-metric snapshot for repeated partial-path painting.
///
/// A [Path] should be treated as immutable while cached. If it is mutated in
/// place, call [invalidate] before the next draw. Replacing the Path object
/// automatically refreshes the cached metrics.
class PathAnimationCache {
  Path? _path;
  List<PathMetric> _metrics = const [];
  int _metricsComputationCount = 0;

  /// Number of times path metrics have been materialized by this cache.
  int get metricsComputationCount => _metricsComputationCount;

  /// Number of cached contours for the current path.
  int get contourCount => _metrics.length;

  /// Returns cached contour metrics, computing them once per Path identity.
  List<PathMetric> metricsFor(Path path) {
    if (!identical(_path, path)) {
      _path = path;
      _metrics = path.computeMetrics().toList(growable: false);
      _metricsComputationCount++;
    }
    return _metrics;
  }

  /// Invalidates cached metrics, including after in-place path mutation.
  void invalidate() {
    _path = null;
    _metrics = const [];
  }
}

/// Draws the first [progress] fraction of [path] onto [canvas].
///
/// Used for the "draw" animation type where a line is drawn left-to-right.
class PathAnimator {
  /// Draw [progress] (0..1) fraction of [path] using [paint].
  ///
  /// Supply [cache] when the same immutable path is drawn over multiple
  /// animation frames. Without it, metrics are computed for this call only.
  static void drawPartial(
    Canvas canvas,
    Path path,
    Paint paint,
    double progress, {
    bool reverse = false,
    PathAnimationCache? cache,
  }) {
    if (progress <= 0) return;
    if (progress >= 1) {
      canvas.drawPath(path, paint);
      return;
    }

    final metrics =
        cache?.metricsFor(path) ??
        path.computeMetrics().toList(growable: false);
    final iterable = reverse ? metrics.reversed : metrics;
    for (final metric in iterable) {
      final len = metric.length * progress;
      final partial = reverse
          ? metric.extractPath(metric.length - len, metric.length)
          : metric.extractPath(0, len);
      canvas.drawPath(partial, paint);
    }
  }
}

// ---------------------------------------------------------------------------
// SweepAnimator — for pie / donut / gauge entrance
// ---------------------------------------------------------------------------

/// Constrains an arc sweep to [progress] * fullSweep.
class SweepAnimator {
  /// Returns the sweep angle for [progress] of [fullSweepRadians].
  static double sweepAngle(double progress, double fullSweepRadians) {
    return fullSweepRadians * progress.clamp(0.0, 1.0);
  }
}

// ---------------------------------------------------------------------------
// ChartAnimationMixin — drop-in for State<T> with TickerProviderStateMixin
// ---------------------------------------------------------------------------

/// Mixin for [State] classes that adds one-line chart animation.
///
/// ```dart
/// class _BarChartState extends State<BarChartWidget>
///     with TickerProviderStateMixin, ChartAnimationMixin {
///
///   @override
///   ChartAnimationPreset get animPreset => ChartAnimationPreset.grow;
///
///   @override
///   void initState() {
///     super.initState();
///     initAnimation();   // sets up controller; no State.setState tick loop
///   }
///
///   @override
///   void dispose() {
///     disposeAnimation();
///     super.dispose();
///   }
/// }
/// ```
mixin ChartAnimationMixin<T extends StatefulWidget> on State<T>
    implements TickerProvider {
  ChartAnimationController? _chartAnimCtrl;
  bool _chartAnimationInitialized = false;

  /// Override with an explicit preset to opt into motion.
  ChartAnimationPreset get animPreset => ChartAnimationPreset.none;

  /// The current animation progress [0..1] — read this in painters.
  double get animProgress => _chartAnimCtrl?.progress ?? 1.0;

  Animation<double> get chartAnimation =>
      _chartAnimCtrl?.animation ?? const AlwaysStoppedAnimation<double>(1.0);

  /// Listenable for CustomPainter(repaint: animationRepaint).
  ///
  /// Static mode returns a constant animation and allocates no ticker/listener.
  Listenable get animationRepaint => chartAnimation;

  void initAnimation() {
    if (_chartAnimationInitialized) return;
    _chartAnimationInitialized = true;
    final preset = animPreset;
    if (preset.type == ChartAnimationType.none ||
        preset.duration <= Duration.zero) {
      // Do not even allocate the wrapper/controller for the default Lite path.
      return;
    }
    final controller = ChartAnimationController(vsync: this, preset: preset);
    _chartAnimCtrl = controller;
    controller.forward();
  }

  Future<void> replayAnimation({Duration? delay}) {
    final controller = _chartAnimCtrl;
    if (!_chartAnimationInitialized ||
        controller == null ||
        controller.isDisposed) {
      return Future<void>.value();
    }
    return controller.replay(delay: delay);
  }

  /// Call when the chart becomes hidden/offscreen; resumes with [resumeAnimation].
  void pauseAnimation() => _chartAnimCtrl?.pause();

  /// Resume a previously active animation after the chart becomes visible.
  void resumeAnimation() => _chartAnimCtrl?.resume();

  void disposeAnimation() {
    if (!_chartAnimationInitialized) return;
    _chartAnimCtrl?.dispose();
    _chartAnimCtrl = null;
    _chartAnimationInitialized = false;
  }
}

// ---------------------------------------------------------------------------
// StaggeredAnimationBuilder — staggers multiple series
// ---------------------------------------------------------------------------

/// Builds a list of [Animation<double>] values where each series starts
/// [staggerMs] milliseconds after the previous, creating a cascade effect.
///
/// ```dart
/// final animations = StaggeredAnimationBuilder.build(
///   controller: animCtrl,
///   seriesCount: 3,
///   staggerMs: 80,
///   curve: Curves.easeOutCubic,
/// );
///
/// // In paint():
/// for (int s = 0; s < series.length; s++) {
///   final progress = animations[s].value;
///   _drawSeries(s, progress);
/// }
/// ```
class StaggeredAnimationBuilder {
  static List<Animation<double>> build({
    required AnimationController controller,
    required int seriesCount,
    int staggerMs = 60,
    Curve curve = Curves.easeOutCubic,
  }) {
    if (seriesCount == 0) return [];
    final totalMs = controller.duration?.inMilliseconds ?? 600;
    final stepFrac = staggerMs / totalMs;

    return List.generate(seriesCount, (i) {
      final start = (i * stepFrac).clamp(0.0, 0.8);
      final end = (start + (1.0 - start * 0.3)).clamp(start + 0.1, 1.0);
      return CurvedAnimation(
        parent: controller,
        curve: Interval(start, end, curve: curve),
      );
    });
  }
}
