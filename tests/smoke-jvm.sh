#!/usr/bin/env bash
# Offline smoke test for the Java 21 and Maven 3.9 sandbox toolchains inside a
# sandbox session.
#
# Run inside an offline sandbox session from a writable workspace directory, in a
# Hull release whose sessions provide /hull-cache and /hull-scratch:
#   bash tests/smoke-jvm.sh
set -Eeuo pipefail

fail() {
    printf 'jvm-toolchain smoke test: %s\n' "$*" >&2
    exit 1
}

work=''
cleanup() {
    local status=$?
    if [[ -n "$work" && -e "$work" ]]; then
        chmod -R u+w -- "$work" 2>/dev/null || true
        rm -rf -- "$work"
    fi
    if (( status == 0 )); then
        printf 'JVM offline smoke test passed (java21 %s, maven3.9 %s).\n' \
            "${expected_java:-unknown}" "${expected_maven:-unknown}"
    fi
    exit "$status"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

project_root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
# The maven3.9 recipe keeps the local repository in /hull-cache and the JVM temporary
# directory in /hull-scratch, which Hull sessions provide from the release that added them.
if [[ "${HULL_CACHE_DIR:-}" != /hull-cache || "${HULL_SCRATCH_DIR:-}" != /hull-scratch ]]; then
    fail 'requires a Hull release whose sessions set HULL_CACHE_DIR=/hull-cache and HULL_SCRATCH_DIR=/hull-scratch; see the README prerequisites'
fi

toolchains_root=${HULL_TOOLCHAINS_MOUNT:-/toolchains}
java_env=$toolchains_root/java21/env.sh
maven_env=$toolchains_root/maven3.9/env.sh

if [[ ! -r "$java_env" ]]; then
    fail "java21 toolchain is unavailable ($java_env not found). Register java21-<version>.json first with --hull-toolchain add on the host (see README.md)."
fi
if [[ ! -r "$maven_env" ]]; then
    fail "maven3.9 toolchain is unavailable ($maven_env not found). Register maven3.9-<version>.json after java21 with --hull-toolchain add on the host (see README.md)."
fi

arch_raw=$(uname -m)
case "$arch_raw" in
    x86_64|amd64) arch='x86_64' ;;
    aarch64|arm64) arch='aarch64' ;;
    *) arch='x86_64' ;;
esac

java_recipe=$project_root/recipes/java21.$arch.json
[[ -f "$java_recipe" ]] || java_recipe=$project_root/recipes/java21.x86_64.json
maven_recipe=$project_root/recipes/maven3.9.$arch.json
[[ -f "$maven_recipe" ]] || maven_recipe=$project_root/recipes/maven3.9.x86_64.json
[[ -f "$java_recipe" && -f "$maven_recipe" ]] || fail "Could not find kit recipe files under $project_root/recipes."

expected_java=$(python3 -c 'import json, sys; print(json.load(open(sys.argv[1], encoding="utf-8"))["version"])' "$java_recipe") \
    || fail "Could not read expected Java version from $java_recipe."
expected_maven=$(python3 -c 'import json, sys; print(json.load(open(sys.argv[1], encoding="utf-8"))["version"])' "$maven_recipe") \
    || fail "Could not read expected Maven version from $maven_recipe."

# Sourcing maven3.9/env.sh must also load its required java21/env.sh dependency.
# shellcheck source=/dev/null
. "$maven_env"

for cmd in java javac mvn; do
    command -v "$cmd" >/dev/null 2>&1 || fail "$cmd is not on PATH after sourcing $maven_env."
done

[[ "${JAVA_HOME:-}" == "$toolchains_root/java21" ]] || fail "Expected JAVA_HOME=$toolchains_root/java21, got: ${JAVA_HOME:-<unset>}"
[[ "${MAVEN_HOME:-}" == "$toolchains_root/maven3.9" ]] || fail "Expected MAVEN_HOME=$toolchains_root/maven3.9, got: ${MAVEN_HOME:-<unset>}"
expected_opts='-Dmaven.repo.local=/hull-cache/maven/repository -Djava.io.tmpdir=/hull-scratch'
[[ "${MAVEN_OPTS:-}" == "$expected_opts" ]] || fail "Expected MAVEN_OPTS=$expected_opts, got: ${MAVEN_OPTS:-<unset>}"

java_out=$(java -version 2>&1) || fail "java -version failed."
case "$java_out" in
    *"$expected_java"*) ;;
    *) fail "Expected Java $expected_java from $java_recipe, got: $java_out" ;;
esac

javac_out=$(javac -version 2>&1) || fail "javac -version failed."
case "$javac_out" in
    *"$expected_java"*) ;;
    *) fail "Expected javac $expected_java from $java_recipe, got: $javac_out" ;;
esac

mvn_out=$(mvn -v 2>&1) || fail "mvn -v failed."
case "$mvn_out" in
    *"Apache Maven $expected_maven"*) ;;
    *) fail "Expected Apache Maven $expected_maven from $maven_recipe, got: $mvn_out" ;;
esac
# With the JVM temporary directory on the executable /hull-scratch, jansi loads its native library.
case "$mvn_out" in
    *'Failed to load native library'*|*UnsatisfiedLinkError*)
        fail "mvn -v could not load its native console library: $mvn_out" ;;
esac

work=$(mktemp -d "$PWD/.jvm-smoke.XXXXXX") || fail "Could not create a temporary directory in $PWD."
cat > "$work/Smoke.java" <<'EOF'
public class Smoke {
    public static void main(String[] args) {
        System.out.println("jvm-smoke-ok");
    }
}
EOF

javac "$work/Smoke.java" || fail "javac failed offline."
run_out=$(java -cp "$work" Smoke) || fail "java execution failed offline."
[[ "$run_out" == 'jvm-smoke-ok' ]] || fail "Unexpected Java program output: $run_out"
