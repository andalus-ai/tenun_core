import 'package:flutter_test/flutter_test.dart';
import 'package:tenun_core/core/monitoring_metric.dart';

void main() {
  group('MetricThresholds', () {
    test('classifies healthy, warning, and critical values', () {
      final thresholds = MetricThresholds(
        warningLow: 20,
        warningHigh: 80,
        criticalLow: 10,
        criticalHigh: 90,
      );

      expect(thresholds.evaluate(50), MonitoringStatus.healthy);
      expect(thresholds.evaluate(20), MonitoringStatus.warning);
      expect(thresholds.evaluate(85), MonitoringStatus.warning);
      expect(thresholds.evaluate(10), MonitoringStatus.critical);
      expect(thresholds.evaluate(95), MonitoringStatus.critical);
    });

    test('rejects inverted threshold boundaries', () {
      expect(
        () => MetricThresholds(criticalLow: 30, warningLow: 20),
        throwsArgumentError,
      );
      expect(
        () => MetricThresholds(warningHigh: 90, criticalHigh: 80),
        throwsArgumentError,
      );
    });

    test('round trips through JSON', () {
      final original = MetricThresholds(
        warningLow: 10,
        warningHigh: 80,
        criticalLow: 5,
        criticalHigh: 95,
      );
      expect(
        MetricThresholds.fromJson(original.toJson()).toJson(),
        original.toJson(),
      );
    });
  });

  group('MonitoringMetric', () {
    final updatedAt = DateTime.utc(2026, 12, 19, 8);

    test('derives status, trend, and change from an immutable snapshot', () {
      final metric = MonitoringMetric(
        id: 'api.latency',
        name: 'API latency',
        value: 120,
        previousValue: 100,
        unit: 'ms',
        updatedAt: updatedAt,
        thresholds: MetricThresholds(warningHigh: 100, criticalHigh: 200),
      );

      expect(metric.status, MonitoringStatus.warning);
      expect(metric.trend, MonitoringTrend.rising);
      expect(metric.change, 20);
      expect(metric.changePercent, 20);
    });

    test('reports unknown status when thresholds are absent', () {
      final metric = MonitoringMetric(
        id: 'requests',
        name: 'Requests',
        value: 42,
        updatedAt: updatedAt,
      );
      expect(metric.status, MonitoringStatus.unknown);
      expect(metric.trend, MonitoringTrend.unknown);
      expect(metric.changePercent, isNull);
    });

    test('serializes and restores metric samples and tags', () {
      final metric = MonitoringMetric(
        id: 'cpu',
        name: 'CPU usage',
        value: 72.5,
        previousValue: 68,
        unit: '%',
        updatedAt: updatedAt,
        thresholds: MetricThresholds(warningHigh: 70, criticalHigh: 90),
        samples: [
          MetricSample(
            timestamp: updatedAt.subtract(const Duration(minutes: 1)),
            value: 68,
            tags: const {'host': 'worker-1'},
          ),
          MetricSample(timestamp: updatedAt, value: 72.5),
        ],
      );

      final restored = MonitoringMetric.fromJson(metric.toJson());
      expect(restored.toJson(), metric.toJson());
      expect(restored.status, MonitoringStatus.warning);
      expect(restored.samples, hasLength(2));
      expect(restored.samples.first.tags['host'], 'worker-1');
    });

    test('rejects invalid values and empty identifiers', () {
      expect(
        () => MonitoringMetric(
          id: '',
          name: 'CPU',
          value: 1,
          updatedAt: updatedAt,
        ),
        throwsArgumentError,
      );
      expect(
        () => MetricSample(
          timestamp: updatedAt,
          value: double.nan,
        ),
        throwsArgumentError,
      );
    });

    test('keeps sample collections immutable', () {
      final samples = <MetricSample>[
        MetricSample(timestamp: updatedAt, value: 1),
      ];
      final metric = MonitoringMetric(
        id: 'queue.depth',
        name: 'Queue depth',
        value: 1,
        updatedAt: updatedAt,
        samples: samples,
      );
      samples.add(MetricSample(timestamp: updatedAt, value: 2));
      expect(metric.samples, hasLength(1));
    });
  });
}
