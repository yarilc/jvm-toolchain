# jvm-toolchain

A zero-build dual-architecture (`x86_64` and `aarch64`) JVM toolchain kit providing Java 21 (`Temurin 21.0.13.1`), Maven 3.9 (`3.9.16`), and the companion Maven Central dependency mirror profile for the sandbox toolchain and mirror libraries of the seven Hull products.

All toolchain recipes extract directly from digest-pinned official OCI images (`docker.io/library/eclipse-temurin@sha256:e96f80a2a47215f3bab2927bbdae032cbd0bee7a402a5efd0a6b55e8dc55771a` and `docker.io/library/maven@sha256:99e61abcff91a9b1333463bd8451fb18495d6eba9250ac66a338b518f8278320` for `x86_64`; `docker.io/library/eclipse-temurin@sha256:d0f10a14974ebf2f1902a4d1930a30e88f852a41766fbe8468e18b4b4f346dec` and `docker.io/library/maven@sha256:71a6832f657180ea206901ffc548c0e73a257cb09b4912619177586d0268d59c` for `aarch64`) without building any image on the host. `maven3.9` declares `"requires": ["java21"]` and `"registries": ["maven-central"]`.

## Architecture status

| Target Linux architecture | Recipes | Status |
| --- | --- | --- |
| `x86_64` (`amd64`) | `recipes/java21.x86_64.json`, `recipes/maven3.9.x86_64.json` | Reviewed and pinned (`21.0.13.1`, `3.9.16`) |
| `aarch64` (`arm64`) | `recipes/java21.aarch64.json`, `recipes/maven3.9.aarch64.json` | Reviewed and pinned (`21.0.13.1`, `3.9.16`) |

`build.sh` and `build.ps1` auto-detect the host architecture (normalizing `amd64`/`x64` to `x86_64` and `arm64` to `aarch64`) and accept `--arch` / `-Arch`. Unsupported architectures (such as `riscv64`) exit nonzero before writing anything and list `aarch64, x86_64` as available.

## Operators

Every sandbox wrapper (`hull-core`, `hull-amber`, `hull-cobalt`, `hull-jade`, `hull-opal`, `hull-quartz`, or `hull-slate`) shares one toolchain library and one mirror library. On native Linux and standalone WSL2, both are on the host, in `~/.local/share/hull-toolchains` and `~/.local/share/hull-mirrors`. Through the Windows or macOS Podman Machine, the extracted toolchains are inside the machine, while mirror profiles and recipe snapshots stay on the host, under `%USERPROFILE%\.config\hull\shared\` on Windows and `~/.config/hull/shared/` on macOS.

`build.sh` (Linux, standalone WSL2, macOS) and `build.ps1` (Windows PowerShell 5.1 and 7) install `java21-21.0.13.1.json`, `maven3.9-3.9.16.json`, and `maven-central-mirror-1.json` outside every session-writable workspace and never mutate either sandbox library directly. **Toolchain registration and mirror registration are separate operator decisions:**

1. Register `java21`, then `maven3.9` with `--hull-toolchain add` (dependency order is enforced by the wrappers because `maven3.9` requires `java21`).
2. *(Optional)* Register `maven-central-mirror-1.json` with `--hull-mirror add` if you want `mirror` or `provider` sessions to resolve dependencies from Maven Central (`https://repo1.maven.org/maven2/`).

**Keep this kit and its output directory outside every sandbox workspace, and do not run `add` from your home directory (`~`).** Both `--hull-toolchain add` and `--hull-mirror add` refuse files inside the directory they run from (or inside its parent when setup saved the worktree scope). Always run the commands as printed by `build.sh` or `build.ps1`.

### Releases

Install the kit from its [GitHub Releases](https://github.com/yarilc/jvm-toolchain/releases), not from a clone: `main` can hold changes that no release has smoke-tested yet. Each release publishes the kit in two formats, `jvm-toolchain-vX.Y.Z.tar.gz` and `jvm-toolchain-vX.Y.Z.zip`, with `SHA256SUMS` and a build provenance attestation for each archive. The archive holds everything the operator steps below use; tests, planning files and CI configuration stay in the repository.

The steps below install version `1.1.0`, the version of this README. Before you run the archive's files, verify both:
- **Checksum:** detects a damaged or incomplete download.
- **Attestation:** `gh attestation verify` checks, with the [GitHub CLI](https://cli.github.com/), that the archive was built by this repository's release workflow. If you cannot install the GitHub CLI, the checksum alone still detects a damaged download, but it does not prove where the archive came from.

Each archive extracts into its own versioned directory, such as `jvm-toolchain-v1.1.0/`. Extract it under a kit directory such as `~/kits/` or `C:\Kits\`, never directly in your home directory: `build.sh` and `build.ps1` stop there and ask you to move the kit into a subdirectory.

### Linux and WSL2

Use this workflow on a native Linux host or inside a standalone WSL2 Linux distribution (for example Ubuntu in WSL2) that runs its own rootless Podman engine and Linux sandbox wrapper. If you run the sandbox from Windows PowerShell with `podman.exe` and its WSL-backed `hull` Podman Machine instead, follow [Windows (Podman Machine)](#windows-podman-machine).

Prerequisites:
- rootless Podman running as your own non-root user:
  ```bash
  podman info --format '{{.Host.Security.Rootless}}'   # must print: true
  ```
- a configured sandbox wrapper (`--hull-setup`);
- **a Hull release at `v1.2.0` or later**, whose sessions set `HULL_CACHE_DIR=/hull-cache` and `HULL_SCRATCH_DIR=/hull-scratch`, where the `maven3.9` recipe keeps its repository and temporary files (inside a session, `echo "$HULL_CACHE_DIR $HULL_SCRATCH_DIR"` must print `/hull-cache /hull-scratch`);
- Python 3 (also required by the sandbox wrappers);
- on standalone WSL2, keep the kit and the recipe directory on the native WSL2 Linux filesystem (`~/...`, `~/.config/...`) rather than under `/mnt/c` (`drvfs`);
- network access to Docker Hub during toolchain registration only (behind a TLS-intercepting proxy, enable host CA trust in `--hull-setup`);
- for `--hull-mirror add`, every ancestor directory of `--recipe-dir` must belong to your user or `root` and must not be writable by group or others (`chmod 700 ~/.config` if your distribution created `~/.config` with `0775`).

#### Install from a release

Download the release into `~/kits`, verify it and extract it:

```bash
mkdir -p ~/kits && cd ~/kits
curl -fLO https://github.com/yarilc/jvm-toolchain/releases/download/v1.1.0/jvm-toolchain-v1.1.0.tar.gz
curl -fLO https://github.com/yarilc/jvm-toolchain/releases/download/v1.1.0/SHA256SUMS
grep ' jvm-toolchain-v1.1.0.tar.gz$' SHA256SUMS | sha256sum -c -
gh attestation verify jvm-toolchain-v1.1.0.tar.gz --repo yarilc/jvm-toolchain \
  --signer-workflow yarilc/jvm-toolchain/.github/workflows/release.yml
tar -xzf jvm-toolchain-v1.1.0.tar.gz
```

Install the JVM recipes and Maven Central mirror profile:

```bash
cd ~/kits/jvm-toolchain-v1.1.0
./build.sh
```

Useful options for `build.sh`:
- `--arch x86_64|aarch64`: override architecture auto-detection.
- `--recipe-dir DIR`: write files to another private directory outside the kit (default: `${XDG_CONFIG_HOME:-$HOME/.config}/jvm-toolchain`, created with mode `0700`).
- `--mirror-name NAME`: override the installed mirror profile name (default: `maven-central`, matching `"registries": ["maven-central"]` in `maven3.9`).
- `--mirror-default`: set `"default": true` on the installed mirror profile (default: `false`; when named `maven-central`, the default `maven3.9` toolchain selects it automatically in `mirror` and `provider` sessions).
- `--no-register-hint`: omit installed paths and registration commands from stdout.

With the kit in `~/kits/jvm-toolchain-v1.1.0`, `build.sh` prints dependency-ordered toolchain commands and separate optional mirror commands:

```bash
cd /home/me/kits/jvm-toolchain-v1.1.0 && hull-core --hull-toolchain add /home/me/.config/jvm-toolchain/java21-21.0.13.1.json
cd /home/me/kits/jvm-toolchain-v1.1.0 && hull-core --hull-toolchain add /home/me/.config/jvm-toolchain/maven3.9-3.9.16.json

# Optional (only if you want Maven Central downloads in mirror or provider mode):
cd /home/me/kits/jvm-toolchain-v1.1.0 && hull-core --hull-mirror add /home/me/.config/jvm-toolchain/maven-central-mirror-1.json
hull-core --hull-mirror verify maven-central
```

Any wrapper works in place of `hull-core`.

Managing the installed toolchains and mirror profile (**note reverse order for removal** because `maven3.9` requires `java21`):

```bash
hull-core --hull-toolchain list
hull-core --hull-toolchain verify java21
hull-core --hull-toolchain verify maven3.9
hull-core --hull-toolchain remove maven3.9
hull-core --hull-toolchain remove java21

hull-core --hull-mirror list
hull-core --hull-mirror verify maven-central
hull-core --hull-mirror remove maven-central
```

### Windows (Podman Machine)

Use this workflow from Windows PowerShell when the sandbox runs in the WSL-backed `hull` Podman Machine of `podman.exe`. If you run rootless Podman and a Linux wrapper natively inside a standalone WSL2 distribution instead, follow [Linux and WSL2](#linux-and-wsl2).

Prerequisites:
- `podman.exe` on `PATH` with WSL, and the `hull` Podman Machine that a wrapper's `--hull-install` or `--hull-setup` creates (it may be stopped: the wrappers start and stop it);
- **a Hull release at `v1.2.0` or later**, whose sessions set `HULL_CACHE_DIR=/hull-cache` and `HULL_SCRATCH_DIR=/hull-scratch`, where the `maven3.9` recipe keeps its repository and temporary files (inside a session, `echo "$HULL_CACHE_DIR $HULL_SCRATCH_DIR"` must print `/hull-cache /hull-scratch`);
- Windows PowerShell 5.1 or PowerShell 7 allowing local scripts (for example `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned`);
- the kit and the recipe directory on a local Windows drive letter (`C:\...`; UNC shares are rejected);
- network access to Docker Hub from the machine during registration (behind a TLS-intercepting proxy, enable host CA trust in `--hull-install` / `--hull-setup`, which imports the Windows CAs into the `hull` machine with Podman 6.0+, or run `podman machine stop hull`, `podman machine set hull --import-native-ca` and `podman machine start hull` once while no sandbox session is running).

#### Install from a release

From PowerShell, download the release into `C:\Kits`, compare the archive with its `SHA256SUMS` line, verify its attestation and extract it:

```powershell
New-Item -ItemType Directory -Force -Path C:\Kits | Out-Null
Set-Location -LiteralPath C:\Kits
Invoke-WebRequest -UseBasicParsing -OutFile jvm-toolchain-v1.1.0.zip -Uri https://github.com/yarilc/jvm-toolchain/releases/download/v1.1.0/jvm-toolchain-v1.1.0.zip
Invoke-WebRequest -UseBasicParsing -OutFile SHA256SUMS -Uri https://github.com/yarilc/jvm-toolchain/releases/download/v1.1.0/SHA256SUMS
$hash = (Get-FileHash -Algorithm SHA256 -LiteralPath jvm-toolchain-v1.1.0.zip).Hash.ToLowerInvariant()
if (-not (Get-Content -LiteralPath SHA256SUMS | Where-Object { $_ -eq "$hash  jvm-toolchain-v1.1.0.zip" })) { throw 'jvm-toolchain-v1.1.0.zip does not match SHA256SUMS' }
gh attestation verify jvm-toolchain-v1.1.0.zip --repo yarilc/jvm-toolchain --signer-workflow yarilc/jvm-toolchain/.github/workflows/release.yml
Expand-Archive -LiteralPath jvm-toolchain-v1.1.0.zip -DestinationPath C:\Kits
```

If you downloaded the archive with a browser instead, Windows marks the extracted scripts as downloaded from the internet and `RemoteSigned` refuses to run them. After verifying the archive, unblock them once:

```powershell
Get-ChildItem -LiteralPath C:\Kits\jvm-toolchain-v1.1.0 -Recurse | Unblock-File
```

Then build from the extracted directory:

```powershell
Set-Location -LiteralPath C:\Kits\jvm-toolchain-v1.1.0
.\build.ps1
```

`build.ps1` does not call `podman.exe` or the Podman Machine. It writes `java21-21.0.13.1.json`, `maven3.9-3.9.16.json`, and `maven-central-mirror-1.json` (LF, UTF-8 without BOM) under `%LOCALAPPDATA%\jvm-toolchain` (override with `-RecipeDir`, on a local drive outside the kit; pass `-MirrorName`, `-MirrorDefault`, or `-NoRegisterHint` as needed) and prints ordered PowerShell registration commands:

```powershell
Set-Location -LiteralPath 'C:\Kits\jvm-toolchain-v1.1.0'
hull-core --hull-toolchain add 'C:\Users\me\AppData\Local\jvm-toolchain\java21-21.0.13.1.json'
hull-core --hull-toolchain add 'C:\Users\me\AppData\Local\jvm-toolchain\maven3.9-3.9.16.json'

# Optional (only if you want Maven Central downloads in mirror or provider mode):
Set-Location -LiteralPath 'C:\Kits\jvm-toolchain-v1.1.0'
hull-core --hull-mirror add 'C:\Users\me\AppData\Local\jvm-toolchain\maven-central-mirror-1.json'
hull-core --hull-mirror verify 'maven-central'
```

On Windows the build sets the read-only attribute on each toolchain recipe it publishes, because the sandbox sees DrvFS files without it as group- and world-writable and refuses them; run the printed `--hull-toolchain add` command as is, without changing attributes or permissions. A rebuild replaces a read-only recipe and leaves the new one read-only; if the build fails, an existing recipe keeps its attribute.

Run the commands as printed with any sandbox wrapper (`hull-core`, `hull-amber`, `hull-jade`, etc.), never from your home folder (`C:\Users\me`).

If you recreate the Podman Machine, the extracted toolchains inside it are removed, but your mirror profiles stay on the host in `%USERPROFILE%\.config\hull\shared\mirrors\` and your recipe snapshots in `%USERPROFILE%\.config\hull\shared\toolchains\`. Rerun `--hull-setup` and accept its prompt to restore the saved toolchains, or run `hull-core --hull-toolchain restore`; you do not add the recipes or the mirror profile again.

### macOS (Apple Silicon Podman Machine)

Both `x86_64` and `aarch64` are supported natively. On Apple Silicon Macs (`arm64`), `./build.sh` normalizes `arm64` to `aarch64` and installs `recipes/java21.aarch64.json` and `recipes/maven3.9.aarch64.json` alongside `mirrors/maven-central.json` without needing Podman on macOS.

Prerequisites:
- the `hull` Podman Machine (`libkrun`) that a wrapper's `--hull-setup` creates (it may be stopped: the wrappers start and stop it);
- **a Hull release at `v1.2.0` or later**, whose sessions set `HULL_CACHE_DIR=/hull-cache` and `HULL_SCRATCH_DIR=/hull-scratch`, where the `maven3.9` recipe keeps its repository and temporary files (inside a session, `echo "$HULL_CACHE_DIR $HULL_SCRATCH_DIR"` must print `/hull-cache /hull-scratch`);
- keep the kit and `--recipe-dir` under your shared Mac home directory (`~/kits/jvm-toolchain-v1.1.0`, `~/.config/jvm-toolchain`) outside every sandbox workspace (and outside its parent if worktree scope is enabled);
- for `--hull-mirror add`, every ancestor directory of `--recipe-dir` must belong to your user or `root` and must not be writable by group or others (`chmod 700 ~/.config` if needed);
- network access to Docker Hub from the Podman Machine during registration (behind a TLS-intercepting proxy, enable host CA trust in `--hull-setup`).

#### Install from a release

From your Mac terminal, download the release into `~/kits`, verify it and extract it (macOS uses `shasum -a 256` for the checksum):

```bash
mkdir -p ~/kits && cd ~/kits
curl -fLO https://github.com/yarilc/jvm-toolchain/releases/download/v1.1.0/jvm-toolchain-v1.1.0.tar.gz
curl -fLO https://github.com/yarilc/jvm-toolchain/releases/download/v1.1.0/SHA256SUMS
grep ' jvm-toolchain-v1.1.0.tar.gz$' SHA256SUMS | shasum -a 256 -c -
gh attestation verify jvm-toolchain-v1.1.0.tar.gz --repo yarilc/jvm-toolchain \
  --signer-workflow yarilc/jvm-toolchain/.github/workflows/release.yml
tar -xzf jvm-toolchain-v1.1.0.tar.gz
```

Then build from the extracted directory:

```bash
cd ~/kits/jvm-toolchain-v1.1.0
./build.sh
```

Then run the printed dependency-ordered `hull-core --hull-toolchain add` commands (`java21`, then `maven3.9`) and optional `--hull-mirror add` / `verify` commands directly from the Mac terminal (never from `~`). The macOS launcher enters the Podman Machine at the shared `/Users/<user>/...` path, pulls the pinned `linux/arm64/v8` images into the guest's toolchain library, and verifies `java -version` and `mvn -v` offline.

If you recreate the Podman Machine, the extracted toolchains inside it are removed, but your mirror profiles stay on the Mac in `~/.config/hull/shared/mirrors/` and your recipe snapshots in `~/.config/hull/shared/toolchains/`. Rerun `--hull-setup` and accept its prompt to restore the saved toolchains, or run `hull-core --hull-toolchain restore`; you do not add the recipes or the mirror profile again.

## Using Java and Maven inside a sandbox session

Once registered, `java21` and `maven3.9` appear in `/toolchains/toolchains.md` and are added to `PATH` automatically in new sessions (`"default": true`). In an already-running session (or explicitly in any script), sourcing `/toolchains/maven3.9/env.sh` loads both `java21` and `maven3.9`:

```bash
. /toolchains/maven3.9/env.sh && java -version && mvn -v
```

Environment variables configured by the recipes:
- `JAVA_HOME=/toolchains/java21`
- `MAVEN_HOME=/toolchains/maven3.9`
- `MAVEN_OPTS=-Dmaven.repo.local=/hull-cache/maven/repository -Djava.io.tmpdir=/hull-scratch`

**Where Maven writes:** the local repository is in `/hull-cache`, the session's guest cache: private to the project and state directory, kept across sessions (on Windows and macOS, until the Podman Machine is recreated), and mounted `noexec`. Artifacts downloaded in one session are found again by later sessions of the same project. Maven's own temporary files go to `/hull-scratch`, which is executable and removed when the session ends, so jansi loads its native console library without a warning. Test JVMs that Maven forks, and `java` run directly, keep using `/tmp`. Two sessions of the same project share the repository: Maven builds running in both at the same time can race while they write it, as on any shared host repository. From the host, `--hull-cache list` shows the cache, and `--hull-cache prune --project`, run from the project directory, removes it while no session of the project uses it.

**Dependency downloads in `mirror` or `provider` mode:**
- `maven3.9` declares `"registries": ["maven-central"]`. When you register `maven-central-mirror-1.json` (default name `maven-central`), new `mirror` and `provider` sessions automatically set `MAVEN_ARGS="--settings /opt/hull-egress/client/maven-settings.xml"` pointing Maven at the local mirror (`<mirrorOf>*</mirrorOf>`), even with `"default": false` on the mirror profile.
- If you name your mirror profile something other than `maven-central` (for example `--mirror-name corporate-maven`), either pass `--mirror-default` or list it in your project's `.hull-mirrors.json`.
- For private LAN Maven repositories (Artifactory, Nexus, Reposilite), adapt [mirrors/maven-central.json](mirrors/maven-central.json) with your HTTPS `base_url` and optional LAN `addresses`.

## Verifying an installation

After registration, check the toolchains from the host with any wrapper:

```bash
hull-core --hull-toolchain verify java21
hull-core --hull-toolchain verify maven3.9
```

Inside a new session, `. /toolchains/maven3.9/env.sh && java -version && mvn -v` runs offline.

## Upgrading and rolling back

- **Upgrading:** install the new release next to the current one, as in your platform's section, for example into `~/kits/jvm-toolchain-vX.Y.Z/` or `C:\Kits\jvm-toolchain-vX.Y.Z\`. Run its `./build.sh` or `.\build.ps1` and the printed `--hull-toolchain add` commands (`java21`, then `maven3.9`) and optionally `--hull-mirror add`. The new versions replace `java21` and `maven3.9` atomically. Keep the previous directory until you no longer need to roll back, then delete it with its archive.
- **Rolling back:** in the previous version's directory, run `./build.sh` or `.\build.ps1` again with the same options, then its printed `--hull-toolchain add` commands, `java21` then `maven3.9`. This registers the previous recipes again.

## Maintainers: working from a clone

Kit maintainers work from a clone of `main`, which can hold unreleased changes:

```bash
git clone https://github.com/yarilc/jvm-toolchain.git ~/kits/jvm-toolchain
cd ~/kits/jvm-toolchain
```

Update the clone with `git pull`. Build and register from the clone as an operator does from a release. If the kit is cloned directly inside `~` (`~/jvm-toolchain`), `build.sh` automatically prints `cd ~/jvm-toolchain/tests && ...` so `add` passes the writable-mount check even with worktree scope enabled.

### Session smoke tests

Run inside a sandbox session started from the clone (or any writable project directory holding it):

```bash
# Offline session: verifies HULL_CACHE_DIR and HULL_SCRATCH_DIR, java21, maven3.9 and its native library, JAVA_HOME, MAVEN_HOME, MAVEN_OPTS, javac and java
bash tests/smoke-jvm.sh

# Mirror or provider session (with maven-central mirror profile active):
bash tests/smoke-maven-mirror.sh
# Or with another Maven Central artifact:
bash tests/smoke-maven-mirror.sh junit:junit:4.13.2
```

### Host unit tests

On native Linux or standalone WSL2:

```bash
python3 -m unittest discover -s tests -v
```

If `/tmp` is world-writable and `$HOME/.cache` is unavailable or group-writable, set `JVM_TOOLCHAIN_TEST_TMPDIR` to a private `0700` directory before running `unittest`.

On Windows PowerShell 5.1 or PowerShell 7:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tests\build_ps1_tests.ps1
# Or with PowerShell 7:
pwsh -NoProfile -File tests\build_ps1_tests.ps1
```

On Linux or macOS with PowerShell 7, run `pwsh -NoProfile -File tests/build_ps1_tests.ps1`.

### Releasing

A release bumps `VERSION` and updates this README's release names and download paths to the new version in the same commit: the release packaging refuses a README that names another version.

Before a version is tagged, an operator runs the offline smoke tests
(`tests/smoke-jvm.sh`) in Hull sessions on x86_64 and on aarch64 and records both runs in
`release-smoke.json`, committing only that file on the tested commit. The
release workflow publishes nothing unless that record confirms the tagged
version on both architectures with no other change since the tested commit.
Mirror smoke tests are manual checks outside this gate. The shared release
files come from hull; see its `docs/propagation.md`, section "Toolchain
kits".
