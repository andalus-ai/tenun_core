import 'package:flutter_test/flutter_test.dart';
import 'package:tenun_core/core/chart_axis_config.dart';
import 'package:tenun_core/core/chart_numeric_scale.dart';

void main() {
  group('ChartNumericScale', () {
    test('creates readable ticks and an outward-rounded domain', () {
      final scale = ChartNumericScale.resolve(
        dataMin: 1,
        dataMax: 9,
        tickCount: 5,
      );

      expect(scale.min, 0);
      expect(scale.max, 10);
      expect(scale.interval, 2);
      expect(scale.ticks, [0, 2, 4, 6, 8, 10]);
    });

    test('supports small fractional ranges without rounding to integers', () {
      final scale = ChartNumericScale.resolve(
        dataMin: 0.18,
        dataMax: 0.22,
        tickCount: 5,
      );

      expect(scale.min, closeTo(0.18, 1e-12));
      expect(scale.max, closeTo(0.22, 1e-12));
      expect(scale.interval, closeTo(0.01, 1e-12));
      expect(scale.ticks, [0.18, 0.19, 0.2, 0.21, 0.22]);
      expect(scale.normalize(0.2), closeTo(0.5, 1e-12));
    });

    test('supports negative-only and mixed-sign domains', () {
      final negative = ChartNumericScale.resolve(
        dataMin: -9,
        dataMax: -1,
      );
      expect(negative.min, -10);
      expect(negative.max, 0);
      expect(negative.ticks.first, -10);
      expect(negative.ticks.last, 0);

      final mixed = ChartNumericScale.resolve(
        dataMin: -3.2,
        dataMax: 7.1,
      );
      expect(mixed.min, lessThanOrEqualTo(-3.2));
      expect(mixed.max, greaterThanOrEqualTo(7.1));
    });

    test('preserves explicit bounds and generates ticks inside them', () {
      final scale = ChartNumericScale.resolve(
        dataMin: 1.2,
        dataMax: 8.8,
        min: 1,
        max: 9,
      );

      expect(scale.min, 1);
      expect(scale.max, 9);
      expect(scale.ticks, everyElement(inInclusiveRange(1, 9)));
    });

    test('expands constant data into a useful finite domain', () {
      final zero = ChartNumericScale.resolve(dataMin: 0, dataMax: 0);
      expect(zero.min, lessThan(0));
      expect(zero.max, greaterThan(0));
      expect(zero.normalize(0), closeTo(0.5, 1e-12));

      final fraction = ChartNumericScale.resolve(
        dataMin: 0.18,
        dataMax: 0.18,
      );
      expect(fraction.min, lessThan(0.18));
      expect(fraction.max, greaterThan(0.18));
      expect(fraction.min.isFinite, isTrue);
      expect(fraction.max.isFinite, isTrue);
    });

    test('handles non-finite and missing data safely', () {
      final empty = ChartNumericScale.resolve(
        dataMin: double.nan,
        dataMax: double.infinity,
      );
      expect(empty.min.isFinite, isTrue);
      expect(empty.max.isFinite, isTrue);
      expect(empty.min, lessThan(empty.max));

      final partial = ChartNumericScale.resolve(
        dataMin: double.nan,
        dataMax: 12,
      );
      expect(partial.min.isFinite, isTrue);
      expect(partial.max.isFinite, isTrue);
    });

    test('supports optional zero inclusion without overriding explicit bounds', () {
      final positive = ChartNumericScale.resolve(
        dataMin: 3,
        dataMax: 8,
        includeZero: true,
      );
      expect(positive.min, 0);

      final explicit = ChartNumericScale.resolve(
        dataMin: 3,
        dataMax: 8,
        min: 2,
        includeZero: true,
      );
      expect(explicit.min, 2);
    });

    test('normalizes and denormalizes consistently', () {
      final scale = ChartNumericScale.resolve(
        dataMin: -4,
        dataMax: 12,
      );

      for (final value in [-4.0, 0.0, 6.0, 12.0]) {
        expect(
          scale.denormalize(scale.normalize(value)),
          closeTo(value, 1e-10),
        );
      }
      expect(scale.normalize(double.nan), 0.5);
      expect(scale.denormalize(double.nan), scale.min);
    });

    test('handles explicit bounds outside the observed data extent', () {
      final lower = ChartNumericScale.resolve(
        dataMin: 2,
        dataMax: 8,
        min: 10,
      );
      expect(lower.min, 10);
      expect(lower.max, greaterThan(10));

      final upper = ChartNumericScale.resolve(
        dataMin: 2,
        dataMax: 8,
        max: -2,
      );
      expect(upper.max, -2);
      expect(upper.min, lessThan(-2));
    });

    test('maps very wide finite domains without overflow', () {
      final scale = ChartNumericScale.resolve(
        dataMin: -1.7e308,
        dataMax: 1.7e308,
      );
      expect(scale.normalize(0), closeTo(0.5, 1e-12));
      expect(
        scale.denormalize(0.5),
        closeTo(0, 1e-12),
      );
    });

    test('returns immutable ticks', () {
      final scale = ChartNumericScale.resolve(dataMin: 0, dataMax: 10);
      expect(() => scale.ticks.add(11), throwsUnsupportedError);
    });
  });

  group('ChartAxisConfig numeric integration', () {
    test('uses the resolved domain for both ticks and normalization', () {
      const axis = ChartAxisConfig.linear(tickCount: 5);
      final ticks = axis.computeTicks(0.18, 0.22);

      expect(ticks, [0.18, 0.19, 0.2, 0.21, 0.22]);
      expect(axis.normalize(0.2, 0.18, 0.22), closeTo(0.5, 1e-12));
      expect(
        ChartNumericScale.normalizeValue(
          value: 0.2,
          dataMin: 0.18,
          dataMax: 0.22,
        ),
        closeTo(0.5, 1e-12),
      );
    });

    test('keeps category and logarithmic axis behavior available', () {
      const category = ChartAxisConfig.category(
        categories: ['A', 'B', 'C'],
      );
      expect(category.computeTicks(0, 2), [0, 1, 2]);
      expect(category.formatTick(1), 'B');

      const logarithmic = ChartAxisConfig.log();
      expect(logarithmic.computeTicks(1, 100), [1, 10, 100]);
    });

    test('keeps axis JSON schema stable', () {
      const axis = ChartAxisConfig.linear(min: 0, max: 100, tickCount: 6);
      final restored = ChartAxisConfig.fromJson(axis.toJson());

      expect(restored.min, 0);
      expect(restored.max, 100);
      expect(restored.tickCount, 6);
      expect(restored.scaleType, AxisScaleType.linear);
    });
  });
}
