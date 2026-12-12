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

## Implementation quality
- Add focused unit tests for contracts, serialization, validation, and registry behavior.
- Run `dart format --output=none --set-exit-if-changed .`, `dart analyze --fatal-infos`, and `flutter test`.
- Do not claim validation passed unless the commands were actually run.
