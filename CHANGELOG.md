# Changelog

All notable changes to this image are documented in this file.
Maintainer: **Daniel G. Cosenza from FNX Labs**.

<!-- changelog:auto -->

## [2.5.12] — 2026-11-29

### Added
- Initial hardened multi-arch (`linux/amd64`, `linux/arm64`) Debian 13 (`trixie-slim`) Uptime Kuma `2.5.12` rootless image with Node 24 LTS runtime, zero runtime `npm`, patched transitive npm dependencies (0 fixable CVEs in Trivy and Grype), fail-fast `/app/data` mount writability guard, live HTTP `HEALTHCHECK`, Cosign OIDC signing, SPDX/CycloneDX SBOMs, and SLSA Build L3 provenance.
