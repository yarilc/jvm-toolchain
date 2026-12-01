# Design

## Context

See [proposal.md](proposal.md) for motivation and scope.

This repository is the second language-ecosystem kit extracted from `sandbox-container/setup/toolchain-catalog/` and `sandbox-container/setup/mirror-catalog/`, following the zero-build multi-platform pattern established in `go-toolchain`. Unlike single-recipe kits, `jvm-toolchain` manages two tightly coupled recipes (`java21` and `maven3.9`, where `maven3.9` declares `"requires": ["java21"]`) alongside a self-contained public Maven Central mirror profile (`mirrors/maven-central.json`).

## Goals / Non-Goals

**Goals:**
- Deliver `java21`, `maven3.9`, and `maven-central` from one generic `jvm-toolchain` repository that can later host additional JDK versions or JVM build tools (such as Gradle) on branches or additional recipes.
- Keep installation 100% zero-build and engine-free (`build.sh` and `build.ps1` never invoke `podman` or access the network).
- Preserve exact sandbox security invariants: private `0700` output directory and `trusted()` ancestor checks on Unix, UTF-8 without BOM and drive-letter checks on Windows, and strictly separate registration commands for toolchains (`--container-toolchain add`, in dependency order) vs optional mirror approval (`--container-mirror add` and `verify`).
- Keep `maven3.9`'s notes free of legacy bundled-catalog assumptions (`--container-mirror add <file>` instead of `--container-mirror add maven-central`) so the recipe stays accurate before and after Phase 2 catalog removal in `sandbox-container`.

**Non-Goals:**
- Modifying `sandbox-container` or its sibling wrappers (deferred to Phase 2).
- Shipping unverified `aarch64` recipes for Temurin or Maven before testing on real ARM64 Linux / Apple Silicon.
- Bundling Gradle, Kotlin, or additional JDK LTS versions in this initial extraction.

## Decisions

### D1. Multi-recipe architecture-keyed layout (`recipes/<name>.<arch>.json`)
Store the reviewed recipes at `recipes/java21.x86_64.json` and `recipes/maven3.9.x86_64.json`, maintaining exact pinned digests (`eclipse-temurin@sha256:0a3f3298...`, `maven@sha256:99e61abc...`), environment variables (`JAVA_HOME`, `MAVEN_HOME`, `MAVEN_OPTS`), `requires: ["java21"]`, and `registries: ["maven-central"]`.

- *Why:* An architecture is considered available only when **both** `recipes/java21.<arch>.json` and `recipes/maven3.9.<arch>.json` exist, preventing half-installed stacks. Adding `aarch64` later only requires adding both reviewed `.aarch64.json` files with zero script changes.
- *Alternative considered:* Splitting `java21` and `maven3.9` into two separate repositories. Rejected because `maven3.9` hard-requires `java21`, so bundling them in `jvm-toolchain` makes installation order, removal order, Maven Central mirror pairing, and session smoke tests self-contained.

### D2. Always-available Maven Central mirror profile (`mirrors/maven-central.json`)
Unlike Go (which forbids wildcard `module_prefixes` and therefore generates a mirror profile only on `--module-prefix`), Maven Central (`https://repo1.maven.org/maven2/`, `default: false`) is a complete, reviewed public mirror profile.

- `build.sh` and `build.ps1` always install `maven-central-mirror-1.json` beside `java21-21.0.13.json` and `maven3.9-3.9.16.json`, byte-for-byte identical to `mirrors/maven-central.json` when defaults are used.
- Optional `--mirror-name` / `-MirrorName` (default `maven-central`, validated against `[a-z0-9][a-z0-9._-]{0,63}`) and `--mirror-default` / `-MirrorDefault` (default `false`) allow customizing the installed mirror profile without editing JSON by hand (for instance, keeping `"default": false` works automatically when `maven3.9` is an eligible default toolchain because `maven3.9` declares `"registries": ["maven-central"]`).
- Both scripts still keep `--container-mirror add` completely separate from `--container-toolchain add` so operators using offline mode or a private corporate Maven repository (Artifactory/Nexus) never accidentally approve Maven Central.

### D3. Permission, atomic write, and cross-platform parity with `go-toolchain`
Reuse the exact hardening proven in `go-toolchain`:
- `build.sh`: refuses root (`id -u == 0`), refuses inside-kit `--recipe-dir`, uses `python3 -I` for portable path normalization (compatible with macOS BSD and GNU Linux), checks `trusted()` on `$recipe_dir` and all ancestors before creating/writing anything, creates `$recipe_dir` with `0700`, writes all three files atomically (`mktemp` + `chmod 0644` + `os.replace`), uses `shlex.quote`, and handles empty arrays cleanly for Bash 3.2+.
- `build.ps1`: compatible with Windows PowerShell 5.1, Windows PowerShell 7, and Linux `pwsh`; validates drive letters / POSIX paths, refuses UNC and inside-kit paths, writes LF UTF-8 without BOM (`[Text.UTF8Encoding]::new($false)`), replaces atomically with `[IO.File]::Replace`, uses PSScriptAnalyzer-clean approved verbs and singular nouns, and doubles apostrophes inside single-quoted PowerShell literals.
- `register_dir`: uses `$kit` unless the output directory lies inside `$kit`'s parent directory, in which case every printed `add` command enters `$kit/tests`.

### D4. Dependency-ordered registration output and reverse-ordered removal docs
`build.sh` and `build.ps1` always print `java21` registration BEFORE `maven3.9` registration (because `sandbox-container` fails `add maven3.9` if `java21` is not installed yet), followed by a separate optional block for `--container-mirror add` and `--container-mirror verify`. `README.md` explicitly documents reverse removal order (`remove maven3.9`, then `remove java21`).

### D5. Two-tier session smoke tests
- `tests/smoke-jvm.sh`: checks `/toolchains/java21/env.sh` and `/toolchains/maven3.9/env.sh`, sources `/toolchains/maven3.9/env.sh` (exercising its `. /toolchains/java21/env.sh` dependency sourcing), validates `JAVA_HOME`, `MAVEN_HOME`, `MAVEN_OPTS`, `java -version`, `javac -version`, and `mvn -v` against the versions pinned in `recipes/`, compiles and executes a temporary `Smoke.java` class in the workspace completely offline, and cleans up on `EXIT`.
- `tests/smoke-maven-mirror.sh`: runs inside a `mirror` or `provider` session, verifies `MAVEN_ARGS` includes `/opt/sandbox-egress/client/maven-settings.xml` and that settings file configures `http://127.0.0.1:18081/mirror/` with `<mirrorOf>*</mirrorOf>`, generates a minimal `pom.xml` + Java class importing a small Maven Central dependency (default `org.hamcrest:hamcrest-core:1.3`, overridable via `$1` as `groupId:artifactId:version`), compiles it with `mvn -B -Dmaven.repo.local="$work/m2" test-compile`, and removes `$work` on `EXIT`.

## Risks / Trade-offs

- [Operator runs `add maven3.9` before `add java21`] → Mitigation: `build.sh`, `build.ps1`, and `README.md` always present `java21` first and explicitly explain the `requires` ordering for both install and removal.
- [Maven prints a jansi native-library warning on `/tmp` `noexec`] → Mitigation: documented in `recipes/maven3.9.x86_64.json` notes and `README.md`; `tests/smoke-jvm.sh` checks version output robustly regardless of stderr warnings.
- [User's `~/.config` directory has `0775` permissions on `umask 0002` distros] → Mitigation: `build.sh` validates ancestor permissions before writing and prints an actionable `chmod 700` / `--recipe-dir` diagnostic.
- [`pwsh` / Windows PS 5.1 unavailable in Linux offline test containers] → Mitigation: `build.ps1` and `tests/build_ps1_tests.ps1` follow strict PS 5.1 + PSScriptAnalyzer rules verified statically during apply, with real Windows PS 5.1/7 execution listed in `Workflow follow-up`.

## Migration Plan

1. Implement and validate `jvm-toolchain` as a standalone repository (`recipes/java21.x86_64.json`, `recipes/maven3.9.x86_64.json`, `mirrors/maven-central.json`, `build.sh`, `build.ps1`, tests, `README.md`).
2. Cross-validate all installed recipes and mirror profiles directly against `sandbox-container/setup/toolchains.py` and `sandbox-container/setup/mirrors.py`.
3. Removal of `sandbox-container/setup/toolchain-catalog/{java21,maven3.9}.json` and `setup/mirror-catalog/maven-central.json` occurs separately in Phase 2 after all standalone ecosystem kits are in place and `support-macos-podman-machine` is merged.
