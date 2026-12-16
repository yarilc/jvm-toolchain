# jvm-toolchain Specification

## Purpose

Provides standalone, reproducible Java 21 and Maven 3.9 toolchain recipes and a companion Maven Central dependency mirror profile for the shared sandbox toolchain and mirror libraries.

## Requirements

### Requirement: Publish pinned Java 21 and Maven 3.9 recipes
The project SHALL publish schema 2 recipes `recipes/java21.<arch>.json` and `recipes/maven3.9.<arch>.json` for both `x86_64` and `aarch64`. `java21` SHALL extract `/opt/java/openjdk` from digest-pinned `eclipse-temurin`, set `JAVA_HOME`, and check `java -version`. `maven3.9` SHALL extract `/usr/share/maven` from digest-pinned `maven`, require `java21`, set `MAVEN_HOME` and `MAVEN_OPTS=-Dmaven.repo.local=/hull-cache/maven/repository -Djava.io.tmpdir=/hull-scratch`, declare `registries: ["maven-central"]`, and check `mvn -v`.

#### Scenario: Recipes pin Temurin 21.0.13.1 and Maven 3.9.16 by OCI digest
- **WHEN** an operator or test inspects `recipes/java21.x86_64.json` and `recipes/maven3.9.x86_64.json`
- **THEN** both conform to sandbox toolchain schema 2, pin `docker.io/library/eclipse-temurin@sha256:e96f80a2a47215f3bab2927bbdae032cbd0bee7a402a5efd0a6b55e8dc55771a` and `docker.io/library/maven@sha256:99e61abcff91a9b1333463bd8451fb18495d6eba9250ac66a338b518f8278320`, and `maven3.9` declares `requires: ["java21"]` and `registries: ["maven-central"]`

#### Scenario: Recipes pin Temurin 21.0.13.1 and Maven 3.9.16 for aarch64 by OCI digest
- **WHEN** an operator or test inspects `recipes/java21.aarch64.json` and `recipes/maven3.9.aarch64.json`
- **THEN** both conform to sandbox toolchain schema 2, pin the verified `linux/arm64/v8` manifests `docker.io/library/eclipse-temurin@sha256:d0f10a14974ebf2f1902a4d1930a30e88f852a41766fbe8468e18b4b4f346dec` and `docker.io/library/maven@sha256:71a6832f657180ea206901ffc548c0e73a257cb09b4912619177586d0268d59c`, and keep the same versions, environment, dependencies, registries, notes, and checks as the `x86_64` recipes

#### Scenario: Register both toolchains in dependency order
- **WHEN** an operator runs the printed `--hull-toolchain add` commands for `java21` then `maven3.9` with any shared wrapper
- **THEN** `/toolchains/java21` and `/toolchains/maven3.9` are installed, verified offline against the runtime image, and listed in `/toolchains/toolchains.md`

### Requirement: Publish a companion Maven Central mirror profile
The project SHALL ship `mirrors/maven-central.json` conforming to sandbox mirror schema 1 with `name: "maven-central"`, `revision: "1"`, `default: false`, and one Maven upstream (`id: "central"`, `ecosystem: "maven"`, `base_url: "https://repo1.maven.org/maven2/"`). The profile SHALL declare no LAN `addresses` or credentials.

#### Scenario: Inspect the bundled Maven Central mirror profile
- **WHEN** an operator or test loads `mirrors/maven-central.json`
- **THEN** it validates under sandbox mirror policy with `default: false` and `base_url: "https://repo1.maven.org/maven2/"`

### Requirement: Install recipes and mirror profile outside the kit
`build.sh` (Linux, standalone WSL2, macOS) and `build.ps1` (Windows PowerShell 5.1 and 7) SHALL install the architecture-matched `java21` and `maven3.9` recipes and the Maven Central mirror profile without calling Podman or building images. Each SHALL support `--arch`/`-Arch` (auto-detected, normalizing `amd64`/`x64` and `arm64`), `--recipe-dir`/`-RecipeDir`, optional `--mirror-name`/`-MirrorName` and `--mirror-default`/`-MirrorDefault`, and `0700` directory permissions on Unix.

#### Scenario: Default install on Linux or WSL2
- **WHEN** a non-root operator runs `./build.sh` on `x86_64` with `XDG_CONFIG_HOME` unset
- **THEN** `~/.config/jvm-toolchain` exists with mode `0700`, holds exact byte copies `java21-21.0.13.1.json`, `maven3.9-3.9.16.json`, and `maven-central-mirror-1.json`, and leaves no temporary files behind

#### Scenario: Install on aarch64 or Apple Silicon macOS
- **WHEN** a non-root operator runs `./build.sh` on an `aarch64` Linux host or an Apple Silicon Mac (`arm64`), or passes `--arch aarch64` / `--arch arm64` (or `-Arch aarch64` / `-Arch arm64` in `build.ps1`)
- **THEN** `java21-21.0.13.1.json` and `maven3.9-3.9.16.json` match `recipes/java21.aarch64.json` and `recipes/maven3.9.aarch64.json` byte for byte alongside `maven-central-mirror-1.json` without calling Podman

#### Scenario: Default install on Windows
- **WHEN** an operator runs `.\build.ps1` on `x86_64` from Windows PowerShell 5.1 or PowerShell 7 with the kit on a local drive
- **THEN** `%LOCALAPPDATA%\jvm-toolchain` holds `java21-21.0.13.1.json`, `maven3.9-3.9.16.json`, and `maven-central-mirror-1.json` (LF, UTF-8 without BOM) without using the Podman machine

#### Scenario: Custom mirror name and default flag
- **WHEN** an operator passes `--mirror-name corporate-maven --mirror-default` (or PowerShell equivalents)
- **THEN** `corporate-maven-mirror-1.json` is written atomically with `"name": "corporate-maven"` and `"default": true`, while invalid mirror names fail before writing any file

#### Scenario: Atomic reinstall of the same versions
- **WHEN** the installed files already exist and the operator reruns `build.sh` or `build.ps1`
- **THEN** all three files are replaced atomically so readers never observe a partial file

#### Scenario: Unsupported architecture or unsafe path refused
- **WHEN** the requested architecture lacks reviewed `java21` or `maven3.9` recipes (for example `--arch riscv64`), `--recipe-dir`/`-RecipeDir` is inside the kit, `build.sh` runs as root or under a group/world-writable ancestor, or `build.ps1` uses a non-drive-letter path
- **THEN** the script exits nonzero before creating or modifying any file and reports an actionable diagnostic

### Requirement: Print ordered separate registration commands
Unless `--no-register-hint`/`-NoRegisterHint` is given, each script SHALL print all installed file paths and shell-quoted registration commands from the kit directory (or `tests/` when the kit's parent contains the output directory): first `--hull-toolchain add` for `java21` then `maven3.9`, and separately optional `--hull-mirror add` and `verify` commands for the mirror profile. Neither script SHALL mutate sandbox libraries.

#### Scenario: Printed commands on Linux or WSL2
- **WHEN** `./build.sh` succeeds with the kit at `~/kits/jvm-toolchain`
- **THEN** stdout prints `cd <kit> && hull-core --hull-toolchain add <java21>` before `maven3.9`, followed separately by `cd <kit> && hull-core --hull-mirror add <mirror-profile>` and `hull-core --hull-mirror verify maven-central`

#### Scenario: Kit cloned directly in the home directory
- **WHEN** the kit's parent directory contains the output directory (for example `~/jvm-toolchain` or `C:\Users\me\jvm-toolchain` with the default recipe directory)
- **THEN** every printed registration command enters the kit's `tests` directory so both `--hull-toolchain add` and `--hull-mirror add` pass the wrappers' writable-mount check even with worktree scope enabled

#### Scenario: Printed commands on Windows
- **WHEN** `.\build.ps1` succeeds
- **THEN** stdout prints PowerShell commands using `Set-Location -LiteralPath '...'` and single-quoted Windows paths (with apostrophes doubled) for `java21`, then `maven3.9`, and separately for optional `--hull-mirror add` and `verify`

#### Scenario: Registration hint suppressed or script failed
- **WHEN** `--no-register-hint`/`-NoRegisterHint` is passed or either script exits nonzero
- **THEN** no registration command is printed

### Requirement: Document operator workflows across host platforms
`README.md` SHALL cover native Linux, standalone WSL2, Windows Podman Machine, and Apple Silicon macOS Podman Machine. It SHALL document prerequisites, `build.sh` and `build.ps1`, dependency-ordered registration (`java21` then `maven3.9`), reverse-ordered removal (`maven3.9` then `java21`), separate optional Maven Central mirror registration (never advising `add` from `~`), the Hull release it needs (sessions that set `HULL_CACHE_DIR=/hull-cache` and `HULL_SCRATCH_DIR=/hull-scratch`, without naming a `hull-ref-N` tag), where Maven keeps its repository and temporary files and that concurrent builds in two sessions of a project share the repository, `MAVEN_ARGS`, and both smoke tests.

#### Scenario: Operator follows README on Linux, WSL2, or Windows
- **WHEN** an operator follows `README.md` for their host platform
- **THEN** they have verified prerequisites, exact `build.sh`/`build.ps1` usage, dependency-ordered toolchain and separate mirror registration commands that pass wrapper location checks, reverse-order removal commands, and session smoke tests

#### Scenario: Operator checks macOS Apple Silicon status
- **WHEN** an operator reads the macOS section of `README.md`
- **THEN** it documents `recipes/java21.aarch64.json` and `recipes/maven3.9.aarch64.json` as reviewed and pinned, explains that `./build.sh` normalizes `arm64` to `aarch64` natively from the Mac terminal, and shows running the printed dependency-ordered `hull-core --hull-toolchain add` and optional `--hull-mirror add`/`verify` commands directly from the Mac terminal against a shared checkout under `$HOME`

### Requirement: Verify JVM offline and Maven mirror in a session
The project SHALL provide LF-encoded `tests/smoke-jvm.sh` and `tests/smoke-maven-mirror.sh`. Both SHALL first require `HULL_CACHE_DIR=/hull-cache` and `HULL_SCRATCH_DIR=/hull-scratch`. `tests/smoke-jvm.sh` SHALL verify `/toolchains/java21/env.sh`, `/toolchains/maven3.9/env.sh`, pinned Java and Maven versions, configured env vars, that `mvn -v` loads its native console library, and offline `javac`/`java` execution, cleaning up on exit. `tests/smoke-maven-mirror.sh` SHALL verify `MAVEN_ARGS`, `maven-settings.xml`, and Maven Central resolution through the local mirror.

#### Scenario: Offline JVM smoke test passes
- **WHEN** a developer runs `bash tests/smoke-jvm.sh` inside an offline sandbox session with `java21` and `maven3.9` registered
- **THEN** it verifies `21.0.13.1`, `3.9.16`, `JAVA_HOME=/toolchains/java21`, `MAVEN_HOME=/toolchains/maven3.9`, `MAVEN_OPTS=-Dmaven.repo.local=/hull-cache/maven/repository -Djava.io.tmpdir=/hull-scratch`, that `mvn -v` reports no failed native library load, compiles and runs a temporary Java class offline, exits `0`, and removes its temporary workspace directory

#### Scenario: Offline smoke test reports missing toolchain
- **WHEN** `bash tests/smoke-jvm.sh` runs in a session where `/toolchains/java21/env.sh` or `/toolchains/maven3.9/env.sh` is absent
- **THEN** it exits nonzero naming the missing toolchain with a diagnostic pointing to `README.md` and leaves no temporary directory behind

#### Scenario: Smoke test in a session of an older Hull
- **WHEN** `bash tests/smoke-jvm.sh` or `bash tests/smoke-maven-mirror.sh` runs in a session without `HULL_CACHE_DIR=/hull-cache` or `HULL_SCRATCH_DIR=/hull-scratch`
- **THEN** it exits nonzero before using the toolchains, with a message naming both variables and the README prerequisites, and leaves no file behind

#### Scenario: Mirror smoke test resolves a Maven Central artifact
- **WHEN** a developer runs `bash tests/smoke-maven-mirror.sh [groupId:artifactId:version]` in a `mirror` or `provider` session with an active Maven Central mirror profile
- **THEN** it verifies `MAVEN_ARGS` and `/opt/hull-egress/client/maven-settings.xml` point at `http://127.0.0.1:18081/mirror/`, compiles a temporary Maven project against the requested artifact using an isolated local repository, exits `0`, and removes its temporary workspace directory
