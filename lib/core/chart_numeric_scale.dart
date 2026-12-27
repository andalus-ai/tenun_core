import 'dart:math' as math;

/// Immutable, resolved numeric axis domain and its major ticks.
///
/// This class is renderer-neutral: chart painters can use [min], [max],
/// [interval], and [ticks] without implementing their own scale arithmetic.
class ChartNumericScale {
  final double min;
  final double max;
  final double interval;
  final List<double> ticks;

  ChartNumericScale._({
    required this.min,
    required this.max,
    required this.interval,
    required List<double> ticks,
  }) : ticks = List<double>.unmodifiable(ticks);

  /// Resolves a finite, readable numeric domain and its major ticks.
  ///
  /// Explicit bounds are preserved. Automatically derived bounds are rounded
  /// outward to a 1 / 2 / 2.5 / 5 / 10 interval. The requested tick count is a
  /// target; the final count may differ to keep the interval readable.
  factory ChartNumericScale.resolve({
    required double dataMin,
    required double dataMax,
    double? min,
    double? max,
    int tickCount = 5,
    bool includeZero = false,
  }) {
    final bounds = _resolveBounds(
      dataMin: dataMin,
      dataMax: dataMax,
      min: min,
      max: max,
      tickCount: tickCount,
      includeZero: includeZero,
    );
    final ticks = _generateTicks(bounds.min, bounds.max, bounds.interval);

    return ChartNumericScale._(
      min: bounds.min,
      max: bounds.max,
      interval: bounds.interval,
      ticks: ticks,
    );
  }

  /// Normalizes a value without allocating a tick list.
  ///
  /// This compatibility helper is useful when a caller only needs a single
  /// mapping. Renderers should resolve [ChartNumericScale] once per layout or
  /// data revision and reuse its [normalize] method for repeated points.
  static double normalizeValue({
    required double value,
    required double dataMin,
    required double dataMax,
    double? min,
    double? max,
    int tickCount = 5,
    bool includeZero = false,
  }) {
    if (!value.isFinite) return 0.5;
    final bounds = _resolveBounds(
      dataMin: dataMin,
      dataMax: dataMax,
      min: min,
      max: max,
      tickCount: tickCount,
      includeZero: includeZero,
    );
    return _normalize(value, bounds.min, bounds.max);
  }

  /// Maps a data value into the normalized [0, 1] axis interval.
  double normalize(double value) => _normalize(value, min, max);

  /// Maps a normalized axis position back into data space.
  double denormalize(double position) {
    if (!position.isFinite) return min;
    final safePosition = position.clamp(0.0, 1.0).toDouble();
    // Weighted interpolation avoids overflowing max - min for domains that
    // span large negative and positive finite values.
    return min * (1 - safePosition) + max * safePosition;
  }

  static double _normalize(double value, double min, double max) {
    if (!value.isFinite) return 0.5;
    final span = max - min;
    final numerator = value - min;
    final normalized = span.isFinite && numerator.isFinite
        ? numerator / span
        : (value / 2 - min / 2) / (max / 2 - min / 2);
    if (!normalized.isFinite) return value < min ? 0 : 1;
    return normalized.clamp(0.0, 1.0).toDouble();
  }

  static ({double min, double max, double interval}) _resolveBounds({
    required double dataMin,
    required double dataMax,
    double? min,
    double? max,
    required int tickCount,
    required bool includeZero,
  }) {
    double lower = dataMin.isFinite
        ? dataMin
        : (dataMax.isFinite ? dataMax : 0.0);
    double upper = dataMax.isFinite ? dataMax : lower;
    if (lower > upper) {
      final swap = lower;
      lower = upper;
      upper = swap;
    }

    final hasMin = min != null && min.isFinite;
    final hasMax = max != null && max.isFinite;
    if (hasMin) lower = min;
    if (hasMax) upper = max;

    if (hasMin && !hasMax && lower >= upper) {
      upper = lower + _paddingFor(lower);
    } else if (hasMax && !hasMin && upper <= lower) {
      lower = upper - _paddingFor(upper);
    } else if (hasMin && hasMax && lower > upper) {
      final swap = lower;
      lower = upper;
      upper = swap;
    }

    if (includeZero) {
      if (!hasMin && lower > 0) lower = 0;
      if (!hasMax && upper < 0) upper = 0;
    }

    if (lower == upper) {
      final padding = _paddingFor(lower);
      lower -= padding;
      upper += padding;
    }

    final span = upper - lower;
    final magnitude = math.max(lower.abs(), upper.abs()).toDouble();
    final safeSpan = span.isFinite && span > 0
        ? span
        : (magnitude > 0 ? magnitude : 1.0);
    final safeCount = tickCount.clamp(2, 1000).toInt();
    final roughInterval = safeSpan / (safeCount - 1);
    final interval = _niceInterval(
      roughInterval.isFinite && roughInterval > 0
          ? roughInterval
          : safeSpan / 5,
    );

    var resolvedMin = hasMin ? lower : _floorToInterval(lower, interval);
    var resolvedMax = hasMax ? upper : _ceilToInterval(upper, interval);

    if (!resolvedMin.isFinite ||
        !resolvedMax.isFinite ||
        resolvedMin >= resolvedMax) {
      resolvedMin = lower;
      resolvedMax = upper;
    }
    if (resolvedMin == resolvedMax) {
      final fallbackPadding = _paddingFor(resolvedMin);
      resolvedMin -= fallbackPadding;
      resolvedMax += fallbackPadding;
    }

    return (min: resolvedMin, max: resolvedMax, interval: interval);
  }

  static List<double> _generateTicks(double min, double max, double interval) {
    final firstIndex = (min / interval).ceil();
    final lastIndex = (max / interval).floor();
    final resolvedTickCount = lastIndex - firstIndex + 1;
    final ticks = <double>[];
    if (resolvedTickCount > 0 && resolvedTickCount <= 1000) {
      for (var index = firstIndex; index <= lastIndex; index++) {
        final tick = _clean(index * interval);
        if (tick.isFinite) ticks.add(tick);
      }
    }

    if (ticks.isEmpty) {
      ticks
        ..add(_clean(min))
        ..add(_clean(max));
    }
    return ticks;
  }

  static double _paddingFor(double value) {
    final padding = value.abs() * 0.05;
    return padding.isFinite && padding > 0 ? padding : 1.0;
  }

  static double _niceInterval(double rough) {
    if (!rough.isFinite || rough <= 0) return 1;
    final exponent = (math.log(rough) / math.ln10).floor();
    final magnitude = math.pow(10, exponent).toDouble();
    if (!magnitude.isFinite || magnitude == 0) return rough;

    // Floating-point division can turn an exact boundary such as
    // 0.01 / 0.01 into 1.0000000000000009. Compare with a small relative
    // tolerance so representational noise does not promote the interval.
    final normalized = rough / magnitude;
    const tolerance = 1e-12;
    final nice = normalized <= 1.0 + tolerance
        ? 1.0
        : normalized <= 2.0 + tolerance
        ? 2.0
        : normalized <= 2.5 + tolerance
        ? 2.5
        : normalized <= 5.0 + tolerance
        ? 5.0
        : 10.0;
    final result = nice * magnitude;
    return result.isFinite && result > 0 ? result : rough;
  }

  static double _floorToInterval(double value, double interval) {
    final result = (value / interval).floorToDouble() * interval;
    return _clean(result.isFinite ? result : value);
  }

  static double _ceilToInterval(double value, double interval) {
    final result = (value / interval).ceilToDouble() * interval;
    return _clean(result.isFinite ? result : value);
  }

  static double _clean(double value) {
    if (!value.isFinite || value == 0) return value;
    return double.parse(value.toStringAsPrecision(15));
  }
}
