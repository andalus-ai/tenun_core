# Repository guidance

## Purpose and ownership
- This package is the tier-neutral foundation for the Tenun visualization ecosystem.
- Own shared data models, chart configuration primitives, contracts, registry abstractions, theme primitives, validation, and renderer-neutral foundations.
- Do not own Flutter application composition or commercial chart implementations.

## Dependency rules
- Core must not depend on `tenun`, `tenun_pro`, or application packages.
- Keep dependencies minimal and justify every new runtime dependency.
- Never introduce a dependency cycle across Tenun packages.

## API and compatibility
- Keep public exports deliberate and documented.
- Internal implementation belongs under `lib/src`.
- Version serialized schemas and avoid silently changing their meaning.
- Prefer capability contracts over concrete references to optional renderers.
- Preserve compatibility or document migration for breaking changes.

## Animation and adaptive rendering
- Own the shared 2D chart animation contracts and reusable runtime primitives here; chart-family effects remain in `tenun` or `tenun_pro`.
- Static/disabled animation must be a genuinely lightweight path: do not create tickers, animation controllers, listeners, timers, interpolation buffers, or schedulers when motion is disabled.
- New simple chart APIs should default to static rendering unless animation is explicitly requested; preserve legacy serialized behavior through documented compatibility/migration rules.
- Route animation ticks through `CustomPainter(repaint: animationRepaint)` or another narrowly scoped listenable; the shared mixin must not call chart `State.setState` per tick.
- Do not allocate full interpolated data lists/maps, sort complete datasets, or recompute path metrics inside per-frame paint/build callbacks.
- Keep geometry/data preprocessing outside the frame loop; use bounded caches/buffers with explicit invalidation and ownership.
- Coalesce live data updates and bound pending work; do not enqueue one animation per incoming update.
- Keep static render layers cacheable and animate only the layers whose visual state changes.
- Respect reduced-motion and application-level animation disablement; animation must never be the only way to perceive a data change.
- Keep 3D scene animation/compiler contracts in `tenun_3d_core`; do not add dependencies on 3D packages or route scene animation through the 2D renderer.
- See `docs/architecture/chart-animation-performance-audit.md` for the audited ownership map, findings, and milestone plan.

## Reduced-motion policy contract
- `ChartAnimationPolicy.resolveForContext` is the shared resolver for widget-level animation requests.
- `MediaQueryData.disableAnimations` is authoritative and must resolve every requested preset to `ChartAnimationPreset.none`.
- Renderers must resolve policy before allocating an animation controller so reduced-motion mode preserves the zero-ticker static path.
- Re-resolve when inherited media accessibility settings change; do not require consumers to manually rebuild chart configuration.

## Animation static-mode contract
- The default `ChartAnimationMixin` preset must remain `none`; opt-in motion must be explicit.
- A `none` or zero-duration preset must not create a Flutter `AnimationController` or ticker.
- Static mixin initialization must not allocate the chart animation wrapper/controller.
- Keep `ChartAnimationPreset.fromJson` legacy fallback behavior stable; new/simple APIs should use `fromJsonOrNone` when omitted animation means static.
- Advanced access to an underlying controller is valid only for an enabled animation; static mode must remain controller-free.

## Implementation quality
- Add focused unit tests for contracts, serialization, validation, and registry behavior.
- Add animation contract tests for zero-ticker static mode, painter repaint notifications, pause/resume, cancellable delayed replay, reduced motion, and update coalescing.
- Run `dart format --output=none --set-exit-if-changed .`, `dart analyze --fatal-infos`, and `flutter test`.
- Do not claim validation passed unless the commands were actually run.


## Animation path performance
- Repeated partial-path painting should pass a reusable `PathAnimationCache` to `PathAnimator.drawPartial`.
- Cached paths are immutable snapshots. Replace the Path object or call `cache.invalidate()` after any in-place mutation.
- Avoid calling `Path.computeMetrics()` from every animation tick when geometry has not changed.


## Visibility-aware animation lifecycle
- Keep visibility detection optional and host-controlled; Core must not add a mandatory visibility package dependency.
- Use `ChartAnimationVisibilityBinding` only for an already-enabled animation controller. Static/reduced-motion charts must not allocate the binding or subscribe to visibility notifications.
- A false visibility signal pauses without resetting progress; a true signal resumes only motion that was active when paused.
- The renderer owns and disposes its animation controller; the visibility binding owns only its listener subscription.
- Compose visibility with `TickerMode`: a renderer must not resume while either the host visibility signal or Flutter ticker lifecycle says inactive.
- Treat visibility as an optimization, never as the only mechanism for making data changes perceivable.


## Release compatibility
- When a public API used by `tenun` changes the minimum compatible Core version, update the Core package version and changelog in the same release milestone.
- Do not assume `main` source APIs are available from the published package version. Keep Tenun's published-dependency CI aligned with the minimum Core release that contains every imported API.
- Before publishing a Core release, run formatting, fatal-info analysis, and the complete test suite; record the exact commit and validation result. Coordinate downstream Tenun dependency updates only after the Core release is available from the package registry.


## Monitoring data contracts
- Keep monitoring snapshots and threshold semantics renderer-neutral in Core; host applications own collection, polling, streaming, retention, authentication, and alert delivery.
- Reuse existing chart families for KPI, sparkline, gauge, progress, and time-series rendering. Do not introduce duplicate chart widgets or a parallel monitoring renderer.
- Monitoring models must be immutable, validate finite numeric values, use explicit ISO-8601 timestamps, and expose deterministic JSON serialization.
- A metric without configured thresholds has `unknown` status; never infer healthy status from missing policy.
- Keep sample windows bounded by the host/adapter. Do not add timers, streams, tickers, or transport dependencies to monitoring data contracts.
- Preserve the static/ticker-free path. Live updates are immutable snapshot replacement and should be coalesced by the host.
- See `docs/architecture/monitoring-data-contract.md` for the M1 ownership and serialization contract.


## Bounded monitoring sample windows
- Use `MonitoringMetricWindow` when a host adapter needs a bounded,
  append-oriented sample buffer with rolling min/max. Do not add a second
  monitoring collector or chart renderer.
- Append timestamps in nondecreasing order. For historical corrections or
  reordered backfills, replace the complete sample window; never silently
  patch monotonic extrema with stale values.
- Treat `revision` as a logical snapshot version. Batch appends advance
  it once; callers should coalesce chart snapshot replacement around that
  boundary.
- `samples` is an immutable O(n) snapshot and chart `Series`
  construction still copies it. Do not claim zero-copy or incremental painter
  updates from this helper.
- Keep collection, transport, scheduling, concurrency, and alerting in the
  host application. Keep the helper synchronous and free of timers/streams.


## Revisioned monitoring snapshots
- Publish `MonitoringMetricWindow.snapshot` as the immutable boundary
  between append-oriented ingestion and chart consumers.
- Repeated snapshot reads within one revision must reuse the same immutable
  object; invalidate it only after a successful mutation.
- Use `snapshot.toMetric(baseMetric: ...)` to preserve metric metadata
  while replacing only its sample window.
- Hosts should coalesce feed events and publish a new metric object only when
  the window revision changes. Do not add stream subscriptions or scheduling
  to Core.
- Snapshot materialization is O(n) once per revision; do not claim incremental
  chart layout, zero-copy rendering, or per-sample painter updates.


## Numeric axis scale contract
- Use `ChartNumericScale` from `chart_numeric_scale.dart` for renderer-neutral numeric domain resolution, major tick generation, and data/normalized-coordinate conversion.
- Linear and percent `ChartAxisConfig` operations must resolve ticks and normalization from the same scale result; do not independently derive plot bounds in painters.
- Explicit finite min/max bounds are authoritative. Automatically derived bounds may expand outward to readable 1 / 2 / 2.5 / 5 / 10 intervals.
- Tick count is a target, not a guarantee. Keep generated tick lists bounded and immutable.
- Preserve existing time, logarithmic, and category scale semantics while migrating them deliberately in later scale-engine milestones.
- See `docs/architecture/numeric-axis-scale.md` for the ownership and migration contract.
