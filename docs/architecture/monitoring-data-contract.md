# Monitoring data contract

## Scope

M1 introduces renderer-neutral monitoring snapshots in `tenun_core`. It does
not introduce a collector, polling loop, stream transport, alert manager,
dashboard layout engine, or a second chart renderer.

The host application owns collection, authentication, transport, retention,
sampling cadence, and alert delivery. Tenun consumes immutable snapshots.

## Public models

- `MonitoringMetric`: identity, display name, current value, unit,
  description, update timestamp, optional previous value, thresholds, and a
  bounded list of samples.
- `MetricSample`: timestamped numeric observation with optional string tags.
- `MetricThresholds`: optional low/high warning and critical boundaries.
- `MonitoringStatus`: healthy, warning, critical, or unknown.
- `MonitoringTrend`: rising, falling, stable, or unknown.

Status is `unknown` when a metric has no thresholds. Threshold boundaries are
inclusive; critical boundaries take precedence over warning boundaries.
Thresholds are directional: low-side critical <= warning and high-side
warning <= critical. Values and timestamps are validated at construction or
JSON decoding.

## Serialization

Models use stable, explicit JSON keys and ISO-8601 timestamps. Consumers should
persist the serialized shape with their dashboard/configuration version.
Unknown future fields are ignored by the current decoder. Invalid required
values fail with an argument or format error instead of silently becoming zero.

## Rendering integration

M1 deliberately reuses existing chart types and renderers:

- KPI values use the existing indicator/KPI presentation where available.
- Compact trends use the existing sparkline renderer.
- Threshold bands and time-series lines build on existing Cartesian chart
  configuration and reference-line primitives.
- Gauge/progress rendering stays in the existing radial/indicator families.

No chart family should be reimplemented solely to accept a monitoring metric.
A later Tenun integration milestone may add adapters that convert these models
to existing chart configs.

## Performance and lifecycle

- Keep sample windows bounded by the application or adapter.
- Do not add timers, streams, controllers, or tickers to these data models.
- Static chart rendering remains the default.
- Live updates should replace immutable snapshots and be coalesced by the host;
  do not trigger a full chart rebuild for every transport event.
- Any animated rendering remains opt-in and must follow the existing reduced
  motion, visibility, and ticker lifecycle contracts.

## Bounded live sample windows

`MonitoringMetricWindow` is an optional host-side retention helper for
append-oriented monitoring feeds. It retains only the newest configured
number of samples and maintains minimum/maximum values with monotonic queues,
so appends and evictions update extrema in amortized O(1) time.

- Samples must be appended in nondecreasing timestamp order. Equal timestamps
  are allowed.
- `appendAll` validates the complete batch before mutation and advances
  the window revision once, making it suitable for coalesced UI updates.
- `samples` returns an immutable O(n) snapshot. Converting that snapshot
  into a chart `Series` still copies the data; this helper does not claim
  zero-copy rendering or incremental chart-painter updates.
- Historical corrections, backfills, and reordered samples use
  `replaceSamples`, which validates first and rebuilds extrema in O(n).
- The window contains no timers, streams, transport clients, or Flutter
  rendering dependencies. The host still owns ingestion cadence, concurrency,
  retention policy, and chart update scheduling.
