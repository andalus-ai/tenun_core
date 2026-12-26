import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tenun_core/core/chart_animation_system.dart';

void main() {
  test('PathAnimator reuses metrics for the same immutable path', () {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(100, 100);
    final cache = PathAnimationCache();
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final paint = Paint()..color = Colors.black;

    PathAnimator.drawPartial(canvas, path, paint, 0.25, cache: cache);
    PathAnimator.drawPartial(canvas, path, paint, 0.5, cache: cache);

    expect(cache.metricsComputationCount, 1);
    expect(cache.contourCount, 1);

    final replacement = Path()
      ..moveTo(0, 0)
      ..lineTo(50, 100);
    PathAnimator.drawPartial(canvas, replacement, paint, 0.5, cache: cache);
    expect(cache.metricsComputationCount, 2);

    cache.invalidate();
    PathAnimator.drawPartial(canvas, replacement, paint, 0.75, cache: cache);
    expect(cache.metricsComputationCount, 3);

    recorder.endRecording().dispose();
  });

  test('PathAnimator preserves direct non-cached drawing', () {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(20, 20);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    expect(
      () => PathAnimator.drawPartial(
        canvas,
        path,
        Paint()..color = Colors.black,
        0.5,
      ),
      returnsNormally,
    );
    recorder.endRecording().dispose();
  });
}
