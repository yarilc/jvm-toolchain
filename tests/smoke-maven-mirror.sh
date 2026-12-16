#!/usr/bin/env bash
# Mirror-mode smoke test for Maven Central dependency resolution inside a
# sandbox session configured with mirror or provider networking.
#
# Usage (inside a sandbox session):
#   bash tests/smoke-maven-mirror.sh [groupId:artifactId:version]
#
# Default artifact:
#   org.hamcrest:hamcrest-core:1.3
set -Eeuo pipefail

fail() {
    printf 'jvm-toolchain mirror smoke test: %s\n' "$*" >&2
    exit 1
}

coord=${1:-org.hamcrest:hamcrest-core:1.3}
IFS=':' read -r group_id artifact_id artifact_version extra <<< "$coord"
if [[ -z "$group_id" || -z "$artifact_id" || -z "$artifact_version" || -n "${extra:-}" ]]; then
    fail "Coordinate must be groupId:artifactId:version (got: $coord)."
fi

work=''
cleanup() {
    local status=$?
    if [[ -n "$work" && -e "$work" ]]; then
        chmod -R u+w -- "$work" 2>/dev/null || true
        rm -rf -- "$work"
    fi
    if (( status == 0 )); then
        printf 'Maven mirror smoke test passed (%s).\n' "$coord"
    fi
    exit "$status"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

# The maven3.9 recipe keeps the local repository in /hull-cache and the JVM temporary
# directory in /hull-scratch, which Hull sessions provide from the release that added them.
if [[ "${HULL_CACHE_DIR:-}" != /hull-cache || "${HULL_SCRATCH_DIR:-}" != /hull-scratch ]]; then
    fail 'requires a Hull release whose sessions set HULL_CACHE_DIR=/hull-cache and HULL_SCRATCH_DIR=/hull-scratch; see the README prerequisites'
fi

toolchains_root=${HULL_TOOLCHAINS_MOUNT:-/toolchains}
java_env=$toolchains_root/java21/env.sh
maven_env=$toolchains_root/maven3.9/env.sh

if [[ ! -r "$java_env" ]]; then
    fail "java21 toolchain is unavailable ($java_env not found). Register java21-<version>.json on the host (see README.md)."
fi
if [[ ! -r "$maven_env" ]]; then
    fail "maven3.9 toolchain is unavailable ($maven_env not found). Register maven3.9-<version>.json on the host (see README.md)."
fi

# shellcheck source=/dev/null
. "$maven_env"

command -v mvn >/dev/null 2>&1 || fail "mvn is not on PATH after sourcing $maven_env."

settings_file=${HULL_MAVEN_SETTINGS:-/opt/hull-egress/client/maven-settings.xml}
case "${MAVEN_ARGS:-}" in
    *"--settings $settings_file"*) ;;
    *) fail "MAVEN_ARGS does not point to $settings_file (got: ${MAVEN_ARGS:-<unset>}). Start a mirror or provider session with an active Maven Central mirror profile (see README.md)." ;;
esac

[[ -r "$settings_file" ]] || fail "Maven mirror settings file is missing or unreadable: $settings_file."
grep -q 'http://127\.0\.0\.1:18081/mirror/' "$settings_file" \
    || fail "$settings_file does not configure the local sandbox mirror URL."
grep -q '<mirrorOf>\*</mirrorOf>' "$settings_file" \
    || fail "$settings_file does not mirror all repositories (<mirrorOf>*</mirrorOf>)."

work=$(mktemp -d "$PWD/.maven-mirror-smoke.XXXXXX") || fail "Could not create a temporary directory in $PWD."
# A fresh local repository, so that artifacts already in the persistent /hull-cache
# repository cannot satisfy the request without the mirror.
mkdir -p -- "$work/m2" "$work/src/main/java"

cat > "$work/pom.xml" <<EOF
<project xmlns="http://maven.apache.org/POM/4.0.0"
         xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"
         xsi:schemaLocation="http://maven.apache.org/POM/4.0.0 http://maven.apache.org/xsd/maven-4.0.0.xsd">
  <modelVersion>4.0.0</modelVersion>
  <groupId>example.com</groupId>
  <artifactId>maven-mirror-smoke</artifactId>
  <version>1.0.0</version>
  <properties>
    <project.build.sourceEncoding>UTF-8</project.build.sourceEncoding>
    <maven.compiler.release>21</maven.compiler.release>
  </properties>
  <dependencies>
    <dependency>
      <groupId>${group_id}</groupId>
      <artifactId>${artifact_id}</artifactId>
      <version>${artifact_version}</version>
    </dependency>
  </dependencies>
</project>
EOF

cat > "$work/src/main/java/MirrorSmoke.java" <<'EOF'
public class MirrorSmoke {
    public static void main(String[] args) {
        System.out.println("maven-mirror-smoke-ok");
    }
}
EOF

if ! (cd -- "$work" && mvn -B -Dmaven.repo.local="$work/m2" test-compile); then
    fail "mvn test-compile failed resolving $coord through $settings_file."
fi
