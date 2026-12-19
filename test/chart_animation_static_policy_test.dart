import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tenun_core/core/chart_animation_system.dart';

void main() {
  group('ChartAnimationController lifecycle', () {
    testWidgets('repaint listenable ticks without rebuilding a widget', (
      tester,
    ) async {
      final controller = ChartAnimationController(
        vsync: tester,
        preset: ChartAnimationPreset.grow,
      );
      var repaintCount = 0;
      void listener() => repaintCount++;
      controller.animation.addListener(listener);

      // Resume returns a fresh completion future after pause stops the ticker.
      final future = controller.forward();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(repaintCount, greaterThan(0));

      controller.animation.removeListener(listener);
      await tester.pumpAndSettle();
      await future;
      controller.dispose();
    });

    testWidgets('pause and resume continue an active animation', (
      tester,
    ) async {
      final controller = ChartAnimationController(
        vsync: tester,
        preset: ChartAnimationPreset.grow,
      );
      final future = controller.forward();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      final pausedProgress = controller.progress;
      controller.pause();
      await tester.pump(const Duration(milliseconds: 500));
      expect(controller.progress, pausedProgress);

      final resumed = controller.resume();
      await tester.pump(const Duration(milliseconds: 600));
      await resumed;
      await future;
      expect(controller.progress, 1.0);
      controller.dispose();
    });

    testWidgets('new delayed replay cancels and completes the old request', (
      tester,
    ) async {
      final controller = ChartAnimationController(
        vsync: tester,
        preset: ChartAnimationPreset.grow,
      );
      final first = controller.replay(delay: const Duration(seconds: 2));
      final second = controller.replay(delay: const Duration(milliseconds: 10));
      await tester.pump(const Duration(milliseconds: 20));
      await tester.pump(const Duration(milliseconds: 700));
      await first;
      await second;
      expect(controller.progress, 1.0);
      controller.dispose();
    });

    test('dispose cancels a pending delayed replay', () async {
      final vsync = _CountingTickerProvider();
      final controller = ChartAnimationController(
        vsync: vsync,
        preset: ChartAnimationPreset.grow,
      );
      final replay = controller.replay(delay: const Duration(seconds: 5));
      controller.dispose();
      await expectLater(replay, completes);
    });
  });

  group('ChartAnimationPreset static defaults', () {
    test('new/simple JSON parsing treats an omitted preset as static', () {
      expect(
        ChartAnimationPreset.fromJsonOrNone(null).type,
        ChartAnimationType.none,
      );
      expect(
        ChartAnimationPreset.fromJsonOrNone(const {}).type,
        ChartAnimationType.none,
      );
    });

    test('legacy JSON parsing preserves the historical grow fallback', () {
      expect(ChartAnimationPreset.fromJson(null).type, ChartAnimationType.grow);
    });

    test('explicit animation presets remain available', () {
      expect(
        ChartAnimationPreset.fromJsonOrNone({'type': 'draw'}).type,
        ChartAnimationType.draw,
      );
    });
  });

  group('ChartAnimationController static path', () {
    test('none preset does not ask the ticker provider for a ticker', () async {
      final vsync = _CountingTickerProvider();
      final controller = ChartAnimationController(
        vsync: vsync,
        preset: ChartAnimationPreset.none,
      );

      expect(vsync.createdTickers, 0);
      expect(controller.hasController, isFalse);
      expect(controller.isAnimationEnabled, isFalse);
      expect(controller.progress, 1.0);
      expect(controller.animation.value, 1.0);
      expect(controller.isCompleted, isTrue);
      expect(() => controller.controller, throwsStateError);
      await expectLater(controller.forward(), completes);
      await expectLater(controller.replay(), completes);

      controller.stop();
      controller.reset();
      controller.dispose();

      expect(vsync.createdTickers, 0);
      expect(controller.isDisposed, isTrue);
      expect(controller.progress, 1.0);
    });

    test('zero-duration preset also avoids ticker allocation', () {
      final vsync = _CountingTickerProvider();
      final controller = ChartAnimationController(
        vsync: vsync,
        preset: const ChartAnimationPreset(
          duration: Duration.zero,
          curve: Curves.linear,
          type: ChartAnimationType.grow,
        ),
      );

      expect(vsync.createdTickers, 0);
      expect(controller.hasController, isFalse);
      expect(controller.isCompleted, isTrue);
      controller.dispose();
    });

    testWidgets('enabled preset still creates and disposes its ticker', (
      tester,
    ) async {
      final controller = ChartAnimationController(
        vsync: tester,
        preset: ChartAnimationPreset.grow,
      );

      expect(controller.hasController, isTrue);
      expect(controller.isAnimationEnabled, isTrue);
      expect(controller.progress, 0.0);

      final animation = controller.forward();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      await animation;

      expect(controller.progress, 1.0);
      controller.dispose();
      expect(controller.hasController, isFalse);
    });
  });

  testWidgets('mixin defaults to static without creating an animation', (
    tester,
  ) async {
    final key = GlobalKey<_StaticMixinHarnessState>();
    await tester.pumpWidget(_StaticMixinHarness(key: key));

    final state = key.currentState!;
    expect(state.animPreset.type, ChartAnimationType.none);
    expect(state.animProgress, 1.0);
    expect(state.chartAnimation.value, 1.0);
    expect(state.animationRepaint, same(state.chartAnimation));

    state.initAnimation();
    expect(state.animProgress, 1.0);
    state.replayAnimation();
    state.disposeAnimation();

    await tester.pumpWidget(const SizedBox.shrink());
  });
}

class _CountingTickerProvider implements TickerProvider {
  int createdTickers = 0;

  @override
  Ticker createTicker(TickerCallback onTick) {
    createdTickers++;
    return Ticker(onTick);
  }
}

class _StaticMixinHarness extends StatefulWidget {
  const _StaticMixinHarness({super.key});

  @override
  State<_StaticMixinHarness> createState() => _StaticMixinHarnessState();
}

class _StaticMixinHarnessState extends State<_StaticMixinHarness>
    with TickerProviderStateMixin, ChartAnimationMixin<_StaticMixinHarness> {
  @override
  Widget build(BuildContext context) => const SizedBox.shrink();

  @override
  void dispose() {
    disposeAnimation();
    super.dispose();
  }
}
