# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Changed

- The shared release files (`.github/scripts/`, `.github/workflows/` and
  `tests/test_reference_copy.py`) moved from `kit-ref-6` to `kit-ref-9`
  (through `kit-ref-7` and `kit-ref-8`), following the monorepo's rename from
  `hull-core` to `hull`.

### Fixed

- The registration hint of `build.sh` and `build.ps1` names every Hull
  wrapper, `hull-opal` included, in the order of `README.md`.
- `README.md` says where the toolchain and mirror libraries live on each
  platform. Recreating the Windows or macOS Podman Machine keeps mirror
  profiles and recipe snapshots on the host: accept the restore prompt of
  `--hull-setup`, or run `hull-core --hull-toolchain restore`, instead of
  registering the recipes and the mirror profile again.
- The Windows host CA commands in `README.md` name the dedicated `hull`
  Podman Machine.
- `README.md` names the seven Hull products, `podman.exe` with WSL instead of
  Podman Desktop, the `hull` Podman Machine (which wrappers start and stop),
  the `-MirrorName`, `-MirrorDefault` and `-NoRegisterHint` parameters of
  `build.ps1`, and `tests\build_ps1_tests.ps1` on both Windows test commands
  (plus `pwsh` on Linux or macOS).
- The `check_trusted_dir` docstring in `build.sh` names `hull` instead of
  `hull-core`.

## [1.1.0] - 2026-12-21

### Changed

- The `maven3.9` recipes need Hull `v1.2.0` or later, whose sessions provide the guest cache `/hull-cache` and the per-session scratch `/hull-scratch` (hull-core `hull-ref-18` and later). `MAVEN_OPTS` is now `-Dmaven.repo.local=/hull-cache/maven/repository -Djava.io.tmpdir=/hull-scratch`: the local repository is kept across sessions of the same project instead of the session's 128 MiB `/tmp`, and Maven's temporary files go to the executable scratch, so jansi loads its native library and the startup warning is gone. `java21` is unchanged. The smoke tests stop with a pointer to the README prerequisites in a session that lacks the two directories.
- The README installs, upgrades and rolls back the kit from its verified GitHub Release, extracted under `~/kits/` or `C:\Kits\`, instead of a clone of `main`. Cloning, smoke tests and host unit tests moved to the section "Maintainers: working from a clone".
- When the kit has no `tests/` directory to register from, `build.sh` and `build.ps1` now tell the operator to move the kit into a subdirectory such as `~/kits/` or `C:\Kits\`, instead of cloning it again.
- The release packaging (hull-core `kit-ref-4`) refuses a README whose release archive names or download paths name another version than `VERSION`, or that names no archive of `VERSION`.

### Pinned components

- Eclipse Temurin `21.0.13.1` (`docker.io/library/eclipse-temurin`, digest-pinned per architecture)
- Apache Maven `3.9.16` (`docker.io/library/maven`, digest-pinned per architecture)
- Maven Central mirror profile (`maven-central-mirror-1`)

## [1.0.0] - 2026-12-11

### Added

First stable release. Pinned components:

- Eclipse Temurin 21.0.13.1 (`docker.io/library/eclipse-temurin`, digest-pinned)
- Apache Maven 3.9.16 (`docker.io/library/maven`, digest-pinned)
- Maven Central mirror profile

### Fixed

- On Windows, `build.ps1` publishes each toolchain recipe with the read-only attribute, so `--hull-toolchain add` accepts it under default DrvFS permissions; a rebuild replaces a read-only recipe.

### Release process

- Published as a GitHub Release with reproducible source archives, `SHA256SUMS` and build provenance attestations, gated by kit CI and the operator smoke record `release-smoke.json` (x86_64 and aarch64).
