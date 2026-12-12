# Core capability ownership audit

Status: M1 baseline audit. This document records the current package inventory before code is moved or public APIs are changed.

## Intended responsibility

`tenun_core` is the tier-neutral runtime and contract package shared by `tenun` and `tenun_pro`. It owns:

- Stable chart data and configuration contracts.
- Rendering lifecycle, painter/widget primitives, and shared axes, labels, legends, titles, and tooltips.
- Theme, interaction, controller, and viewport contracts.
- Validation, normalization, diagnostics, and data-shape utilities.
- Registry interfaces and capability metadata that do not encode commercial entitlements.
- Shared cache, sampling, and animation primitives where they are renderer-independent.

It must not own chart-family product implementations, Pro licensing/entitlement policy, application-specific dashboards, or commercial distribution decisions.

## Current inventory (observed on the M0 baseline)

The package currently exposes a broad API through `lib/tenun_core.dart` and has 97 Dart files under `lib/`.

| Area | Current paths / examples | M1 disposition |
|---|---|---|
| Configuration and data contracts | `core/base_config.dart`, `chart_model.dart`, `series.dart`, `json_value.dart` | Keep; establish canonical model/config contracts. |
| Rendering and widget lifecycle | `chart_render_pipeline.dart`, `chart_painter_base.dart`, `render_layer.dart`, `widget/tenun_widget.dart` | Keep; separate public contracts from implementation details. |
| Validation and diagnostics | `chart_config_validator.dart`, `chart_payload_doctor.dart`, `chart_runtime_diagnostics.dart` | Keep; consolidate shared validation entrypoints. |
| Registry and manifests | `chart_registry.dart`, `registry/chart_family_manifest.dart`, `registry/registry_tools_core.dart` | Keep only tier-neutral registration contracts and metadata. |
| Export | `chart_export*.dart`, `chart_zip_store_writer.dart`, `widget/exportable_tenun_chart.dart` | Audit: generic export contracts may stay; concrete commercial delivery/workflow features belong in Pro. |
| Runtime performance | `chart_cache.dart`, `picture_cache.dart`, `data_sampler.dart`, `chart_viewport_culling.dart`, `chart_async_processor.dart` | Keep generic primitives; define lifecycle, bounds, and ownership. |
| Zoom and synchronization | `core/zoom/*`, `chart_sync_group.dart` | Keep renderer-neutral interaction contracts and controllers. |

## Consolidation findings to resolve

- The public barrel exports implementation-heavy and low-level files alongside stable contracts. M1 should introduce deliberate API groupings without abruptly removing existing exports.
- Both `chart_error_boundary.dart` and the misspelled `chart_error_boundry.dart` exist. Determine whether the latter is a compatibility shim or duplicate implementation; retain a deprecated forwarding export only if external usage requires it.
- Both singular/plural JSON completion files exist (`chart_json_option_completion.dart` and `chart_json_option_completions.dart`). Compare their responsibilities before consolidating; do not delete based on filenames alone.
- Export has many narrowly split files. Separate format/value contracts from job orchestration, archive storage, delivery, and UI controls before deciding which pieces are core.
- `tenun_core` currently declares dependencies on `benchmark_harness`, `image`, and `intl`. Audit imports and move dependencies to the narrowest package that actually uses them; core should not retain dependencies solely for Pro or examples.

## Dependency and ownership rules

- `tenun` may depend on `tenun_core`.
- `tenun_pro` may depend on `tenun` and `tenun_core`.
- `tenun_core` must not depend on either higher-level package.
- A chart family has one canonical implementation. Pro may wrap or extend a free chart through public extension points, but must not copy the free implementation.
- Licensing and entitlement checks belong at Pro distribution/feature boundaries, not in core rendering or chart models.

## Safe M1 sequence

1. Add characterization tests for existing public behavior and export paths.
2. Classify each public symbol as contract, implementation, compatibility alias, or product feature.
3. Resolve duplicate implementations with forwarding/deprecation periods where needed.
4. Add capability-neutral registry and renderer contracts only where current call sites demonstrate a need.
5. Migrate consumers incrementally; keep existing barrel exports source-compatible through the transition.
6. Remove legacy exports only in a separately versioned breaking release with migration guidance.

## Acceptance criteria

- No reverse dependency from core to `tenun` or `tenun_pro`.
- No duplicated chart-family implementation introduced during consolidation.
- Public exports have documented ownership and compatibility status.
- Core tests cover registry, config validation, rendering lifecycle, and interaction contracts.
- Dependency declarations match actual imports.
- Existing consumers compile before any deprecated API is removed.
