# Spec Delta

## MODIFIED Requirements

### Requirement: Publish pinned Java 21 and Maven 3.9 recipes
The project SHALL publish schema 2 recipes `recipes/java21.<arch>.json` and `recipes/maven3.9.<arch>.json` for both `x86_64` and `aarch64`. `java21` SHALL extract `/opt/java/openjdk` from digest-pinned `eclipse-temurin`, set `JAVA_HOME`, and check `java -version`. `maven3.9` SHALL extract `/usr/share/maven` from digest-pinned `maven`, require `java21`, set `MAVEN_HOME` and `MAVEN_OPTS`, declare `registries: ["maven-central"]`, and check `mvn -v`.

#### Scenario: Recipes pin Temurin 21.0.13 and Maven 3.9.16 by OCI digest
- **WHEN** an operator or test inspects `recipes/java21.x86_64.json` and `recipes/maven3.9.x86_64.json`
- **THEN** both conform to sandbox toolchain schema 2, pin `docker.io/library/eclipse-temurin@sha256:0a3f329821dcadf54b2a3033a15e2e9f007069a9db43d7f51897e6b80e726b07` and `docker.io/library/maven@sha256:99e61abcff91a9b1333463bd8451fb18495d6eba9250ac66a338b518f8278320`, and `maven3.9` declares `requires: ["java21"]` and `registries: ["maven-central"]`

#### Scenario: Recipes pin Temurin 21.0.13 and Maven 3.9.16 for aarch64 by OCI digest
- **WHEN** an operator or test inspects `recipes/java21.aarch64.json` and `recipes/maven3.9.aarch64.json`
- **THEN** both conform to sandbox toolchain schema 2, pin the verified `linux/arm64/v8` manifests `docker.io/library/eclipse-temurin@sha256:9919f7eb065001785f3c6491886b871385d9b9039f1c0efa0d0bb2c57b6e1b62` and `docker.io/library/maven@sha256:71a6832f657180ea206901ffc548c0e73a257cb09b4912619177586d0268d59c`, and keep the same versions, environment, dependencies, registries, notes, and checks as the `x86_64` recipes

#### Scenario: Register both toolchains in dependency order
- **WHEN** an operator runs the printed `--container-toolchain add` commands for `java21` then `maven3.9` with any shared wrapper
- **THEN** `/toolchains/java21` and `/toolchains/maven3.9` are installed, verified offline against the runtime image, and listed in `/toolchains/toolchains.md`

### Requirement: Install recipes and mirror profile outside the kit
`build.sh` (Linux, standalone WSL2, macOS) and `build.ps1` (Windows PowerShell 5.1 and 7) SHALL install the architecture-matched `java21` and `maven3.9` recipes and the Maven Central mirror profile without calling Podman or building images. Each SHALL support `--arch`/`-Arch` (auto-detected, normalizing `amd64`/`x64` and `arm64`), `--recipe-dir`/`-RecipeDir`, optional `--mirror-name`/`-MirrorName` and `--mirror-default`/`-MirrorDefault`, and `0700` directory permissions on Unix.

#### Scenario: Default install on Linux or WSL2
- **WHEN** a non-root operator runs `./build.sh` on `x86_64` with `XDG_CONFIG_HOME` unset
- **THEN** `~/.config/jvm-toolchain` exists with mode `0700`, holds exact byte copies `java21-21.0.13.json`, `maven3.9-3.9.16.json`, and `maven-central-mirror-1.json`, and leaves no temporary files behind

#### Scenario: Install on aarch64 or Apple Silicon macOS
- **WHEN** a non-root operator runs `./build.sh` on an `aarch64` Linux host or an Apple Silicon Mac (`arm64`), or passes `--arch aarch64` / `--arch arm64` (or `-Arch aarch64` / `-Arch arm64` in `build.ps1`)
- **THEN** `java21-21.0.13.json` and `maven3.9-3.9.16.json` match `recipes/java21.aarch64.json` and `recipes/maven3.9.aarch64.json` byte for byte alongside `maven-central-mirror-1.json` without calling Podman

#### Scenario: Default install on Windows
- **WHEN** an operator runs `.\build.ps1` on `x86_64` from Windows PowerShell 5.1 or PowerShell 7 with the kit on a local drive
- **THEN** `%LOCALAPPDATA%\jvm-toolchain` holds `java21-21.0.13.json`, `maven3.9-3.9.16.json`, and `maven-central-mirror-1.json` (LF, UTF-8 without BOM) without using the Podman machine

#### Scenario: Custom mirror name and default flag
- **WHEN** an operator passes `--mirror-name corporate-maven --mirror-default` (or PowerShell equivalents)
- **THEN** `corporate-maven-mirror-1.json` is written atomically with `"name": "corporate-maven"` and `"default": true`, while invalid mirror names fail before writing any file

#### Scenario: Atomic reinstall of the same versions
- **WHEN** the installed files already exist and the operator reruns `build.sh` or `build.ps1`
- **THEN** all three files are replaced atomically so readers never observe a partial file

#### Scenario: Unsupported architecture or unsafe path refused
- **WHEN** the requested architecture lacks reviewed `java21` or `maven3.9` recipes (for example `--arch riscv64`), `--recipe-dir`/`-RecipeDir` is inside the kit, `build.sh` runs as root or under a group/world-writable ancestor, or `build.ps1` uses a non-drive-letter path
- **THEN** the script exits nonzero before creating or modifying any file and reports an actionable diagnostic

### Requirement: Document operator workflows across host platforms
`README.md` SHALL cover native Linux, standalone WSL2, Windows Podman Machine, and Apple Silicon macOS Podman Machine. It SHALL document prerequisites, `build.sh` and `build.ps1`, dependency-ordered registration (`java21` then `maven3.9`), reverse-ordered removal (`maven3.9` then `java21`), separate optional Maven Central mirror registration (never advising `add` from `~`), the harmless jansi `/tmp` warning, `MAVEN_ARGS`, and both smoke tests.

#### Scenario: Operator follows README on Linux, WSL2, or Windows
- **WHEN** an operator follows `README.md` for their host platform
- **THEN** they have verified prerequisites, exact `build.sh`/`build.ps1` usage, dependency-ordered toolchain and separate mirror registration commands that pass wrapper location checks, reverse-order removal commands, and session smoke tests

#### Scenario: Operator checks macOS Apple Silicon status
- **WHEN** an operator reads the macOS section of `README.md`
- **THEN** it documents `recipes/java21.aarch64.json` and `recipes/maven3.9.aarch64.json` as reviewed and pinned, explains that `./build.sh` normalizes `arm64` to `aarch64` natively from the Mac terminal, and shows running the printed dependency-ordered `sandbox-container --container-toolchain add` and optional `--container-mirror add`/`verify` commands directly from the Mac terminal against a shared checkout under `$HOME`
