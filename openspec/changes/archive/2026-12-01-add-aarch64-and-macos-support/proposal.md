# Proposal

## Why

`jvm-toolchain` currently pins only `x86_64` recipes (`recipes/java21.x86_64.json` and `recipes/maven3.9.x86_64.json`), so running `./build.sh` on an Apple Silicon Mac (`arm64` -> `aarch64`) or a native Linux `aarch64` host fails with an unsupported-architecture error. With `sandbox-container` `sandbox-ref-47` (native macOS managed command) and `sandbox-ref-48` (enforcing SELinux toolchain library labeling), Apple Silicon operators can install and register Java 21 and Maven 3.9 natively from the Mac terminal once reviewed `aarch64` variants are published.

## What Changes

- Publish `recipes/java21.aarch64.json` pinning Temurin `21.0.13` to the verified `linux/arm64/v8` manifest child (`docker.io/library/eclipse-temurin@sha256:9919f7eb065001785f3c6491886b871385d9b9039f1c0efa0d0bb2c57b6e1b62`) of the same OCI index already used by `recipes/java21.x86_64.json`.
- Publish `recipes/maven3.9.aarch64.json` pinning Maven `3.9.16` to the verified `linux/arm64/v8` manifest child (`docker.io/library/maven@sha256:71a6832f657180ea206901ffc548c0e73a257cb09b4912619177586d0268d59c`) of the same OCI index already used by `recipes/maven3.9.x86_64.json`.
- Update `README.md` to document dual-architecture (`x86_64` and `aarch64`) support and the native Apple Silicon macOS operator workflow (Model B, running `./build.sh` and the printed dependency-ordered registration commands directly from the Mac terminal).
- Extend `tests/test_build_sh.py` and `tests/build_ps1_tests.ps1` to validate both `aarch64` recipes, `--arch aarch64` / `--arch arm64` (`-Arch aarch64` / `-Arch arm64`) installation, updated unsupported-architecture reporting (`aarch64, x86_64`), and updated `README.md` checks.

## Capabilities

### New Capabilities

### Modified Capabilities
- `jvm-toolchain`: Add reviewed `recipes/java21.aarch64.json` and `recipes/maven3.9.aarch64.json` variants, update architecture selection and unsupported-architecture scenarios, and document the native Apple Silicon macOS workflow.

## Impact

- New recipe files: `recipes/java21.aarch64.json` and `recipes/maven3.9.aarch64.json` (zero changes required to `build.sh`, `build.ps1`, `mirrors/maven-central.json`, or `tests/smoke-*.sh`).
- Updated documentation: `README.md`.
- Updated host tests: `tests/test_build_sh.py` and `tests/build_ps1_tests.ps1`.
- No breaking changes for `x86_64` operators.
