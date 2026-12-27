## 0.1.8

- Add explicit chart sample statuses for valid, missing, invalid, and non-finite observations.
- Preserve raw values and original source indices during normalization.
- Add gap segmentation with break-line behavior by default and explicit connect-across-missing opt-in.

## 0.1.7

- Add shared numeric axis domain and tick resolution.
- Stabilize fractional tick interval selection against floating-point boundary noise.
- Expose shared numeric scale normalization for chart renderers.

## 0.1.6

- migrate to material_ui


## 0.1.5

- Add cached immutable monitoring window snapshots with revision tracking.
- Add conversion from a window snapshot to a metric while preserving metadata.
- Reuse snapshots until the source window changes to support host-side update coalescing.

## 0.1.4

- Add shared reduced-motion policy resolution for chart animation requests.
- Add pause/resume lifecycle support to chart animation controllers and visibility-aware animation binding.
- Preserve the zero-ticker static path when animation is disabled.
- Add and maintain animation lifecycle contract coverage.

## 0.1.0

Spinning of the core from tenun to be more flexible


## 0.1.3

- Change to FontWeight again