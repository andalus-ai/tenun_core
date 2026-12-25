# Core package release

Tenun Core releases are published to pub.dev from a version-matching Git tag.

## One-time pub.dev setup

Configure a **trusted publisher** for the `tenun_core` package on pub.dev with:

- Provider: GitHub Actions
- Repository: `andalus-ai/tenun_core`
- Workflow: `.github/workflows/publish.yml`
- Environment: leave unset unless the repository explicitly adopts a protected GitHub environment

The publisher uses GitHub's OIDC identity. Do not add a long-lived pub.dev token or store publishing credentials as repository secrets.

## Release procedure

1. Update `version` in `pubspec.yaml` and add the corresponding entry to `CHANGELOG.md`.
2. Merge the release changes to `main`; ensure Core CI passes.
3. Create and push an annotated tag whose name is the package version prefixed with `v` (for example, `v0.1.5`).
4. The tag workflow verifies that the tag matches `pubspec.yaml`, resolves dependencies, analyzes, runs tests, performs `dart pub publish --dry-run`, and publishes.
5. Verify the published version on pub.dev before updating dependent packages.

The workflow intentionally does not create tags or publish from pull requests. Publishing requires the trusted publisher to be configured on pub.dev first.
