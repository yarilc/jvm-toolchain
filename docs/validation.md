# Validation record

## align-go-jvm-python-kits-docs (2026-12-31)

Maintenance documentation, comment and validation-record alignment on branch
`align-go-jvm-python-kits-docs`. No OpenSpec change, pin, recipe, mirror
profile, `VERSION` (`1.1.0`) or release archive file list changed.

### Environment

- Linux `aarch64`, Python 3.11.2, rootless Podman without network for the
  test containers.
- Host unit tests ran in a fresh private `0700` directory under the workspace
  `.scratch/<topic>/`, with `TMPDIR`, `HULL_TEST_TMPDIR`, the kit's
  `*_TOOLCHAIN_TEST_TMPDIR` variable, and `HULL_REFERENCE_DIR=<workspace>/hull`.
- PowerShell tests ran offline in `localhost/powershell:1.1.0` (PowerShell
  7.6.11, non-root `ubuntu` user, read-only kit, private `0700` tmpfs subdir);
  PSScriptAnalyzer 1.25.0 ran through `hull/tools/powershell.sh` with
  `HULL_POWERSHELL_IMAGE=localhost/powershell:1.1.0`.
- The test suites ran from prepared scripts that each wrote their own log;
  every result below was checked directly against its log.

### Changes

- `build.sh`: `check_trusted_dir` docstring names `hull/setup/common.py:trusted()`.
- `README.md`: lead names the seven Hull products; Windows wording names
  `podman.exe` on `PATH` and its WSL-backed `hull` Podman Machine instead of
  Podman Desktop; Windows and macOS prerequisites no longer ask for a running
  Podman Machine (wrappers start and stop `hull`); added `-MirrorName`, `-MirrorDefault` and `-NoRegisterHint` in the Windows `build.ps1` parameter summary, and `tests\build_ps1_tests.ps1` on both Windows test lines (with a `pwsh` note for Linux/macOS).
- `CHANGELOG.md`: one `### Changed` and two new `### Fixed` bullets under `## [Unreleased]` (keeping the three existing `### Fixed` bullets).
- `docs/validation.md`: this section, the `kit-ref-9` adoption section (noting
  `kit-ref-7` and `kit-ref-8`), `Release v1.1.0 (2026-12-21)` publication facts,
  closed follow-ups, and sections ordered newest first.

### Verification

| Check | Result |
| --- | --- |
| Unit suite (`unittest discover -s tests -v`) | Pass: `Ran 30 tests in 1.467s`, `OK`, temp dir empty. |
| `tests/build_ps1_tests.ps1` offline in `localhost/powershell:1.1.0` | Pass: `Summary: 11 passed, 0 failed`. |
| PSScriptAnalyzer 1.25.0 (`hull/tools/powershell.sh`) | Pass: exit 0, no findings. |
| `bash -n build.sh tests/smoke-*.sh` | Pass: exit 0. |
| `package_kit.py --check-version`, `--check-tag v1.1.0`, dry run + `sha256sum -c` | Pass: `jvm-toolchain 1.1.0`, `v1.1.0`, 11 files, both archives `OK`. |
| `legacy-names.py .`, `parity.py check block`, `update-check.py inventory` | Pass: exit 0; no legacy names; `block: aligned` and `claude: aligned`; empty "Inventory gaps" and "Copies that differ". |
| `git diff --check main` and scope check | Pass: exit 0; protected files untouched; `1.1.0` changelog notes unchanged. |
| `privacy.py staged` and `privacy.py check --ref HEAD` | Pass: exit 0 before and after committing. |
| Record privacy check | No workstation path, personal detail or model name. |

### Unavailable in this session

- **ShellCheck image:** the pinned ShellCheck 0.12.0 image is not cached
  locally and tests ran offline; `bash -n build.sh tests/smoke-*.sh` passed
  instead.
- **Windows PowerShell 5.1, recreated Podman Machine on macOS/Windows, and
  hosted CI on `x86_64`:** require a Windows/macOS host or a push.

### Follow-up

- Review and merge locally into `main` when ready; push only when the
  maintainer asks.

## kit-ref-9 adoption and hull rename (2026-12-30)

Maintenance update on branch `adopt-kit-ref-9-and-sync-hull-rename` (edit
commit `860e40b`, merged into `main` as `3cd4814` on
2026-12-30). It follows the monorepo's rename from `hull-core` to `hull`.
Earlier shared-file updates were `kit-ref-7` (commit `e825ea7`,
merged into `main` as `fe8c944` on 2026-12-22) and `kit-ref-8`
(commit `114e301`, 2026-12-26).

### Changes

- `kit-ref-9` (`860e40b`, `git show --stat`: 6 files, 29 insertions, 30 deletions: `.github/scripts/package_kit.py`, `.github/workflows/ci.yml`, `.github/workflows/release.yml`, `AGENTS.md`, `README.md` and `tests/test_reference_copy.py`):
  propagated `kit-ref-9` (`hull` commit `ca79dca2`), synced the `AGENTS.md` family workspace block, and updated the `README.md` link from `hull-core` to `hull`.
- `kit-ref-8` (`114e301`, `git show --stat`: 2 files, 5 insertions,
  3 deletions): `.github/scripts/privacy.py` and `tests/test_reference_copy.py`.
- `kit-ref-7` (`e825ea7`, `git show --stat`: 2 files, 10 insertions,
  4 deletions): `.github/scripts/privacy.py` and `tests/test_reference_copy.py`.

### Verification

This record holds no check results of these adoptions. The commit message of
`860e40b` summarizes the checks that ran for `kit-ref-9`:

- `tests/test_reference_copy.py`: `Ran 2 tests`, OK (0 skips).
- Unit suite: `Ran 30 tests`, OK.
- `package_kit.py --check-version` and `git diff --check main`: exit 0.

### Follow-up

- `hull`'s shared memory records the eleven toolchain kits pushed at
  `kit-ref-9`. This record holds no hosted CI result for those pushes.

## align-archive-kits-scripts-docs-and-specs (2026-12-27)

### Environment

- Linux `aarch64`, Python 3.11.2, OpenSpec 2.4.1.
- Unit tests ran in a fresh private `0700` directory under the workspace
  `.scratch/<topic>/`, given as `TMPDIR`, `HULL_TEST_TMPDIR` and
  `JVM_TOOLCHAIN_TEST_TMPDIR`, with `HULL_REFERENCE_DIR=<hull-core>`.
- PowerShell checks ran offline in `localhost/powershell:1.1.0`
  (`--network=none --pull=never --user 1000:1000`, read-only checkout,
  `/work` tmpfs): PowerShell 7.6.11, PSScriptAnalyzer 1.25.0.

### Verification

| Check | Result |
| --- | --- |
| Task 1.1 red: wrapper-list assertions | Python suite: `Ran 28 tests`, `FAILED (failures=1)` on `test_default_install_creates_0700_dir_and_ordered_registration_hints` (missing `any sandbox wrapper (hull-core, hull-amber, hull-cobalt, hull-jade, hull-opal, hull-quartz or hull-slate)`); PowerShell: `Summary: 10 passed, 1 failed` with `registration hint does not name all seven Hull wrappers`. |
| Task 1.2 green: wrapper list in `build.sh` and `build.ps1` | Python suite: `Ran 28 tests`, `OK`; PowerShell: `Summary: 11 passed, 0 failed`; `grep -c 'hull-opal' build.sh build.ps1` reported 1 for each file; `git diff main -- build.sh build.ps1` changed only those two lines. |
| Task 2.1 red: README library and recovery tests | `Ran 30 tests`, `FAILED (failures=12)` in `test_readme_describes_libraries_and_podman_machine_recreation` (2 Operators, 6 Windows, 3 macOS checks and the obsolete-sentence check); `test_readme_names_the_minimum_hull_in_every_platform_section` passed. |
| Task 2.2 green: README library locations, recovery and CA commands | `Ran 30 tests`, `OK`; all 4 `ReadmeTests` passed; `grep -n 'its toolchain and mirror libraries are removed' README.md` found nothing. |
| Task 2.3: `CHANGELOG.md` `### Fixed` entries | `tests/test_release.py`: `Ran 1 test`, `OK`; `git diff main -- CHANGELOG.md` adds lines only between `## [Unreleased]` and `## [1.1.0]`; the `1.1.0` and earlier sections are unchanged. |
| Task 3.1: requirement-to-test coverage | Every named Python test and PowerShell case exists and passed (mapping below), checked against the full suite and offline PowerShell runs. |
| Task 4.1: `python3 -I -B -m unittest discover -s tests -v` | Passed: `Ran 30 tests in 1.213s`, `OK`, 0 skips, exit 0; the private temporary directory was empty afterwards. |
| Task 4.2: `tests/build_ps1_tests.ps1` offline and PSScriptAnalyzer 1.25.0 via hull-core `tools/powershell.sh` | Passed: `Summary: 11 passed, 0 failed`, exit 0; PSScriptAnalyzer exit 0 with no findings. |
| Task 4.3: `bash -n build.sh` and ShellCheck | `bash -n build.sh` exit 0; ShellCheck unavailable (recorded below). |
| Task 4.4: `package_kit.py` checks and dry run | `--check-version` printed `jvm-toolchain 1.1.0`; `--check-tag v1.1.0` printed `jvm-toolchain v1.1.0`; `--extract-notes 1.1.0` matched the unchanged `1.1.0` section; dry run printed `Packaged jvm-toolchain-v1.1.0.tar.gz and jvm-toolchain-v1.1.0.zip (11 files)` and `sha256sum -c SHA256SUMS` reported both `OK`. Dry-run digests (not release digests): tar `3a67f25dcf3838d65185a0174ccd66cbf9bad2f161e2ecc8ba665c643f6eff66`, zip `a1dd7b3aaeec980aba9545a2c7ae6e5f352ff91efd059f2ddfdac5fec612e376`. |
| Task 4.5: `hull-core/tools/update-check.py inventory` | Passed: exit 0; `Inventory gaps` and `Copies that differ` empty; no gap or differing copy for `jvm-toolchain`. |
| Task 4.6: text checks | `git diff --check main` exit 0; no CRLF or UTF-8 BOM in changed files; Markdown link, anchor and GFM table-cell check on `README.md`, `CHANGELOG.md`, `AGENTS.md` and `docs/validation.md`: `checked 4 files; problems 0`; no unescaped pipe in a table code span needed a fix. |
| Task 4.7: scope | `git diff --exit-code main -- VERSION recipes/ mirrors/ .github/ release.json release-smoke.json tests/smoke-*.sh` exit 0; `git diff main --stat` lists only `build.sh`, `build.ps1`, `README.md`, `CHANGELOG.md`, `docs/validation.md`, `tests/test_build_sh.py`, `tests/build_ps1_tests.ps1` and `openspec/changes/align-archive-kits-scripts-docs-and-specs/`; `CHANGELOG.md` `1.1.0` unchanged. |
| Task 4.8: OpenSpec validation and archive simulation | `openspec validate align-archive-kits-scripts-docs-and-specs --strict` reported the change valid (exit 0); pre-archive `openspec validate --all --strict` listed only the 3 pre-archive `>500`-character `spec/jvm-toolchain` warnings and no errors (strict exit 1); on a scratch copy, `openspec archive align-archive-kits-scripts-docs-and-specs --yes` applied `+ 6 added, ~ 3 modified` and post-archive `openspec validate --all --strict` reported `Totals: 1 passed, 0 failed (1 items)` with 0 errors and 0 warnings. |
| Task 4.9: no workstation path, personal detail or AI model | Scan of added lines reported 0 findings. |
| Task 4.11: privacy checks | `python3 -I .github/scripts/privacy.py staged` exited 0 before each commit; `python3 -I .github/scripts/privacy.py check --ref refs/heads/align-archive-kits-scripts-docs-and-specs` exited 0 on implementation commit `0b37dcbdd169c56dcb4415cca77cbddafaf55119` and on the final record commit. |

**Requirement-to-test mapping (task 3.1).**

- **A kit outside a subdirectory stops with relocation guidance:** Python
  tests `test_kit_in_home_without_tests_directory_is_refused` and
  `test_kit_cloned_in_home_uses_tests_as_register_dir`; PowerShell cases
  "Kit placed directly under home without tests directory is refused before
  writing" and "Kit cloned directly under home parent uses tests directory
  for registration".
- **Windows recipes are published read-only:** PowerShell case "Windows
  recipes are published read-only, also over a read-only recipe"; it checks
  the replacement here and the attribute only on Windows. The failed-rebuild
  and attribute cases have no automated test and move to the follow-up.
- **Operators install the kit from verified releases:** Python test
  `test_readme_installs_the_release_of_version`.
- **Registration hint names every Hull wrapper, README states the minimum
  Hull and README describes the libraries and Podman Machine recovery:** the
  tests of groups 1 and 2: `test_default_install_creates_0700_dir_and_ordered_registration_hints`,
  `test_readme_describes_libraries_and_podman_machine_recreation` and
  `test_readme_names_the_minimum_hull_in_every_platform_section`.

### Unavailable in this session

- **ShellCheck (task 4.3):** the pinned ShellCheck image
  (`docker.io/koalaman/shellcheck@sha256:f619045892a01fc24fca1f0e496db18fc4f8db6f71bd691d3042ad33bfac6514`)
  is not in the session's engine (`podman image exists` exited 1); `bash -n
  build.sh` ran instead.
- **markdownlint (task 4.6):** markdownlint is not installed in this session;
  the relative-link, anchor and GFM table-cell check replaced it and reported
  no error.
- **Live Hull session smoke tests:** no live Hull session with a registered
  kit is available in this session; `recipes/` and `tests/smoke-*.sh` did not
  change.
- **Windows PowerShell 5.1, Windows-only read-only cases, and recreated
  Podman Machine on Windows and macOS:** these checks need a Windows host and
  those hosts; the Linux run covers the replacement path of the read-only
  case only.

### Follow-up

Done since this section was written: the change was archived (`e7b6fc3`), merged locally into `main` (`2b0bf3d`) on 2026-12-27, and pushed with `kit-ref-9` (see "kit-ref-9 adoption and hull rename"). The bullets below were open when this section was written.

- On Windows, run `tests\build_ps1_tests.ps1` with Windows PowerShell 5.1 and
  PowerShell 7. Check the read-only attribute after a first build and a
  rebuild, and that a failed replacement keeps the earlier recipe read-only.
- On Windows and on macOS, recreate the `hull` Podman Machine with the recipe
  and the mirror profile registered. Rerun `--hull-setup`, accept the restore
  prompt, and check that `--hull-toolchain list` and `--hull-mirror list` show
  them with no new `add`.
- ShellCheck with the pinned image, hosted CI, and the session smoke tests of
  the next kit release.

## Release v1.1.0 (2026-12-21)

Release candidate preparation on branch `prepare-v1.1.0` (edit commit
`2cc42d8`). The previous documentation update on `main` (`2d7010ec1e81`)
passed hosted GitHub Actions `ci.yml` (`verify`, run `50848605884`, attempt 1).

### Changes

- Bumped `VERSION` from `1.0.0` to `1.1.0`, promoted `## [Unreleased]` in
  `CHANGELOG.md` to `## [1.1.0] - 2026-12-21` with pinned components, and
  updated `README.md` and `tests/build_ps1_tests.ps1` to `1.1.0`.
- Left `release-smoke.json` unchanged pending operator smoke runs on `x86_64`
  and `aarch64` against the merged candidate commit.

### Verification

Unit tests and metadata/packaging checks ran in a `Gemini Hydrogen` subagent
from a prepared script with its own scratch directory and log; every result
was verified directly against the log.

| Check | Result |
| --- | --- |
| `package_kit.py --check-version`, `--check-tag v1.1.0`, `--extract-notes 1.1.0`, `--report-smoke` | Pass (`jvm-toolchain 1.1.0`, `v1.1.0`; `--report-smoke` notes `release-smoke.json` does not yet record `1.1.0`) |
| Reproducible packaging dry-run (`v1.1.0` x2 + `sha256sum -c` + `cmp SHA256SUMS`, 11 files) | Pass |
| Host unit tests (`test_build_sh.py` 25, `test_reference_copy.py` 2, `test_release.py` 1) | Pass: 28 tests, OK |
| PSScriptAnalyzer 1.25.0 (0 findings) and `tests/build_ps1_tests.ps1` (PowerShell 7.6.11 on Linux) | Pass: 11 passed, 0 failed |
| `openspec validate --all`, `legacy-names.py`, CRLF check, `git diff --check`, `privacy.py` | Pass |

### Publication

Facts of `hull`'s record "Kit release v1.1.0 (2026-12-21)" in `docs/validation/archive/hull-core.md` (on `kit-ref-6`, `cff7736`):

- **Candidate:** `1d62ac81080e`, the commit that the operator smoke ran on.
- **Tagged commit:** `14533a66a68a`, the merge of `release-smoke.json`, the only file changed after the candidate.
- **Smoke:** on 2026-12-21 the operator confirmed every required offline smoke test and optional mirror smoke test of the ten updated toolchains, this kit included, on `x86_64` (Windows 11 with WSL, Podman Machine) and `aarch64` (Apple Silicon macOS, Podman Machine) under Hull `v1.2.0`.
- **Hosted CI:** `ci.yml` on the tagged commit, run `50903554501` (`verify`, attempt 1).
- **Release:** `release.yml` run `50904420135` (attempt 1) published [v1.1.0](https://github.com/yarilc/jvm-toolchain/releases/tag/v1.1.0) with 11 files.
- **Published assets:** the session checked the asset names, the tag, the release notes, the checksums and a byte-identical rebuild on 2026-12-21; the operator then verified the attestation signatures with `tools/verify-published-release.py --kit v1.1.0` for all ten kits.

### Follow-up

Done on 2026-12-21: the operator smoke runs, the `release-smoke.json` record, the push, hosted CI and the `v1.1.0` tag (see "Publication"). The bullets below were open when this section was written.

- Merged locally into `main`, awaiting push and hosted CI `verify` on the
  candidate commit.
- Operator smoke runs on `x86_64` and `aarch64` (`tests/smoke-jvm.sh` under
  Hull `v1.2.0`), then record only `release-smoke.json`, push, verify CI, and
  tag `v1.1.0`.
## Kit documentation update (2026-12-21)

Maintenance update on branch `refresh-kit-docs` (edit commit `226174e`).
Updated `README.md` (Linux, macOS, and Windows prerequisite sections) and
`CHANGELOG.md` to name Hull `v1.2.0` as the published minimum Hull version
providing `/hull-cache` and `/hull-scratch` (`toolchain-kit-storage`). No
upstream pin or spec file changed.

### Environment

- Hull session on Linux `aarch64` (Debian 12 runtime image), Python 3.11.2,
  OpenSpec 2.3.0.
- PowerShell checks ran offline in `localhost/powershell:1.0.0` (PowerShell
  7.6.11 LTS, PSScriptAnalyzer 1.25.0).
- ShellCheck 0.12.0 ran offline via `hull-core/tools/shellcheck.sh`
  (`docker.io/koalaman/shellcheck@sha256:f619045892a01fc24fca1f0e496db18fc4f8db6f71bd691d3042ad33bfac6514`,
  `linux/amd64` under emulation).

### Pin status

From "Kit update check (2026-12-21)" at `2026-12-21T16:19Z` in `hull-core`
`docs/validation.md`:

- **Temurin 21 (`eclipse-temurin:21.0.13.1_2-jdk`):** kept. `21.0.13.1+2` is
  still the latest Temurin 21 release on the Adoptium API. The pinned `x86_64`
  index (`sha256:e96f80a2a472`) resolves to the exact same `linux/amd64`
  manifest (`sha256:66219c4020fd`) with all 6 layers identical to the current
  tag; `aarch64` (`sha256:0495408e4437`) is unchanged.
- **Maven 3.9 (`maven:3.9.16-eclipse-temurin-21`):** kept. `3.9.16` remains the
  latest general-availability Maven 3.9 release (`4.0.0-rc-*` excluded as
  pre-release).

### Verification

Unit tests ran in a `Gemini Hydrogen` subagent from a prepared script with its
own scratch directory and log; the report was verified directly against the
log.

| Check | Result |
| --- | --- |
| `python3 -B -m unittest discover -v -s tests -p 'test_*.py'` | Pass: 28 tests, OK |
| `hull-core/setup/toolchains.py validate_recipe` on all 4 recipes (`java21`, `maven3.9`, `x86_64`/`aarch64`) | Pass |
| `hull-core/tools/shellcheck.sh` (ShellCheck 0.12.0, warning level) | Pass: 0 findings |
| PSScriptAnalyzer 1.25.0 (warning/error) on `build.ps1` and `tests/build_ps1_tests.ps1` | Pass: 0 findings |
| `tests/build_ps1_tests.ps1` (PowerShell 7.6.11 on Linux) | Pass: 11 passed, 0 failed |
| `openspec validate --all` | Pass: 1 passed, 0 failed (only pre-existing >500-char requirement warnings unchanged from `main`) |
| Reproducible packaging dry-run (`package_kit.py` twice + `sha256sum -c` + `cmp SHA256SUMS`), `--check-version`, `--check-tag` | Pass |
| `legacy-names.py`, CRLF check, `git diff --cached --check`, `privacy.py identity`, `privacy.py staged` | Pass |

### Unavailable in this session

- **Windows PowerShell 5.1 and host `--hull-toolchain add` / offline & mirror smokes:**
  no Windows host or host wrapper CLI in the session.

### Follow-up

Done since this section was written: the update shipped in `v1.1.0` (see "Release v1.1.0"). The bullets below were open when this section was written.

- Merged locally into `main`, awaiting push by the user and confirmation of
  hosted CI `verify` on the pushed commit.
- Candidate `v1.1.0` packaging and operator smokes on `x86_64` and `aarch64`
  (covering `move-kit-caches-to-hull-cache` under Hull `v1.2.0`) when the user
  starts the next kit release.
