# Chart Animation and Adaptive Rendering Audit

**Status:** A1 architecture audit  
**Date:** 2026-12-13  
**Scope:** `tenun_core`, `tenun`, `tenun_pro`, `tenun_3d_core`, and `tenun_3d`  
**Decision:** Keep one tier-neutral animation foundation, make static rendering the zero-animation-cost path, and keep chart-family animation policies at the renderer layer.

## Executive summary

The repository split is directionally correct, but animation ownership is not yet consistently applied:

- `tenun_core` contains the shared 2D animation implementation in `lib/core/chart_animation_system.dart`.
- `tenun` consumes the shared controller in its chart families and contains the animation-system lifecycle tests.
- `tenun_pro` contains a separate frame-driven Bar Race implementation with its own transition controller and frame timer.
- `tenun_3d_core` has a compiler animation pass that currently does no work, while 3D chart configuration defaults `entranceAnimation` to `true` and render settings default `enableAnimations` to `true`.

There is no evidence of a second general-purpose 2D animation engine in Pro. The concrete duplication is a chart-family-specific timeline/controller implementation that should remain specialized in behavior but should reuse shared lifecycle and policy contracts where practical.

## Current ownership inventory

| Package | Current responsibility/evidence | Audit result |
|---|---|---|
| `tenun_core` | `ChartAnimationPreset`, `ChartAnimationController`, `AnimatedSeriesValue`, `PathAnimator`, `SweepAnimator`, `ChartAnimationMixin`, `StaggeredAnimationBuilder` | Canonical 2D animation foundation; needs static-path and frame-allocation hardening |
| `tenun` | Standard chart renderers; `test/chart_animation_system_test.dart` covers controller/mixin lifecycle | Consume core contracts; avoid family-local controller implementations |
| `tenun_pro` | `BarRaceChartWidget` owns `_transCtrl` and `_frameTimer`; sorts and creates interpolated maps in `build` | Specialized timeline behavior is valid, but per-frame widget rebuild and allocation cost need redesign |
| `tenun_3d_core` | `AnimationPass.execute` returns immediately when disabled and otherwise contains a placeholder; `RenderSettings.enableAnimations` defaults true | Animation contract is currently declarative only; avoid implying that the compiler pass performs animation |
| `tenun_3d` | Depends on the 3D core/compiler stack | Keep 3D scene animation separate from 2D chart animation, but align opt-in and reduced-motion policy |

## Findings

### A1-01 — The no-animation preset still creates an animation controller

In `ChartAnimationController`, the constructor always creates an `AnimationController` and `CurvedAnimation`, including when `preset.type == ChartAnimationType.none` or the duration is zero. The getters and methods special-case `none`, but the ticker/controller objects have already been allocated.

**Impact:** A caller selecting `none` does not receive a truly zero-controller static path.

**Required direction:** Resolve the effective animation policy before controller creation. The disabled/static path must not create a ticker, controller, curved animation, listener, or animation-only state.

### A1-02 — JSON defaults implicitly enable entrance animation

`ChartAnimationPreset.fromJson(null)` returns `grow`, and the preset factory defaults unknown/missing types to `grow`. This makes omission behave as an animation request.

**Impact:** A simple JSON chart can inherit animation without explicitly opting in; malformed values can silently select a non-static effect.

**Required direction:** Preserve compatibility through an explicitly versioned migration strategy, but make new/simple APIs choose `none` unless animation is explicitly enabled. Invalid preset names should produce a validation issue or a documented safe fallback, not silently activate motion.

### A1-03 — Morph evaluation allocates a new list on every call

`AnimatedSeriesValue.evaluate` uses `List.generate` and returns a new list for every evaluation. If called from a paint/build callback each frame, this creates avoidable short-lived allocations proportional to the series length.

**Impact:** Large animated series can generate substantial garbage-collection pressure.

**Required direction:** Separate immutable source snapshots from a reusable interpolation buffer or a renderer-owned sampled display buffer. Do not expose a mutable shared buffer across concurrent consumers; define ownership and lifetime explicitly.

### A1-04 — Path draw animation recomputes path metrics and extracts geometry every frame

`PathAnimator.drawPartial` calls `computeMetrics()` and `extractPath()` while progress is between zero and one.

**Impact:** Repeated geometry work and temporary path allocations are placed directly on the frame path.

**Required direction:** Precompute/cache path metrics or use a bounded progressive segment representation. Cache keys must include geometry/data version and relevant viewport transforms; invalidate when those inputs change.

### A1-05 — The mixin rebuilds the whole owning State on every tick

`ChartAnimationMixin.initAnimation` attaches a listener that calls `setState` on every controller tick.

**Impact:** Widget construction, sorting, layout and unrelated controls can be repeated even when only painter progress changes.

**Required direction:** Prefer a repaint listenable passed to `CustomPainter(repaint: ...)` or a narrowly scoped animation builder. Keep widget rebuilds for semantic/configuration changes, not frame progression.

### A1-06 — Delayed replay is not cancellable

`ChartAnimationController.replay(delay: ...)` uses `Future.delayed`. Disposal is checked after the delay, but there is no cancellation handle and overlapping delayed replays are not coalesced.

**Impact:** Delayed work remains pending after disposal and multiple update requests can queue redundant replays.

**Required direction:** Add cancellation/generation semantics or remove delayed replay from the low-level controller and let a scheduler own delays/coalescing.

### A1-07 — Bar Race performs substantial work in the per-frame build path

The Pro Bar Race implementation owns two `AnimationController` instances, calls `setState` from the transition controller, then builds a new interpolated map, unions keys, sorts all entries and takes the top bars on every frame. The painter also constructs multiple `Paint` instances while drawing bars and markers.

**Impact:** The cost grows with category count and includes widget rebuild, map/list allocation, sorting and paint allocation during animation.

**Required direction:** Retain Bar Race's specialized frame/timeline model, but move interpolation and ranking preparation into a bounded display-model pipeline. Reuse buffers/paints, avoid full widget rebuilds for frame ticks, and define update coalescing and pause/visibility behavior.

### A1-08 — Animation policy is inconsistent across 2D and 3D

The 2D preset JSON default selects `grow`; Bar Race defaults `autoPlay = true`; 3D `RenderSettings.enableAnimations` defaults true; and 3D `Chart3DConfig.entranceAnimation` defaults true.

**Impact:** Applications cannot reason about a single predictable default, and many charts/scenes may animate simply because they were mounted.

**Required direction:** Establish a shared policy vocabulary (enabled/disabled, reduced motion, visibility, profile) while allowing 3D renderers to map it to their own scene/engine mechanisms. New simple chart construction should be static by default. Preserve explicit autoplay for intentional timeline experiences, but require it to be opt-in for newly introduced APIs.

### A1-09 — 3D animation pass is currently a placeholder

`tenun_3d_core/lib/compiler/pass/animation_pass.dart` only checks `enableAnimations`; the enabled path has no implementation.

**Impact:** The configuration suggests a capability that the compiler currently does not execute.

**Required direction:** Document the current limitation, add tests for disabled/enabled behavior as the pass becomes real, and do not route 3D animation through 2D `AnimationController` abstractions. Keep scene animation data/compiler contracts in 3D Core.

### A1-10 — Existing tests validate lifecycle, not performance contracts

The current `tenun/test/chart_animation_system_test.dart` covers safe disposal, late operations and mixin lifecycle. It does not assert that static mode creates zero tickers, that reduced-motion disables animation, that geometry work is cached, that frame updates avoid widget rebuilds, or that live updates are bounded.

**Impact:** Regressions in the most important product promise—static charts remain lightweight—can pass the current tests.

**Required direction:** Add contract tests first, then reproducible profile-mode benchmarks and memory/allocation observations. Do not assert universal FPS numbers in unit tests.

## Target architecture

1. **Policy resolution:** Resolve explicit chart settings, app-level defaults, accessibility/reduced-motion preferences, visibility and performance profile before creating animation resources.
2. **Static renderer path:** Render directly with no animation controller, ticker, animation listener, timer, interpolation buffer or scheduler.
3. **Shared 2D runtime:** Keep controller lifecycle, curves/presets, cancellation and reusable interpolation primitives in `tenun_core`.
4. **Renderer-owned effects:** Keep chart-specific drawing semantics in `tenun` and `tenun_pro`; do not move chart-family code into Core.
5. **Live data scheduler:** Coalesce updates, bound pending work, and animate from the last presented state to the newest accepted state.
6. **Layer-aware repaint:** Animate only dynamic layers. Static background/grid/axis/labels remain cached when their inputs do not change.
7. **3D isolation:** Keep 3D scene animation/compiler passes in `tenun_3d_core`, with aligned policy defaults but no dependency on the 2D renderer.
8. **Accessibility:** Respect reduced motion and app-level animation disablement. Animation must never be the only way to perceive data changes.

## Sequenced implementation plan

| Milestone | Deliverable | Main owner |
|---|---|---|
| A1 | This cross-package inventory and architecture audit | `tenun_core` |
| A2 | Static/disabled policy and zero-ticker contract | `tenun_core` |
| A3 | Repaint-only controller integration and cancellable/coalesced lifecycle | `tenun_core` |
| A4 | Reusable interpolation and cached path-progress geometry | `tenun_core` |
| A5 | Migrate standard 2D chart families without public API regressions | `tenun` |
| A6 | Rework Bar Race frame interpolation, ranking and paint allocations | `tenun_pro` |
| A7 | Align 3D policy defaults and implement/test the 3D animation pass | `tenun_3d_core` / `tenun_3d` |
| A8 | Reduced-motion, visibility pause, streaming coalescing and adaptive profiles | Cross-package |
| A9 | Benchmarks, regression budgets and examples/docs | Cross-package |

## Compatibility and implementation constraints

- Do not remove or rename existing public animation types in the audit milestone.
- Do not force Lite/simple users to configure an animation profile.
- Do not make `tenun_core` depend on `tenun`, Pro, or 3D packages.
- Do not introduce a second 2D animation engine in Pro.
- Do not make static rendering depend on animation packages or animation controllers.
- Keep existing Bar Race controls and frame semantics while changing its internal execution model.
- Keep chart hit testing and tooltip anchors synchronized with the exact geometry currently painted.
- Keep PRs milestone-scoped; A1 is architecture/documentation only.

## Validation evidence and limitations

This audit is based on the current default-branch source at the time of writing, including:

- `tenun_core/lib/core/chart_animation_system.dart`
- `tenun_core/lib/core/chart_painter_base.dart`
- `tenun_core/lib/core/chart_render_pipeline.dart`
- `tenun/test/chart_animation_system_test.dart`
- `tenun_pro/lib/src/charts/advanced_cartesian/bar/bar_race_chart.dart`
- `tenun_3d_core/lib/compiler/pass/animation_pass.dart`
- `tenun_3d_core/lib/compiler/render_settings.dart`
- `tenun_3d_core/lib/compiler/chart_3d_config.dart`

The audit was source-inspected through GitHub. No local Flutter SDK was attached, so no Dart formatting, analysis, widget tests or device benchmarks were run for this documentation-only milestone.
