import 'dart:collection';

import 'monitoring_metric.dart';

/// Bounded, append-oriented sample window for live monitoring metrics.
///
/// The host application owns collection, scheduling, transport, and the
/// decision to retain samples. This helper keeps only the newest [capacity]
/// samples and maintains rolling extrema in amortized O(1) time per append.
///
/// Samples must arrive in nondecreasing timestamp order. For historical
/// corrections, backfills, or reordered data, call [replaceSamples], which
/// rebuilds the window and extrema in O(n). Reading [samples] creates an
/// immutable O(n) snapshot suitable for a [MonitoringMetric] or chart series.
class MonitoringMetricWindow {
  final int capacity;

  final Queue<_IndexedMetricSample> _samples = Queue<_IndexedMetricSample>();
  final Queue<_IndexedMetricSample> _minimums = Queue<_IndexedMetricSample>();
  final Queue<_IndexedMetricSample> _maximums = Queue<_IndexedMetricSample>();

  int _nextSequence = 0;
  int _revision = 0;
  MonitoringMetricWindowSnapshot? _cachedSnapshot;

  MonitoringMetricWindow({required this.capacity}) {
    if (capacity <= 0) {
      throw ArgumentError.value(capacity, 'capacity', 'Must be positive.');
    }
  }

  /// Monotonically increasing version of the current window.
  ///
  /// A single [appendAll] or [replaceSamples] call advances the revision once,
  /// allowing hosts to coalesce downstream chart updates.
  int get revision => _revision;

  int get length => _samples.length;

  bool get isEmpty => _samples.isEmpty;

  bool get isNotEmpty => _samples.isNotEmpty;

  double? get minimum => _minimums.isEmpty ? null : _minimums.first.value;

  double? get maximum => _maximums.isEmpty ? null : _maximums.first.value;

  /// Immutable snapshot reused until the window revision changes.
  ///
  /// Snapshot construction is O(n), but repeated reads between mutations
  /// return the same object. Hosts can compare the snapshot revision and
  /// coalesce downstream chart updates.
  MonitoringMetricWindowSnapshot get snapshot {
    return _cachedSnapshot ??= MonitoringMetricWindowSnapshot._(
      revision: _revision,
      samples: _samples.map((entry) => entry.sample),
      minimum: minimum,
      maximum: maximum,
    );
  }

  /// Immutable chronological sample view.
  List<MetricSample> get samples => snapshot.samples;

  /// Appends one sample, evicting the oldest sample when the window is full.
  void append(MetricSample sample) {
    _validateAppendOrder(sample);
    _appendValidated(sample);
    _revision++;
    _cachedSnapshot = null;
  }

  /// Appends a batch as one logical update.
  ///
  /// The complete batch is validated before the window is mutated, so an
  /// out-of-order sample cannot leave a partially applied batch.
  void appendAll(Iterable<MetricSample> samples) {
    final incoming = List<MetricSample>.of(samples);
    if (incoming.isEmpty) return;

    var previousTimestamp = _samples.isEmpty
        ? null
        : _samples.last.sample.timestamp;
    for (final sample in incoming) {
      final previous = previousTimestamp;
      if (previous != null && sample.timestamp.isBefore(previous)) {
        throw ArgumentError.value(
          sample.timestamp,
          'samples',
          'Samples must be in nondecreasing timestamp order.',
        );
      }
      previousTimestamp = sample.timestamp;
    }

    for (final sample in incoming) {
      _appendValidated(sample);
    }
    _revision++;
    _cachedSnapshot = null;
  }

  /// Replaces the complete window and rebuilds rolling extrema.
  ///
  /// Use this for historical corrections, backfills, or timestamp reordering.
  /// Input must be chronological; only the newest [capacity] samples remain.
  void replaceSamples(Iterable<MetricSample> samples) {
    final replacement = List<MetricSample>.of(samples);
    for (var index = 1; index < replacement.length; index++) {
      if (replacement[index].timestamp.isBefore(
        replacement[index - 1].timestamp,
      )) {
        throw ArgumentError.value(
          replacement,
          'samples',
          'Samples must be in nondecreasing timestamp order.',
        );
      }
    }

    _samples.clear();
    _minimums.clear();
    _maximums.clear();
    for (final sample in replacement) {
      _appendValidated(sample);
    }
    _revision++;
    _cachedSnapshot = null;
  }

  /// Clears the window. An already-empty window is left unchanged.
  void clear() {
    if (_samples.isEmpty) return;
    _samples.clear();
    _minimums.clear();
    _maximums.clear();
    _revision++;
    _cachedSnapshot = null;
  }

  void _validateAppendOrder(MetricSample sample) {
    if (_samples.isNotEmpty &&
        sample.timestamp.isBefore(_samples.last.sample.timestamp)) {
      throw ArgumentError.value(
        sample.timestamp,
        'sample',
        'Samples must be in nondecreasing timestamp order.',
      );
    }
  }

  void _appendValidated(MetricSample sample) {
    final entry = _IndexedMetricSample(_nextSequence++, sample);
    _samples.addLast(entry);

    while (_minimums.isNotEmpty && _minimums.last.value >= sample.value) {
      _minimums.removeLast();
    }
    _minimums.addLast(entry);

    while (_maximums.isNotEmpty && _maximums.last.value <= sample.value) {
      _maximums.removeLast();
    }
    _maximums.addLast(entry);

    if (_samples.length > capacity) {
      final evicted = _samples.removeFirst();
      if (_minimums.isNotEmpty &&
          _minimums.first.sequence == evicted.sequence) {
        _minimums.removeFirst();
      }
      if (_maximums.isNotEmpty &&
          _maximums.first.sequence == evicted.sequence) {
        _maximums.removeFirst();
      }
    }
  }
}

class _IndexedMetricSample {
  final int sequence;
  final MetricSample sample;

  const _IndexedMetricSample(this.sequence, this.sample);

  double get value => sample.value;
}


/// Immutable view of one [MonitoringMetricWindow] revision.
///
/// Repeated reads of [MonitoringMetricWindow.snapshot] reuse this object until
/// the window changes. The sample list is immutable and bounded by the
/// originating window's capacity.
class MonitoringMetricWindowSnapshot {
  final int revision;
  final List<MetricSample> samples;
  final double? minimum;
  final double? maximum;

  MonitoringMetricWindowSnapshot._({
    required this.revision,
    required Iterable<MetricSample> samples,
    required this.minimum,
    required this.maximum,
  }) : samples = List<MetricSample>.unmodifiable(samples);

  /// Creates a chart-ready metric while preserving the base metric metadata.
  ///
  /// The returned [MonitoringMetric] is immutable and uses this snapshot's
  /// samples. Callers should retain it for the lifetime of this revision and
  /// replace it only when a newer snapshot is published.
  MonitoringMetric toMetric({required MonitoringMetric baseMetric}) {
    return MonitoringMetric(
      id: baseMetric.id,
      name: baseMetric.name,
      value: baseMetric.value,
      updatedAt: baseMetric.updatedAt,
      unit: baseMetric.unit,
      description: baseMetric.description,
      previousValue: baseMetric.previousValue,
      thresholds: baseMetric.thresholds,
      samples: samples,
    );
  }
}
