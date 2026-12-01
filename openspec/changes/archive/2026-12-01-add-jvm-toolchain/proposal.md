# Proposal

## Why

Maintaining `java21.json`, `maven3.9.json`, and `maven-central.json` inside `sandbox-container` couples every JDK or Maven update, architecture variant (`x86_64`, future `aarch64`), and future JVM tool addition (such as Gradle or additional JDK LTS lines) to a `sandbox-ref-N` release cycle across all five sibling wrappers. Extracting them into one generic, independent `jvm-toolchain` repository keeps `java21`, `maven3.9` (which declares `requires: ["java21"]`), and the `maven-central` mirror profile versioned and tested together while preserving the security boundary between offline toolchains and approved network mirrors.

## What Changes

- Publish the pinned Java 21 (`recipes/java21.x86_64.json`, Temurin `21.0.13`, extracting `/opt/java/openjdk` from `docker.io/library/eclipse-temurin@sha256:0a3f329821dcadf54b2a3033a15e2e9f007069a9db43d7f51897e6b80e726b07`, `JAVA_HOME`, `default: true`, check `["java", "-version"]`) and Maven 3.9 (`recipes/maven3.9.x86_64.json`, `3.9.16`, extracting `/usr/share/maven` from `docker.io/library/maven@sha256:99e61abcff91a9b1333463bd8451fb18495d6eba9250ac66a338b518f8278320`, `MAVEN_HOME`, `MAVEN_OPTS=-Dmaven.repo.local=/tmp/m2`, `requires: ["java21"]`, `registries: ["maven-central"]`, `default: true`, check `["mvn", "-v"]`, and standalone mirror/jansi notes) schema 2 recipes.
- Publish the reviewed Maven Central mirror profile (`mirrors/maven-central.json`, schema 1, `name: "maven-central"`, `revision: "1"`, `default: false`, `ecosystem: "maven"`, `base_url: "https://repo1.maven.org/maven2/"`).
- Provide zero-build host installation scripts `build.sh` (native Linux, standalone WSL2, and macOS) and `build.ps1` (Windows PowerShell 5.1 and 7) that:
  - select the target Linux architecture (`--arch` / `-Arch`, auto-detected with `amd64`/`x64 -> x86_64` and `arm64 -> aarch64`, failing cleanly when a required recipe variant is unavailable for that architecture);
  - atomically install `java21-<version>.json`, `maven3.9-<version>.json`, and `<mirror-name>-mirror-<revision>.json` (default `maven-central-mirror-1.json`, customizable via optional `--mirror-name` / `-MirrorName` and `--mirror-default` / `-MirrorDefault`) into `${XDG_CONFIG_HOME:-$HOME/.config}/jvm-toolchain/` (`0700` on Unix for `trusted()` compliance) or `%LOCALAPPDATA%\jvm-toolchain\` on Windows (overridable via `--recipe-dir` / `-RecipeDir`);
  - print separate registration commands from a wrapper-accepted registration directory: toolchain commands in dependency order (`--container-toolchain add <java21>` then `--container-toolchain add <maven3.9>`), followed by separate optional mirror commands (`--container-mirror add <maven-central>` and `--container-mirror verify <mirror-name>`), never mutating sandbox libraries directly.
- Add an offline sandbox session smoke test (`tests/smoke-jvm.sh`) verifying both `java21` and `maven3.9` (including dependency chaining, `javac`/`java` compile-and-run offline, and `mvn -v`), an optional mirror-mode smoke test (`tests/smoke-maven-mirror.sh`) verifying `MAVEN_ARGS`, `/opt/sandbox-egress/client/maven-settings.xml`, and a live Maven Central dependency resolution through the mirror, and automated host tests for `build.sh`, `build.ps1`, recipes, mirror profile, and `README.md`.
- Add operator documentation (`README.md`) covering native Linux, standalone WSL2, Windows Podman Machine, and current macOS/ARM64 status (including dependency order for registration and reverse order for removal), plus `.gitignore` and `.gitattributes` enforcing LF line endings.

## Capabilities

### New Capabilities
- `jvm-toolchain`: Standalone Java 21 and Maven 3.9 toolchain recipes (`maven3.9` requiring `java21`), companion Maven Central dependency mirror profile, cross-platform zero-build installation scripts (`build.sh`, `build.ps1`), operator documentation, and offline/mirror session smoke tests for the shared sandbox libraries.

### Modified Capabilities
<!-- None: greenfield repository with no pre-existing specs. -->

## Impact

- Scoped entirely to the new standalone `jvm-toolchain` repository; `sandbox-container` and sibling wrappers are not modified in this change (bundled catalog removal is deferred to Phase 2).
- Compatible with every wrapper sharing the host toolchain and mirror libraries (`sandbox-container`, `claude-container`, `codex-container`, `opencode-container`, `pi-container`, `antigravity-container`); dependency mirror support requires `sandbox-ref-37` or later (`sandbox-ref-38+` recommended).
- Zero container image builds on the host during kit installation; `--container-toolchain add` pulls only the digest-pinned `eclipse-temurin` and `maven` images on demand, and `--container-mirror add` remains an explicit operator approval step.
