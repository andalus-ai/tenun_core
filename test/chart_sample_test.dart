import 'package:flutter_test/flutter_test.dart';
import 'package:tenun_core/core/chart_sample.dart';

void main() {
  group('ChartSampleReader', () {
    test('distinguishes zero from missing, invalid and non-finite values', () {
      final samples = ChartSampleReader.readAll([
        0,
        null,
        'not-a-number',
        double.nan,
        double.infinity,
        2.5,
      ]);

      expect(samples.map((sample) => sample.status), [
        ChartSampleStatus.valid,
        ChartSampleStatus.missing,
        ChartSampleStatus.invalid,
        ChartSampleStatus.nonFinite,
        ChartSampleStatus.nonFinite,
        ChartSampleStatus.valid,
      ]);
      expect(samples.first.value, 0);
      expect(samples.first.isValid, isTrue);
      expect(samples[1].value, isNull);
      expect(samples[2].raw, 'not-a-number');
      expect(samples.last.sourceIndex, 5);
      expect(samples.last.value, 2.5);
    });

    test('reads supported map and list Y shapes without substituting X', () {
      expect(ChartSampleReader.read([10, 0], 4).value, 0);
      expect(
        ChartSampleReader.read({'x': 10, 'y': 0}, 5).value,
        0,
      );
      expect(
        ChartSampleReader.read({'x': 10, 'y': null}, 6).status,
        ChartSampleStatus.missing,
      );
      expect(
        ChartSampleReader.read({'x': 10}, 7).status,
        ChartSampleStatus.missing,
      );
    });

    test('retains raw values and source indices in contiguous segments', () {
      final samples = ChartSampleReader.readAll([
        1,
        2,
        null,
        4,
        double.nan,
        6,
      ]);

      final segments = ChartSampleReader.segments(samples);

      expect(segments, hasLength(3));
      expect(
        segments.map((segment) =>
            segment.map((sample) => sample.sourceIndex).toList()).toList(),
        [
          [0, 1],
          [3],
          [5],
        ],
      );
      expect(segments.first.first.raw, 1);
      expect(segments.first.first.value, 1);
    });

    test('connectAcrossMissing is explicit and does not rewrite samples', () {
      final samples = ChartSampleReader.readAll([1, null, 3]);
      final segments = ChartSampleReader.segments(
        samples,
        gapPolicy: ChartGapPolicy.connectAcrossMissing,
      );

      expect(segments, hasLength(1));
      expect(
        segments.single.map((sample) => sample.sourceIndex).toList(),
        [0, 2],
      );
      expect(samples[1].status, ChartSampleStatus.missing);
    });
  });
}
