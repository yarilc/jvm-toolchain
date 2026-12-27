## ADDED Requirements

### Requirement: Registration hint names every Hull wrapper
When `build.sh` or `build.ps1` prints its registration commands, it SHALL name every Hull wrapper that can run them, in the order of the wrapper list in `README.md`: `hull-core, hull-amber, hull-cobalt, hull-jade, hull-opal, hull-quartz or hull-slate`.

#### Scenario: Hint printed by build.sh
- **WHEN** `./build.sh` succeeds without `--no-register-hint`
- **THEN** its output says that any sandbox wrapper (`hull-core, hull-amber, hull-cobalt, hull-jade, hull-opal, hull-quartz or hull-slate`) can run the printed commands

#### Scenario: Hint printed by build.ps1
- **WHEN** `.\build.ps1` succeeds without `-NoRegisterHint`
- **THEN** it names the same seven wrappers, in the same order, before the PowerShell commands

### Requirement: A kit outside a subdirectory stops with relocation guidance
When `build.sh` or `build.ps1` would register from the kit's `tests/` directory, because the kit's parent holds the output directory, and that directory is missing, as in a release archive extracted directly in the home directory, the script SHALL stop before writing any file. Its message SHALL name the missing directory and tell the operator to move the kit into a subdirectory such as `~/kits/` or `C:\Kits\`.

#### Scenario: Archive extracted in the home directory
- **WHEN** an operator runs `./build.sh` from `~/jvm-toolchain-vX.Y.Z`, extracted from the release archive, with the default recipe directory under `~/.config`
- **THEN** the script exits nonzero, writes no file, names `~/jvm-toolchain-vX.Y.Z/tests`, and tells the operator to move the kit into a subdirectory such as `~/kits/`

#### Scenario: Archive extracted in the Windows profile directory
- **WHEN** an operator runs `.\build.ps1` from a kit extracted directly in the profile directory that holds `%LOCALAPPDATA%`, with the default recipe directory
- **THEN** the script exits nonzero, creates no recipe directory, prints no registration command, and tells the operator to move the kit into a subdirectory such as `C:\Kits\`

#### Scenario: Archive extracted under a kit directory
- **WHEN** the operator extracts the same archive under `~/kits/` or `C:\Kits\` and runs the build script
- **THEN** the script writes its files and prints registration commands that enter the kit directory

### Requirement: Windows recipes are published read-only
`build.ps1` SHALL publish the `java21` and `maven3.9` recipes on Windows with the read-only attribute before it reports success, so that `--hull-toolchain add` accepts them under default DrvFS permissions. A rebuild SHALL replace a read-only recipe and leave the new one read-only. When a recipe cannot be replaced or its attribute cannot be set, the build SHALL exit nonzero, name the recipe and print no registration command.

#### Scenario: First build
- **WHEN** an operator runs `.\build.ps1` on Windows and no recipe exists
- **THEN** the build succeeds, the published recipes have the read-only attribute, and the printed `--hull-toolchain add` commands register them without a permission error

#### Scenario: Rebuild over a read-only recipe
- **WHEN** the operator reruns `.\build.ps1` and a recipe from an earlier build is read-only
- **THEN** the build replaces the recipe and the new recipe has the read-only attribute

#### Scenario: Failed rebuild
- **WHEN** the build cannot replace an existing read-only recipe
- **THEN** the build exits nonzero with a diagnostic that names the recipe, prints no registration command, and the existing recipe keeps its read-only attribute

#### Scenario: Attribute cannot be set
- **WHEN** the build cannot set the read-only attribute on a published recipe
- **THEN** the build exits nonzero with a diagnostic that names the recipe and prints no registration command

### Requirement: Operators install the kit from verified releases
For each platform, `README.md` SHALL install the kit from its published GitHub Release: download, checksum and attestation verification, extraction under `~/kits/` or `C:\Kits\`, then the build and the printed commands. Upgrade and rollback SHALL use releases. Operator sections SHALL check an installation with `--hull-toolchain verify`. `git clone`, `git pull`, smoke tests and host unit tests SHALL appear only in the maintainer section, which starts from a clone.

#### Scenario: First installation on Linux, WSL2 or macOS
- **WHEN** an operator follows the Linux and WSL2 or the macOS section for kit version `X.Y.Z`
- **THEN** the steps download `jvm-toolchain-vX.Y.Z.tar.gz` and `SHA256SUMS` from the kit's GitHub Release, verify the checksum with `sha256sum` (`shasum -a 256` on macOS) and the attestation with `gh attestation verify`, extract the archive under `~/kits/`, and run `./build.sh` and the printed commands from `~/kits/jvm-toolchain-vX.Y.Z`

#### Scenario: First installation on Windows
- **WHEN** an operator follows the Windows section for kit version `X.Y.Z`
- **THEN** the steps download `jvm-toolchain-vX.Y.Z.zip` and `SHA256SUMS`, compare the archive's SHA-256 with its `SHA256SUMS` line in PowerShell, verify its attestation, extract it under `C:\Kits\`, and run `.\build.ps1` and the printed commands from `C:\Kits\jvm-toolchain-vX.Y.Z`
- **AND** the section explains how to unblock the extracted scripts when the archive was downloaded with a browser

#### Scenario: Upgrade and rollback
- **WHEN** an operator reads "Upgrading and rolling back"
- **THEN** an upgrade installs the new release next to the previous one, builds it, registers its printed recipes, and keeps the previous directory until rollback is no longer needed
- **AND** a rollback builds the previous release again in its directory and registers its printed recipes

#### Scenario: Operator steps use only archive files
- **WHEN** an operator follows any operator section of `README.md` from an extracted archive
- **THEN** every file and command it uses is in the archive or installed by the wrappers, and the installation is checked with `--hull-toolchain verify java21` and `--hull-toolchain verify maven3.9`
- **AND** `git clone`, `git pull`, the smoke tests and the host unit tests appear only under "Maintainers: working from a clone"

### Requirement: README states the minimum Hull
The prerequisites of each platform section in `README.md` SHALL name Hull `v1.2.0` or later, whose sessions set `HULL_CACHE_DIR=/hull-cache` and `HULL_SCRATCH_DIR=/hull-scratch`, and SHALL give the command that shows both variables in a session. `README.md` SHALL name no `hull-ref-N` tag.

#### Scenario: Operator checks the minimum Hull
- **WHEN** an operator reads the prerequisites of the Linux and WSL2, Windows or macOS section
- **THEN** they name a Hull release at `v1.2.0` or later and the two session variables, say that `echo "$HULL_CACHE_DIR $HULL_SCRATCH_DIR"` must print `/hull-cache /hull-scratch` in a session, and name no `hull-ref-N` tag

### Requirement: README describes the libraries and Podman Machine recovery
`README.md` SHALL say where the toolchain and mirror libraries live: on the host on native Linux and standalone WSL2, and, through the Windows or macOS Podman Machine, extracted toolchains inside the machine with mirror profiles and recipe snapshots on the host. After the machine is recreated, it SHALL restore toolchains through the `--hull-setup` prompt or `hull-core --hull-toolchain restore`, with no new registration. Windows host CA commands SHALL name the `hull` machine.

#### Scenario: Library locations
- **WHEN** an operator reads the start of the Operators section of `README.md`
- **THEN** it names `~/.local/share/hull-toolchains` and `~/.local/share/hull-mirrors` for native Linux and standalone WSL2, and `%USERPROFILE%\.config\hull\shared\` and `~/.config/hull/shared/` as the host directories of the Windows and macOS Podman Machine

#### Scenario: Podman Machine recreated on Windows
- **WHEN** an operator reads the Windows section after recreating the Podman Machine
- **THEN** it says that the extracted toolchains are removed, that mirror profiles stay in `%USERPROFILE%\.config\hull\shared\mirrors\` and recipe snapshots in `%USERPROFILE%\.config\hull\shared\toolchains\`, and that rerunning `--hull-setup` and accepting its restore prompt, or running `hull-core --hull-toolchain restore`, restores the toolchains with no new `add`

#### Scenario: Podman Machine recreated on macOS
- **WHEN** an operator reads the macOS section after recreating the Podman Machine
- **THEN** it says that the extracted toolchains are removed, that mirror profiles stay in `~/.config/hull/shared/mirrors/` and recipe snapshots in `~/.config/hull/shared/toolchains/`, and that rerunning `--hull-setup` and accepting its restore prompt, or running `hull-core --hull-toolchain restore`, restores the toolchains with no new `add`

#### Scenario: Host CA import on Windows
- **WHEN** an operator behind a TLS-intercepting proxy reads the Windows prerequisites
- **THEN** they enable host CA trust in `--hull-install` / `--hull-setup`, or run `podman machine stop hull`, `podman machine set hull --import-native-ca` and `podman machine start hull`, and no `podman machine stop`, `set` or `start` command in `README.md` omits the machine name

## MODIFIED Requirements

### Requirement: Publish pinned Java 21 and Maven 3.9 recipes
The kit SHALL publish digest-pinned schema 2 recipes `recipes/java21.<arch>.json` and `recipes/maven3.9.<arch>.json` for `x86_64` and `aarch64`. `java21` SHALL take `/opt/java/openjdk` from `eclipse-temurin`, set `JAVA_HOME` and check `java -version`. `maven3.9` SHALL take `/usr/share/maven` from `maven`, require `java21`, set `MAVEN_HOME` and `MAVEN_OPTS=-Dmaven.repo.local=/hull-cache/maven/repository -Djava.io.tmpdir=/hull-scratch`, declare `registries: ["maven-central"]` and check `mvn -v`.

#### Scenario: Recipes pin Temurin 21.0.13.1 and Maven 3.9.16 by OCI digest
- **WHEN** an operator or test inspects `recipes/java21.x86_64.json` and `recipes/maven3.9.x86_64.json`
- **THEN** both conform to sandbox toolchain schema 2, pin `docker.io/library/eclipse-temurin@sha256:e96f80a2a47215f3bab2927bbdae032cbd0bee7a402a5efd0a6b55e8dc55771a` and `docker.io/library/maven@sha256:99e61abcff91a9b1333463bd8451fb18495d6eba9250ac66a338b518f8278320`, and `maven3.9` declares `requires: ["java21"]` and `registries: ["maven-central"]`

#### Scenario: Recipes pin Temurin 21.0.13.1 and Maven 3.9.16 for aarch64 by OCI digest
- **WHEN** an operator or test inspects `recipes/java21.aarch64.json` and `recipes/maven3.9.aarch64.json`
- **THEN** both conform to sandbox toolchain schema 2, pin the verified `linux/arm64/v8` manifests `docker.io/library/eclipse-temurin@sha256:d0f10a14974ebf2f1902a4d1930a30e88f852a41766fbe8468e18b4b4f346dec` and `docker.io/library/maven@sha256:71a6832f657180ea206901ffc548c0e73a257cb09b4912619177586d0268d59c`, and keep the same versions, environment, dependencies, registries, notes, and checks as the `x86_64` recipes

#### Scenario: Register both toolchains in dependency order
- **WHEN** an operator runs the printed `--hull-toolchain add` commands for `java21` then `maven3.9` with any shared wrapper
- **THEN** `/toolchains/java21` and `/toolchains/maven3.9` are installed, verified offline against the runtime image, and listed in `/toolchains/toolchains.md`

### Requirement: Document operator workflows across host platforms
`README.md` SHALL cover native Linux, standalone WSL2, the Windows Podman Machine and the Apple Silicon macOS Podman Machine, with prerequisites, `build.sh` and `build.ps1`, registration in dependency order (`java21` then `maven3.9`), removal in reverse order, and separate optional Maven Central mirror registration, never from `~`. It SHALL document where Maven keeps its repository and temporary files, that concurrent builds in two sessions of a project share it, and `MAVEN_ARGS`.

#### Scenario: Operator follows README on Linux, WSL2, or Windows
- **WHEN** an operator follows `README.md` for their host platform
- **THEN** they have verified prerequisites, exact `build.sh`/`build.ps1` usage, dependency-ordered toolchain and separate mirror registration commands that pass wrapper location checks, reverse-order removal commands, and checks of the installation with `--hull-toolchain verify` and `--hull-mirror verify maven-central`

#### Scenario: Operator checks macOS Apple Silicon status
- **WHEN** an operator reads the macOS section of `README.md`
- **THEN** it documents `recipes/java21.aarch64.json` and `recipes/maven3.9.aarch64.json` as reviewed and pinned, explains that `./build.sh` normalizes `arm64` to `aarch64` natively from the Mac terminal, and shows running the printed dependency-ordered `hull-core --hull-toolchain add` and optional `--hull-mirror add`/`verify` commands directly from the Mac terminal against a kit extracted under `~/kits/`

### Requirement: Verify JVM offline and Maven mirror in a session
The kit SHALL ship LF-encoded `tests/smoke-jvm.sh` and `tests/smoke-maven-mirror.sh`, which first require `HULL_CACHE_DIR=/hull-cache` and `HULL_SCRATCH_DIR=/hull-scratch`. The first SHALL verify offline both `env.sh` files, the pinned versions and variables, that `mvn -v` loads its native console library, and `javac` and `java`, cleaning up on exit. The second SHALL verify `MAVEN_ARGS`, `maven-settings.xml` and Maven Central resolution through the mirror.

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
