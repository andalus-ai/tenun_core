# Numeric axis scale architecture

## Purpose

`tenun_core` owns renderer-neutral numeric scale resolution. Chart packages
consume the resolved scale; individual painters must not independently invent
numeric domains, tick intervals, or data-to-screen transforms.

## Current contract

`ChartNumericScale.resolve` accepts the data extent, optional explicit bounds,
a target tick count, and an optional zero-inclusion policy. It returns an
immutable result containing:

- `min` and `max`: the resolved data-space domain;
- `interval`: the major numeric tick interval;
- `ticks`: immutable major tick values;
- `normalize(value)`: data-space to normalized [0, 1] conversion;
- `denormalize(position)`: normalized [0, 1] to data-space conversion.

The compatibility helper `ChartNumericScale.normalizeValue` resolves only the
numeric bounds and does not allocate a tick list. Renderers should still
resolve a complete scale once per layout/data revision and reuse it for all
points.

Automatic intervals use the familiar 1 / 2 / 2.5 / 5 / 10 progression. The
requested tick count is a target; readable intervals take precedence over an
exact count. Automatically derived bounds expand outward to the interval.
Explicit finite bounds remain authoritative.

Invalid/non-finite data extents are handled deterministically, and constant
datasets receive a finite padded domain. The engine does not own formatting,
locale, units, renderer geometry, or data collection.

## ChartAxisConfig integration

Linear and percent `ChartAxisConfig.computeTicks` and `normalize` delegate
to the same resolved scale. Consumers that need both operations should resolve
once and retain the result for the chart layout/render pass:

```dart
final scale = axis.resolveNumericScale(dataMin, dataMax);
final ticks = scale.ticks;
final normalized = scale.normalize(value);
```

This prevents the axis labels and plotted geometry from using subtly different
domains. Existing JSON fields and axis factories remain unchanged.

Time, logarithmic, and category scales retain their current behavior in this
first migration slice. They will be moved onto specialized scale contracts
rather than being forced into numeric linear semantics.

## Ownership boundaries

- Core owns domain resolution, major tick arithmetic, and normalized mapping.
- Chart packages own axis layout, label measurement, painting, and interaction.
- Locale/unit formatting remains a separate formatter concern.
- Data adapters own extraction and aggregation; they pass finite extents to
  the scale engine.
- 3D packages may reuse the numeric scale contract but own camera and
  coordinate-space transforms.

## Safety and performance

- Scale results and tick collections are immutable.
- Tick generation is bounded.
- Scale resolution is deterministic and side-effect free.
- Resolve once per layout/data revision and reuse the result during painting;
  do not resolve scales repeatedly for each point or frame.
- Do not add timers, streams, Flutter widgets, or renderer dependencies here.

## Follow-up work

1. Add time/calendar-aware intervals and timezone-aware tick generation.
2. Add logarithmic and symlog domain validation and tick policies.
3. Add explicit zero inclusion, padding, and nice-domain policies to the
   serialized axis configuration where compatibility permits.
4. Add locale-aware precision, SI-prefix, and unit formatters that consume
   resolved scale metadata.
5. Migrate chart-family painters to retain one resolved scale per layout pass.
