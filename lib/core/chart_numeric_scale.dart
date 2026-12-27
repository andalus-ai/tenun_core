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

  /// Resolves a finite, readable numeric domain from data and optional bounds.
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
    double lower = dataMin.isFinite ? dataMin : (dataMax.isFinite ? dataMax : 0.0);
    double upper = dataMax.isFinite ? dataMax : lower;
    if (lower > upper) {
      final swap = lower;
      lower = upper;
      upper = swap;
    }

    final hasMin = min != null && min.isFinite;
    final hasMax = max != null && max.isFinite;
    if (hasMin) lower = min!;
    if (hasMax) upper = max!;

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
    final safeCount = tickCount.clamp(2, 100).toInt();
    final roughInterval = safeSpan / (safeCount - 1);
    final interval = _niceInterval(
      roughInterval.isFinite && roughInterval > 0
          ? roughInterval
          : safeSpan / 5,
    );

    var resolvedMin = hasMin ? lower : _floorToInterval(lower, interval);
    var resolvedMax = hasMax ? upper : _ceilToInterval(upper, interval);

    if (!resolvedMin.isFinite || !resolvedMax.isFinite ||
        resolvedMin >= resolvedMax) {
      resolvedMin = lower;
      resolvedMax = upper;
    }
    if (resolvedMin == resolvedMax) {
      final fallbackPadding = _paddingFor(resolvedMin);
      resolvedMin -= fallbackPadding;
      resolvedMax += fallbackPadding;
    }

    final firstIndex = (resolvedMin / interval).ceil();
    final lastIndex = (resolvedMax / interval).floor();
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
        ..add(_clean(resolvedMin))
        ..add(_clean(resolvedMax));
    }

    return ChartNumericScale._(
      min: resolvedMin,
      max: resolvedMax,
      interval: interval,
      ticks: ticks,
    );
  }

  /// Maps a data value into the normalized [0, 1] axis interval.
  double normalize(double value) {
    if (!value.isFinite) return 0.5;
    final span = max - min;
    if (!span.isFinite || span == 0) return 0.5;
    final result = (value - min) / span;
    if (!result.isFinite) return value < min ? 0 : 1;
    return result.clamp(0.0, 1.0).toDouble();
  }

  /// Maps a normalized axis position back into data space.
  double denormalize(double position) {
    if (!position.isFinite) return min;
    final safePosition = position.clamp(0.0, 1.0).toDouble();
    return min + (max - min) * safePosition;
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

    final normalized = rough / magnitude;
    final nice = normalized <= 1
        ? 1.0
        : normalized <= 2
        ? 2.0
        : normalized <= 2.5
        ? 2.5
        : normalized <= 5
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
