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
- **WHEN** an operator runs the printed `--hull-toolchain add` commands for `java21` then `maven3.9` with any shared wrapper
- **THEN** `/toolchains/java21` and `/toolchains/maven3.9` are installed, verified offline against the runtime image, and listed in `/toolchains/toolchains.md`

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
`README.md` SHALL cover native Linux, standalone WSL2, Windows Podman Machine, and Apple Silicon macOS Podman Machine. It SHALL document prerequisites, `build.sh` and `build.ps1`, dependency-ordered registration (`java21` then `maven3.9`), reverse-ordered removal (`maven3.9` then `java21`), separate optional Maven Central mirror registration (never advising `add` from `~`), the harmless jansi `/tmp` warning, `MAVEN_ARGS`, and both smoke tests.

#### Scenario: Operator follows README on Linux, WSL2, or Windows
- **WHEN** an operator follows `README.md` for their host platform
- **THEN** they have verified prerequisites, exact `build.sh`/`build.ps1` usage, dependency-ordered toolchain and separate mirror registration commands that pass wrapper location checks, reverse-order removal commands, and session smoke tests

#### Scenario: Operator checks macOS Apple Silicon status
- **WHEN** an operator reads the macOS section of `README.md`
- **THEN** it documents `recipes/java21.aarch64.json` and `recipes/maven3.9.aarch64.json` as reviewed and pinned, explains that `./build.sh` normalizes `arm64` to `aarch64` natively from the Mac terminal, and shows running the printed dependency-ordered `hull-core --hull-toolchain add` and optional `--hull-mirror add`/`verify` commands directly from the Mac terminal against a shared checkout under `$HOME`

### Requirement: Verify JVM offline and Maven mirror in a session
The project SHALL provide LF-encoded `tests/smoke-jvm.sh` and `tests/smoke-maven-mirror.sh`. `tests/smoke-jvm.sh` SHALL verify `/toolchains/java21/env.sh`, `/toolchains/maven3.9/env.sh`, pinned Java and Maven versions, configured env vars, and offline `javac`/`java` execution, cleaning up on exit. `tests/smoke-maven-mirror.sh` SHALL verify `MAVEN_ARGS`, `maven-settings.xml`, and Maven Central resolution through the local mirror.

#### Scenario: Offline JVM smoke test passes
- **WHEN** a developer runs `bash tests/smoke-jvm.sh` inside an offline sandbox session with `java21` and `maven3.9` registered
- **THEN** it verifies `21.0.13`, `3.9.16`, `JAVA_HOME=/toolchains/java21`, `MAVEN_HOME=/toolchains/maven3.9`, `MAVEN_OPTS=-Dmaven.repo.local=/tmp/m2`, compiles and runs a temporary Java class offline, exits `0`, and removes its temporary workspace directory

#### Scenario: Offline smoke test reports missing toolchain
- **WHEN** `bash tests/smoke-jvm.sh` runs in a session where `/toolchains/java21/env.sh` or `/toolchains/maven3.9/env.sh` is absent
- **THEN** it exits nonzero naming the missing toolchain with a diagnostic pointing to `README.md` and leaves no temporary directory behind

#### Scenario: Mirror smoke test resolves a Maven Central artifact
- **WHEN** a developer runs `bash tests/smoke-maven-mirror.sh [groupId:artifactId:version]` in a `mirror` or `provider` session with an active Maven Central mirror profile
- **THEN** it verifies `MAVEN_ARGS` and `/opt/hull-egress/client/maven-settings.xml` point at `http://127.0.0.1:18081/mirror/`, compiles a temporary Maven project against the requested artifact using an isolated local repository, exits `0`, and removes its temporary workspace directory
