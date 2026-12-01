# Tasks

## 1. ARM64 Java 21 and Maven 3.9 recipes and host tests

- [x] 1.1 Create `recipes/java21.aarch64.json` (`sha256:9919f7eb065001785f3c6491886b871385d9b9039f1c0efa0d0bb2c57b6e1b62`) and `recipes/maven3.9.aarch64.json` (`sha256:71a6832f657180ea206901ffc548c0e73a257cb09b4912619177586d0268d59c`) with LF and no BOM; update `tests/test_build_sh.py` and `tests/build_ps1_tests.ps1` to validate both `aarch64` recipes, `--arch aarch64` / `--arch arm64` (`-Arch aarch64` / `-Arch arm64`) installation, and unsupported-architecture errors listing `aarch64, x86_64`, and verify with `python3 -m unittest discover -s tests -v`.

## 2. macOS Model B and dual-architecture documentation

- [x] 2.1 Update `README.md` (intro, Architecture status table, and `macOS (Apple Silicon Podman Machine)` section) for dual-architecture support and the native Mac terminal workflow (Model B, `sandbox-ref-47+` and `sandbox-ref-48+`), update `ReadmeTests` in `tests/test_build_sh.py`, and verify with `python3 -m unittest discover -s tests -v`, ShellCheck, `git diff --check`, and `openspec validate add-aarch64-and-macos-support --strict`.

## Follow-up after closure

- On an Apple Silicon Mac (`libkrun` Podman Machine, SELinux `Enforcing`, `sandbox-ref-48+`): run `./build.sh` from a shared checkout (`~/kits/jvm-toolchain`), register `java21` then `maven3.9` and optionally `maven-central`, and run `bash tests/smoke-jvm.sh` and `bash tests/smoke-maven-mirror.sh`.
- On Windows PowerShell 5.1 / 7: run `tests\build_ps1_tests.ps1`.
