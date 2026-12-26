import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tenun_core/core/chart_animation_system.dart';
import 'package:tenun_core/core/chart_animation_visibility.dart';

void main() {
  testWidgets('visibility binding pauses and resumes from current progress', (
    tester,
  ) async {
    final visibility = ValueNotifier<bool>(true);
    final animation = ChartAnimationController(
      vsync: tester,
      preset: ChartAnimationPreset.grow,
    );
    final completed = animation.forward();
    final binding = ChartAnimationVisibilityBinding(
      visibility: visibility,
      animation: animation,
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 160));
    final pausedProgress = animation.progress;
    expect(pausedProgress, greaterThan(0));
    expect(pausedProgress, lessThan(1));

    visibility.value = false;
    await tester.pump(const Duration(milliseconds: 400));
    expect(animation.progress, pausedProgress);

    visibility.value = true;
    await tester.pumpAndSettle();
    await completed;
    expect(animation.progress, 1);

    binding.dispose();
    visibility.dispose();
    animation.dispose();
  });

  testWidgets('visibility resumes an animation paused before its first tick', (
    tester,
  ) async {
    final visibility = ValueNotifier<bool>(false);
    final animation = ChartAnimationController(
      vsync: tester,
      preset: ChartAnimationPreset.grow,
    );

    unawaited(animation.forward());
    final binding = ChartAnimationVisibilityBinding(
      visibility: visibility,
      animation: animation,
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(animation.progress, 0);

    visibility.value = true;
    await tester.pumpAndSettle();
    expect(animation.progress, 1);

    binding.dispose();
    visibility.dispose();
    animation.dispose();
  });

  testWidgets('disposing visibility binding does not dispose animation', (
    tester,
  ) async {
    final visibility = ValueNotifier<bool>(true);
    final animation = ChartAnimationController(
      vsync: tester,
      preset: ChartAnimationPreset.grow,
    );
    final binding = ChartAnimationVisibilityBinding(
      visibility: visibility,
      animation: animation,
    );

    binding.dispose();
    expect(animation.isDisposed, isFalse);
    expect(animation.hasController, isTrue);

    animation.dispose();
    visibility.dispose();
    await tester.pump();
  });
}
