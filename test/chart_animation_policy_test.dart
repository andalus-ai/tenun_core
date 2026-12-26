import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tenun_core/core/chart_animation_policy.dart';
import 'package:tenun_core/core/chart_animation_system.dart';

void main() {
  group('ChartAnimationPolicy', () {
    test(
      'preserves an explicitly requested animation when motion is allowed',
      () {
        expect(
          ChartAnimationPolicy.resolvePreset(
            requested: ChartAnimationPreset.draw,
            disableAnimations: false,
          ),
          same(ChartAnimationPreset.draw),
        );
      },
    );

    test('platform reduced motion overrides a requested animation', () {
      expect(
        ChartAnimationPolicy.resolvePreset(
          requested: ChartAnimationPreset.grow,
          disableAnimations: true,
        ).type,
        ChartAnimationType.none,
      );
    });

    test('static and zero-duration requests remain static', () {
      expect(
        ChartAnimationPolicy.resolvePreset(
          requested: ChartAnimationPreset.none,
          disableAnimations: false,
        ).type,
        ChartAnimationType.none,
      );
      expect(
        ChartAnimationPolicy.resolvePreset(
          requested: const ChartAnimationPreset(
            duration: Duration.zero,
            curve: Curves.linear,
            type: ChartAnimationType.grow,
          ),
          disableAnimations: false,
        ).type,
        ChartAnimationType.none,
      );
    });
  });
}
