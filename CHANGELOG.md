# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.0.0] - 2026-12-11

### Added

First stable release. Pinned components:

- Eclipse Temurin 21.0.13.1 (`docker.io/library/eclipse-temurin`, digest-pinned)
- Apache Maven 3.9.16 (`docker.io/library/maven`, digest-pinned)
- Maven Central mirror profile

### Release process

- Published as a GitHub Release with reproducible source archives, `SHA256SUMS` and build provenance attestations, gated by kit CI and the operator smoke record `release-smoke.json` (x86_64 and aarch64).
