# Design

## Context

See `proposal.md` for motivation. `jvm-toolchain` already implements dual-recipe architecture discovery in `build.sh` and `build.ps1` (normalizing `amd64`/`x64` to `x86_64` and `arm64` to `aarch64`, accepting an architecture only when both `java21.<arch>.json` and `maven3.9.<arch>.json` exist).

Upstream inspection on 2026-12-01 confirmed that both OCI digests pinned by the `x86_64` recipes are multi-platform OCI image indexes containing verified `linux/arm64/v8` manifests:
- `eclipse-temurin` (`0a3f3298...`) -> `linux/arm64/v8` child `sha256:9919f7eb065001785f3c6491886b871385d9b9039f1c0efa0d0bb2c57b6e1b62` (`os=linux`, `arch=arm64`, `variant=v8`, `JAVA_HOME=/opt/java/openjdk`).
- `maven` (`99e61abc...`, `3.9.16-eclipse-temurin-21-noble`) -> `linux/arm64/v8` child `sha256:71a6832f657180ea206901ffc548c0e73a257cb09b4912619177586d0268d59c` (`os=linux`, `arch=arm64`, `variant=v8`).

## Goals / Non-Goals

**Goals:**
- Publish `recipes/java21.aarch64.json` and `recipes/maven3.9.aarch64.json` pinned to their verified `linux/arm64/v8` manifest digests.
- Document the native Apple Silicon macOS terminal workflow (Model B, `sandbox-ref-47+` and `sandbox-ref-48+`) in `README.md`.
- Keep `x86_64` recipes, `build.sh`, `build.ps1`, and `mirrors/maven-central.json` unchanged.

**Non-Goals:**
- Upgrading Java (`21.0.13`) or Maven (`3.9.16`) versions.

## Decisions

1. **Pin platform-specific `linux/arm64/v8` child digests in both `*.aarch64.json` recipes.**
   - Matches `go-toolchain` and `node-toolchain` conventions, guaranteeing `aarch64` recipes unambiguously resolve to `linux/arm64/v8` manifests.
2. **Document native macOS Model B workflow.**
   - Operators clone `~/kits/jvm-toolchain` under `$HOME` on the Mac, run `./build.sh` natively (`arm64` -> `aarch64`), and run the printed `sandbox-container --container-toolchain add` (`java21` then `maven3.9`) and optional `--container-mirror add`/`verify` commands directly from the Mac terminal.

## Risks / Trade-offs

- [Real Apple Silicon hardware validation cannot run inside this x86_64 WSL2 session] → Both `linux/arm64/v8` OCI manifests were verified against Docker Hub, and host unit suites verify exact recipe bytes and `--arch aarch64`/`arm64` installation; full Apple Silicon registration and `smoke-jvm.sh` / `smoke-maven-mirror.sh` follow in hardware validation.
