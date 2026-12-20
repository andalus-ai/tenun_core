import 'package:flutter_test/flutter_test.dart';
import 'package:tenun_core/tenun_core.dart';

void main() {
  final origin = DateTime.utc(2026, 12, 20);

  MetricSample sample(int minute, double value) => MetricSample(
    timestamp: origin.add(Duration(minutes: minute)),
    value: value,
  );

  group('MonitoringMetricWindow', () {
    test('retains a bounded chronological window and rolling extrema', () {
      final window = MonitoringMetricWindow(capacity: 3);

      window.append(sample(0, 5));
      window.append(sample(1, 1));
      window.append(sample(2, 4));
      window.append(sample(3, 2));

      expect(window.samples.map((item) => item.value), [1, 4, 2]);
      expect(window.minimum, 1);
      expect(window.maximum, 4);
      expect(window.length, 3);
    });

    test('keeps duplicate extrema correct as old samples are evicted', () {
      final window = MonitoringMetricWindow(capacity: 2);

      window.appendAll([sample(0, 1), sample(1, 1)]);
      expect(window.minimum, 1);

      window.append(sample(2, 3));
      expect(window.samples.map((item) => item.value), [1, 3]);
      expect(window.minimum, 1);
      expect(window.maximum, 3);

      window.append(sample(3, 1));
      expect(window.samples.map((item) => item.value), [3, 1]);
      expect(window.minimum, 1);
      expect(window.maximum, 3);
    });

    test('batch append advances revision once', () {
      final window = MonitoringMetricWindow(capacity: 4);

      window.appendAll([sample(0, 3), sample(1, 2), sample(2, 4)]);
      expect(window.revision, 1);

      window.appendAll(const []);
      expect(window.revision, 1);
      window.append(sample(3, 5));
      expect(window.revision, 2);
    });

    test('rejects out-of-order appends without mutating the window', () {
      final window = MonitoringMetricWindow(capacity: 3);
      window.append(sample(2, 20));

      expect(() => window.append(sample(1, 10)), throwsArgumentError);
      expect(
        () => window.appendAll([sample(3, 30), sample(2, 25)]),
        throwsArgumentError,
      );

      expect(window.samples.map((item) => item.value), [20]);
      expect(window.revision, 1);
      expect(window.minimum, 20);
      expect(window.maximum, 20);
    });

    test('replaces corrected history and rebuilds extrema', () {
      final window = MonitoringMetricWindow(capacity: 4);
      window.appendAll([sample(0, 1), sample(1, 9), sample(2, 3)]);

      window.replaceSamples([sample(0, 4), sample(1, 5), sample(2, 6)]);

      expect(window.samples.map((item) => item.value), [4, 5, 6]);
      expect(window.minimum, 4);
      expect(window.maximum, 6);
      expect(window.revision, 2);
    });

    test('validates replacement before changing existing samples', () {
      final window = MonitoringMetricWindow(capacity: 3);
      window.appendAll([sample(0, 1), sample(1, 2)]);

      expect(
        () => window.replaceSamples([sample(2, 3), sample(1, 4)]),
        throwsArgumentError,
      );
      expect(window.samples.map((item) => item.value), [1, 2]);
      expect(window.revision, 1);
    });

    test('keeps only the newest samples after a large replacement', () {
      final window = MonitoringMetricWindow(capacity: 2);

      window.replaceSamples([
        sample(0, 10),
        sample(1, 20),
        sample(2, 30),
        sample(3, 40),
      ]);

      expect(window.samples.map((item) => item.value), [30, 40]);
      expect(window.minimum, 30);
      expect(window.maximum, 40);
    });

    test('exposes immutable snapshots and clear semantics', () {
      final window = MonitoringMetricWindow(capacity: 2);
      window.append(sample(0, 7));
      final snapshot = window.samples;

      expect(() => snapshot.add(sample(1, 8)), throwsUnsupportedError);
      window.clear();
      expect(window.isEmpty, isTrue);
      expect(window.minimum, isNull);
      expect(window.maximum, isNull);
      expect(window.revision, 2);

      window.clear();
      expect(window.revision, 2);
    });

    test('requires positive capacity', () {
      expect(
        () => MonitoringMetricWindow(capacity: 0),
        throwsArgumentError,
      );
    });

    test('reuses immutable snapshots until the window revision changes', () {
      final window = MonitoringMetricWindow(capacity: 3);
      window.appendAll([sample(0, 2), sample(1, 8)]);

      final first = window.snapshot;
      expect(identical(first, window.snapshot), isTrue);
      expect(first.revision, 1);
      expect(first.samples.map((item) => item.value), [2, 8]);
      expect(first.minimum, 2);
      expect(first.maximum, 8);
      expect(() => first.samples.add(sample(2, 9)), throwsUnsupportedError);

      window.append(sample(2, 5));
      final second = window.snapshot;
      expect(identical(first, second), isFalse);
      expect(second.revision, 2);
      expect(second.samples.map((item) => item.value), [2, 8, 5]);
      expect(first.samples.map((item) => item.value), [2, 8]);
    });

    test('converts a window snapshot to a metric without losing metadata', () {
      final baseMetric = MonitoringMetric(
        id: 'api.latency',
        name: 'API latency',
        value: 180,
        updatedAt: origin,
        unit: 'ms',
        description: 'Request latency',
        previousValue: 160,
        thresholds: MetricThresholds(warningHigh: 250, criticalHigh: 500),
        samples: [sample(0, 99)],
      );
      final window = MonitoringMetricWindow(capacity: 2);
      window.appendAll([sample(1, 170), sample(2, 180)]);

      final metric = window.snapshot.toMetric(baseMetric: baseMetric);

      expect(metric.id, baseMetric.id);
      expect(metric.name, baseMetric.name);
      expect(metric.value, baseMetric.value);
      expect(metric.unit, baseMetric.unit);
      expect(metric.description, baseMetric.description);
      expect(metric.previousValue, baseMetric.previousValue);
      expect(metric.thresholds, same(baseMetric.thresholds));
      expect(metric.samples.map((item) => item.value), [170, 180]);
      expect(metric.samples.first, same(window.snapshot.samples.first));
    });
  });
}
