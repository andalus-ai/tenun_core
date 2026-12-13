import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tenun_core/core/chart_animation_system.dart';

void main() {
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
      expect(
        ChartAnimationPreset.fromJson(null).type,
        ChartAnimationType.grow,
      );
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
