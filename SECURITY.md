# Security Policy

## Supported versions

Security fixes apply to the latest tagged release (`vX.Y.Z`) on `main`.

## Trust boundaries

- EasyBuild recipes, patches, and source archives are executable build inputs;
  review untrusted recipes before building or publishing them.
- `tools.yaml` pins release asset SHA-256 digests for `stackhands` binaries;
  treat `tools.yaml`, `pixi.lock`, and release checksums as part of the
  security surface.
- Run builds under a dedicated account or scheduler allocation with
  least-privilege credentials and without unrelated secrets in the build
  environment.

## Reporting a vulnerability

Please **do not** open a public GitHub issue for security vulnerabilities.

Email the maintainer privately at [rgoswami@ieee.org](mailto:rgoswami@ieee.org)
with the affected version, a description, a minimal reproducer, and the
expected impact. Do not include credentials or private site configuration.

### Response targets

- Acknowledgment: within 2 business days.
- Initial triage and remediation timeline: within 5 business days.

## Safe harbor

Good-faith security research that avoids service disruption, data destruction,
and privacy violations is welcome and will not be pursued legally.
