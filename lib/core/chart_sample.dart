import 'json_value.dart';

/// Classification of a raw chart observation.
///
/// A valid zero is deliberately different from a missing or invalid value.
enum ChartSampleStatus { valid, missing, invalid, nonFinite }

/// A source observation normalized without losing its original position/value.
class ChartSample {
  /// Zero-based position in the caller's original data sequence.
  final int sourceIndex;

  /// Parsed finite numeric value. Null for every non-valid status.
  final double? value;

  /// Original input object, retained for tooltips, diagnostics and exports.
  final Object? raw;

  /// Why [value] is or is not available.
  final ChartSampleStatus status;

  const ChartSample({
    required this.sourceIndex,
    required this.value,
    required this.raw,
    required this.status,
  });

  bool get isValid => status == ChartSampleStatus.valid;

  factory ChartSample.valid({
    required int sourceIndex,
    required double value,
    required Object? raw,
  }) => ChartSample(
    sourceIndex: sourceIndex,
    value: value,
    raw: raw,
    status: ChartSampleStatus.valid,
  );
}

/// Controls how renderers treat absent/invalid observations between points.
enum ChartGapPolicy {
  /// End the current path at a gap and start a new path at the next valid point.
  breakLine,

  /// Ignore gaps when forming paths. Use only when the caller explicitly wants
  /// a continuous line despite missing observations.
  connectAcrossMissing,
}

/// Shared normalization and gap segmentation for chart observations.
class ChartSampleReader {
  const ChartSampleReader._();

  /// Reads the Y value from scalar, pair/list, or map-shaped chart data.
  ///
  /// Map fields are checked in the same precedence used by the legacy numeric
  /// reader. For a pair/list, the second item is Y; a one-item list uses its
  /// first item. The raw object and original source index are always retained.
  static ChartSample read(Object? raw, int sourceIndex) {
    if (raw == null) {
      return ChartSample(
        sourceIndex: sourceIndex,
        value: null,
        raw: raw,
        status: ChartSampleStatus.missing,
      );
    }

    Object? candidate;
    var hasCandidate = false;

    if (raw is num || raw is String) {
      candidate = raw;
      hasCandidate = true;
    } else if (raw is List) {
      if (raw.isNotEmpty) {
        candidate = raw.length > 1 ? raw[1] : raw.first;
        hasCandidate = true;
      }
    } else {
      final map = JsonValue.map(raw);
      if (map != null) {
        for (final key in const [
          'y',
          'value',
          'close',
          'mean',
          'amount',
          'count',
          'size',
        ]) {
          if (!map.containsKey(key)) continue;
          candidate = map[key];
          hasCandidate = true;
          break;
        }
      }
    }

    if (!hasCandidate) {
      return ChartSample(
        sourceIndex: sourceIndex,
        value: null,
        raw: raw,
        status: ChartSampleStatus.missing,
      );
    }

    if (candidate == null) {
      return ChartSample(
        sourceIndex: sourceIndex,
        value: null,
        raw: raw,
        status: ChartSampleStatus.missing,
      );
    }

    if (candidate is num && !candidate.toDouble().isFinite) {
      return ChartSample(
        sourceIndex: sourceIndex,
        value: null,
        raw: raw,
        status: ChartSampleStatus.nonFinite,
      );
    }

    final parsed = JsonValue.doubleOrNull(candidate);
    if (parsed == null) {
      return ChartSample(
        sourceIndex: sourceIndex,
        value: null,
        raw: raw,
        status: ChartSampleStatus.invalid,
      );
    }
    if (!parsed.isFinite) {
      return ChartSample(
        sourceIndex: sourceIndex,
        value: null,
        raw: raw,
        status: ChartSampleStatus.nonFinite,
      );
    }

    return ChartSample.valid(
      sourceIndex: sourceIndex,
      value: parsed,
      raw: raw,
    );
  }

  /// Reads a sequence while preserving source indices and gap positions.
  static List<ChartSample> readAll(Iterable<Object?> values) {
    return List<ChartSample>.unmodifiable([
      for (final entry in values.indexed) read(entry.$2, entry.$1),
    ]);
  }

  /// Splits samples into drawable contiguous runs.
  ///
  /// The default policy never draws a line across missing, invalid or
  /// non-finite samples. Each returned sample still carries its source index
  /// and raw value, so geometry reduction does not erase observation identity.
  static List<List<ChartSample>> segments(
    Iterable<ChartSample> samples, {
    ChartGapPolicy gapPolicy = ChartGapPolicy.breakLine,
  }) {
    final result = <List<ChartSample>>[];
    var current = <ChartSample>[];

    void flush() {
      if (current.isNotEmpty) {
        result.add(List<ChartSample>.unmodifiable(current));
        current = <ChartSample>[];
      }
    }

    for (final sample in samples) {
      if (sample.isValid) {
        current.add(sample);
      } else if (gapPolicy == ChartGapPolicy.breakLine) {
        flush();
      }
    }
    flush();
    return List<List<ChartSample>>.unmodifiable(result);
  }
}
