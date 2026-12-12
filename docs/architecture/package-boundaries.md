# Tenun Core package boundaries

## Responsibility
`tenun_core` is the tier-neutral foundation shared by the free and commercial Tenun packages. It owns reusable contracts and primitives, not chart catalog policy or commercial entitlements.

## Allowed dependency graph
```
tenun -> tenun_core
tenun_pro -> tenun -> tenun_core
tenun_pro -> tenun_core
```

No reverse dependency is allowed. Core must remain usable without installing either higher-level package.

## Ownership
- Shared chart/data models and serialization primitives.
- Renderer-neutral contracts and capability descriptions.
- Registry interfaces and validation primitives.
- Tier-neutral theme and interaction contracts.
- Shared utilities only when multiple packages need the same semantics.

## Exclusions
- Commercial chart implementations and licensing policy.
- Application-level Flutter dashboard composition.
- Duplicated chart-specific models that belong to one chart family.
- Pro-specific export, synchronization, or drill-down policy unless reduced to a truly generic contract.

## Public API policy
Only documented exports from `lib/tenun_core.dart` are stable public API. Keep implementation details private under `lib/src`. Any schema or contract change must include compatibility tests and release notes.
