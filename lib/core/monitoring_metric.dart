/// Tier-neutral monitoring data contracts shared by Tenun packages.
///
/// These models intentionally contain no chart widgets, streams, timers, or
/// transport dependencies. Applications own metric collection and delivery;
/// renderers consume immutable snapshots.
enum MonitoringStatus { healthy, warning, critical, unknown }

enum MonitoringTrend { rising, falling, stable, unknown }

/// Numeric boundaries used to classify a monitoring value.
///
/// Low-side boundaries must become more severe as values decrease:
/// [criticalLow] <= [warningLow]. High-side boundaries must become more
/// severe as values increase: [warningHigh] <= [criticalHigh].
class MetricThresholds {
  final double? warningLow;
  final double? warningHigh;
  final double? criticalLow;
  final double? criticalHigh;

  MetricThresholds({
    this.warningLow,
    this.warningHigh,
    this.criticalLow,
    this.criticalHigh,
  }) {
    for (final entry in {
      'warningLow': warningLow,
      'warningHigh': warningHigh,
      'criticalLow': criticalLow,
      'criticalHigh': criticalHigh,
    }.entries) {
      final value = entry.value;
      if (value != null && !value.isFinite) {
        throw ArgumentError.value(value, entry.key, 'Must be finite.');
      }
    }
    if (criticalLow != null &&
        warningLow != null &&
        criticalLow! > warningLow!) {
      throw ArgumentError('criticalLow must be <= warningLow.');
    }
    if (warningHigh != null &&
        criticalHigh != null &&
        warningHigh! > criticalHigh!) {
      throw ArgumentError('warningHigh must be <= criticalHigh.');
    }
    if (warningLow != null &&
        warningHigh != null &&
        warningLow! > warningHigh!) {
      throw ArgumentError('warningLow must be <= warningHigh.');
    }
  }

  MonitoringStatus evaluate(double value) {
    if (!value.isFinite) return MonitoringStatus.unknown;
    if ((criticalLow != null && value <= criticalLow!) ||
        (criticalHigh != null && value >= criticalHigh!)) {
      return MonitoringStatus.critical;
    }
    if ((warningLow != null && value <= warningLow!) ||
        (warningHigh != null && value >= warningHigh!)) {
      return MonitoringStatus.warning;
    }
    return MonitoringStatus.healthy;
  }

  factory MetricThresholds.fromJson(Map<String, dynamic> json) {
    return MetricThresholds(
      warningLow: _finiteDouble(json['warningLow']),
      warningHigh: _finiteDouble(json['warningHigh']),
      criticalLow: _finiteDouble(json['criticalLow']),
      criticalHigh: _finiteDouble(json['criticalHigh']),
    );
  }

  Map<String, dynamic> toJson() => {
    'warningLow': warningLow,
    'warningHigh': warningHigh,
    'criticalLow': criticalLow,
    'criticalHigh': criticalHigh,
  };
}

/// One immutable observation in a time series.
class MetricSample {
  final DateTime timestamp;
  final double value;
  final Map<String, String> tags;

  MetricSample({
    required DateTime timestamp,
    required this.value,
    Map<String, String> tags = const {},
  }) : timestamp = timestamp.toUtc(),
       tags = Map<String, String>.unmodifiable(tags) {
    if (!value.isFinite) {
      throw ArgumentError.value(value, 'value', 'Must be finite.');
    }
  }

  factory MetricSample.fromJson(Map<String, dynamic> json) {
    final timestamp = DateTime.tryParse(json['timestamp']?.toString() ?? '');
    if (timestamp == null) {
      throw FormatException('MetricSample.timestamp must be an ISO-8601 date.');
    }
    final value = _finiteDouble(json['value']);
    if (value == null) {
      throw FormatException('MetricSample.value must be a finite number.');
    }
    final rawTags = json['tags'];
    final tags = <String, String>{};
    if (rawTags is Map) {
      for (final entry in rawTags.entries) {
        if (entry.key is String && entry.value is String) {
          tags[entry.key as String] = entry.value as String;
        }
      }
    }
    return MetricSample(timestamp: timestamp, value: value, tags: tags);
  }

  Map<String, dynamic> toJson() => {
    'timestamp': timestamp.toIso8601String(),
    'value': value,
    if (tags.isNotEmpty) 'tags': tags,
  };
}

/// Immutable snapshot of a single monitored metric.
///
/// Collection, polling, streaming, retention, and alert delivery are owned by
/// the host application. This model only describes the latest known value and
/// an optional bounded sample window.
class MonitoringMetric {
  final String id;
  final String name;
  final double value;
  final String? unit;
  final String? description;
  final DateTime updatedAt;
  final double? previousValue;
  final MetricThresholds? thresholds;
  final List<MetricSample> samples;

  MonitoringMetric({
    required this.id,
    required this.name,
    required this.value,
    required DateTime updatedAt,
    this.unit,
    this.description,
    this.previousValue,
    this.thresholds,
    List<MetricSample> samples = const [],
  }) : updatedAt = updatedAt.toUtc(),
       samples = List<MetricSample>.unmodifiable(samples) {
    if (id.trim().isEmpty) {
      throw ArgumentError.value(id, 'id', 'Must not be empty.');
    }
    if (name.trim().isEmpty) {
      throw ArgumentError.value(name, 'name', 'Must not be empty.');
    }
    if (!value.isFinite) {
      throw ArgumentError.value(value, 'value', 'Must be finite.');
    }
    if (previousValue != null && !previousValue!.isFinite) {
      throw ArgumentError.value(
        previousValue,
        'previousValue',
        'Must be finite.',
      );
    }
  }

  MonitoringStatus get status =>
      thresholds?.evaluate(value) ?? MonitoringStatus.unknown;

  MonitoringTrend get trend {
    final previous = previousValue;
    if (previous == null) return MonitoringTrend.unknown;
    if (value > previous) return MonitoringTrend.rising;
    if (value < previous) return MonitoringTrend.falling;
    return MonitoringTrend.stable;
  }

  double? get change => previousValue == null ? null : value - previousValue!;

  double? get changePercent {
    final previous = previousValue;
    if (previous == null || previous == 0) return null;
    return ((value - previous) / previous) * 100;
  }

  factory MonitoringMetric.fromJson(Map<String, dynamic> json) {
    final value = _finiteDouble(json['value']);
    final updatedAt = DateTime.tryParse(json['updatedAt']?.toString() ?? '');
    if (value == null) {
      throw FormatException('MonitoringMetric.value must be a finite number.');
    }
    if (updatedAt == null) {
      throw FormatException(
        'MonitoringMetric.updatedAt must be an ISO-8601 date.',
      );
    }
    final rawSamples = json['samples'];
    final samples = rawSamples is List
        ? rawSamples
              .whereType<Map>()
              .map((item) => MetricSample.fromJson(
                    Map<String, dynamic>.from(item),
                  ))
              .toList(growable: false)
        : const <MetricSample>[];
    final rawThresholds = json['thresholds'];
    return MonitoringMetric(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      value: value,
      updatedAt: updatedAt,
      unit: json['unit']?.toString(),
      description: json['description']?.toString(),
      previousValue: _finiteDouble(json['previousValue']),
      thresholds: rawThresholds is Map
          ? MetricThresholds.fromJson(Map<String, dynamic>.from(rawThresholds))
          : null,
      samples: samples,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'value': value,
    'updatedAt': updatedAt.toIso8601String(),
    if (unit != null) 'unit': unit,
    if (description != null) 'description': description,
    if (previousValue != null) 'previousValue': previousValue,
    if (thresholds != null) 'thresholds': thresholds!.toJson(),
    if (samples.isNotEmpty)
      'samples': samples
          .map((sample) => sample.toJson())
          .toList(),
  };
}

double? _finiteDouble(Object? value) {
  if (value is! num) return null;
  final result = value.toDouble();
  return result.isFinite ? result : null;
}

// Temporary formatter probe.
