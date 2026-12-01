#!/usr/bin/env bash
# Install the kit's sandbox JVM toolchain recipes (java21-<version>.json and
# maven3.9-<version>.json) and companion Maven Central mirror profile outside
# the kit (README.md, Operators: Linux, WSL2, and macOS). Nothing is built:
# both recipes pin official OCI images by digest, and --container-toolchain add
# pulls and extracts them on demand.
#
# Usage: ./build.sh [OPTIONS]
#
#   --arch ARCH           target Linux architecture: x86_64 or aarch64
#                         (default: host architecture; amd64/x64/arm64 normalized)
#   --recipe-dir DIR      where to write the recipes and mirror profile
#                         (default: ${XDG_CONFIG_HOME:-$HOME/.config}/jvm-toolchain)
#   --mirror-name NAME    installed mirror profile name (default: maven-central)
#   --mirror-default      set "default": true on the installed mirror profile
#                         (default: false)
#   --no-register-hint    omit installed paths and registration commands
#   -h, --help            show this help text
#
# The script needs no network and no container engine. It never changes the
# sandbox toolchain or mirror libraries: it prints ordered commands to register
# java21 then maven3.9, and separate optional commands for the mirror profile.
set -Eeuo pipefail

WRAPPERS='sandbox-container, claude-container, codex-container, opencode-container, pi-container or antigravity-container'

die() { printf 'build.sh: %s\n' "$*" >&2; exit 1; }

usage() {
    sed -n '2,/^[^#]/s/^# \{0,1\}//p' "${BASH_SOURCE[0]}"
}

kit=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
default_config_root=${XDG_CONFIG_HOME:-${HOME:+$HOME/.config}}
recipe_dir=${default_config_root:+$default_config_root/jvm-toolchain}
arch=''
mirror_name='maven-central'
mirror_default=false
register_hint=true

while (($#)); do
    case "$1" in
        --arch) (($# >= 2)) || die '--arch needs an architecture (x86_64 or aarch64)'; arch=$2; shift 2 ;;
        --recipe-dir) (($# >= 2)) || die '--recipe-dir needs a directory'; recipe_dir=$2; shift 2 ;;
        --mirror-name) (($# >= 2)) || die '--mirror-name needs a profile name'; mirror_name=$2; shift 2 ;;
        --mirror-default) mirror_default=true; shift ;;
        --no-register-hint) register_hint=false; shift ;;
        -h|--help) usage; exit 0 ;;
        *) die "unknown argument: $1 (see ./build.sh --help)" ;;
    esac
done

[[ -n "$recipe_dir" ]] || die 'cannot determine default recipe directory (HOME and XDG_CONFIG_HOME are unset); pass --recipe-dir DIR'

# The installed files belong to the user who registers toolchains and mirrors:
# the sandbox runs as that user, and root writes to its own configuration directory.
if [[ "$(id -u)" == 0 ]]; then
    die 'run build.sh as your own user, the one that registers sandbox toolchains: root writes files to its own configuration directory'
fi

command -v python3 >/dev/null || die 'python3 is not installed; the sandbox wrappers need it on this host too'

python3 -I - \
    "$kit" \
    "$recipe_dir" \
    "$arch" \
    "$mirror_name" \
    "$mirror_default" \
    "$register_hint" \
    "$WRAPPERS" <<'PY'
import json
import os
from pathlib import Path
import re
import shlex
import stat
import sys
import tempfile

(
    kit_arg,
    recipe_dir_arg,
    arch_arg,
    mirror_name,
    mirror_default_arg,
    register_hint_arg,
    wrappers,
) = sys.argv[1:]

mirror_default = mirror_default_arg == 'true'
register_hint = register_hint_arg == 'true'

# Dependency order: maven3.9 requires java21.
TOOLCHAINS = ('java21', 'maven3.9')
DEFAULT_MIRROR_NAME = 'maven-central'
ARCH_MAP = {
    'x86_64': 'x86_64',
    'amd64': 'x86_64',
    'x64': 'x86_64',
    'aarch64': 'aarch64',
    'arm64': 'aarch64',
}
NAME_RE = re.compile(r'[a-z0-9][a-z0-9._-]{0,63}')
VERSION_RE = re.compile(r'[A-Za-z0-9][A-Za-z0-9._+-]{0,63}')
MAX_PROFILE_BYTES = 65536


def die(message):
    print(f'build.sh: {message}', file=sys.stderr)
    sys.exit(1)


def is_same_or_inside(path, root):
    return path == root or root in path.parents


def check_trusted_dir(target):
    """Mirror sandbox-container/setup/common.py:trusted() before creating or writing files."""
    uid = os.getuid()
    resolved = target.resolve(strict=False)
    for candidate in (target, *target.parents, resolved, *resolved.parents):
        if os.path.lexists(candidate):
            linfo = os.lstat(candidate)
            if stat.S_ISLNK(linfo.st_mode):
                if linfo.st_uid not in (0, uid):
                    die(f'unsafe symlink in recipe directory path: {candidate}')
                if not candidate.exists():
                    die(f'broken symlink in recipe directory path: {candidate}')
            info = os.stat(candidate)
            if candidate == target or candidate == resolved:
                if stat.S_ISLNK(linfo.st_mode):
                    die(f'recipe directory {target} must not be a symlink; choose a real private directory')
                if not stat.S_ISDIR(info.st_mode):
                    die(f'recipe directory {target} exists and is not a directory')
                if info.st_uid != uid:
                    die(f'recipe directory {target} is not owned by your user; choose another --recipe-dir')
            elif info.st_uid not in (0, uid):
                die(f'unsafe ancestor directory {candidate}: not owned by your user or root; choose another --recipe-dir')
            if info.st_mode & 0o022:
                die(f'unsafe directory permissions on {candidate} ({oct(stat.S_IMODE(info.st_mode))}): '
                    'sandbox --container-mirror requires ancestors not writable by group or others '
                    f'(fix with chmod 700 {shlex.quote(str(candidate))} or pass --recipe-dir)')


def write_atomic(directory, filename, data):
    fd, tmp_path = tempfile.mkstemp(prefix=f'.{filename}.', dir=str(directory))
    try:
        with os.fdopen(fd, 'wb') as handle:
            handle.write(data)
        os.chmod(tmp_path, 0o644)
        os.replace(tmp_path, str(directory / filename))
    except BaseException:
        try:
            os.unlink(tmp_path)
        except OSError:
            pass
        raise


kit = Path(kit_arg).resolve(strict=True)
if not recipe_dir_arg.startswith('/'):
    recipe_dir_abs = Path(os.path.abspath(recipe_dir_arg))
else:
    recipe_dir_abs = Path(os.path.normpath(recipe_dir_arg))
recipe_dir_resolved = recipe_dir_abs.resolve(strict=False)

if is_same_or_inside(recipe_dir_abs, kit) or is_same_or_inside(recipe_dir_resolved, kit):
    die(f'the recipe directory {recipe_dir_abs} is inside the kit; the sandbox refuses recipes inside '
        "a session's writable mounts, so choose a directory outside it (--recipe-dir)")

recipes_dir = kit / 'recipes'
arch_sets = []
for tool in TOOLCHAINS:
    found = {
        path.name[len(f'{tool}.'):-len('.json')]
        for path in recipes_dir.glob(f'{tool}.*.json')
        if path.is_file()
    }
    arch_sets.append(found)
available_arches = sorted(set.intersection(*arch_sets)) if arch_sets else []
if not available_arches:
    die(f'no complete reviewed JVM recipe set found under {recipes_dir}')

raw_arch = arch_arg or os.uname().machine
selected_arch = ARCH_MAP.get(raw_arch.lower())
if selected_arch is None:
    die(f'unsupported architecture {raw_arch!r}; use one of: {", ".join(available_arches)}')
if selected_arch not in available_arches:
    die(f'no reviewed JVM recipes for architecture {selected_arch}; available: {", ".join(available_arches)} (see README.md)')

# Load and validate every recipe before touching the filesystem.
prepared_recipes = []
for tool in TOOLCHAINS:
    source = recipes_dir / f'{tool}.{selected_arch}.json'
    try:
        raw_bytes = source.read_bytes()
        obj = json.loads(raw_bytes.decode('utf-8'))
    except (OSError, UnicodeDecodeError, ValueError) as error:
        die(f'cannot read {source}: {error}')
    if not isinstance(obj, dict) or obj.get('name') != tool:
        die(f'{source} does not name the toolchain {tool}')
    version = obj.get('version')
    if not isinstance(version, str) or not VERSION_RE.fullmatch(version):
        die(f'{source} has no usable version: {version!r}')
    prepared_recipes.append((tool, version, f'{tool}-{version}.json', raw_bytes))

# Validate mirror profile and optional customization before touching the filesystem.
if not NAME_RE.fullmatch(mirror_name):
    die(f'invalid --mirror-name {mirror_name!r}: must match [a-z0-9][a-z0-9._-]{{0,63}}')

source_mirror = kit / 'mirrors' / f'{DEFAULT_MIRROR_NAME}.json'
try:
    mirror_raw_bytes = source_mirror.read_bytes()
    mirror_obj = json.loads(mirror_raw_bytes.decode('utf-8'))
except (OSError, UnicodeDecodeError, ValueError) as error:
    die(f'cannot read {source_mirror}: {error}')

if not isinstance(mirror_obj, dict) or mirror_obj.get('name') != DEFAULT_MIRROR_NAME:
    die(f'{source_mirror} does not name the mirror profile {DEFAULT_MIRROR_NAME}')
mirror_revision = mirror_obj.get('revision')
if not isinstance(mirror_revision, str) or not VERSION_RE.fullmatch(mirror_revision):
    die(f'{source_mirror} has no usable revision: {mirror_revision!r}')

if mirror_name == DEFAULT_MIRROR_NAME and not mirror_default:
    mirror_bytes = mirror_raw_bytes
else:
    updated_mirror = dict(mirror_obj)
    updated_mirror['name'] = mirror_name
    updated_mirror['default'] = mirror_default
    mirror_bytes = (json.dumps(updated_mirror, indent=2) + '\n').encode('utf-8')
if len(mirror_bytes) > MAX_PROFILE_BYTES:
    die('mirror profile exceeds the 64 KiB sandbox limit')
mirror_filename = f'{mirror_name}-mirror-{mirror_revision}.json'

# Validate trusted ancestors and determine registration directory before writing.
check_trusted_dir(recipe_dir_abs)

register_dir = kit
kit_parent = kit.parent
if kit_parent == Path('/') or is_same_or_inside(recipe_dir_abs, kit_parent) or is_same_or_inside(recipe_dir_resolved, kit_parent):
    register_dir = kit / 'tests'
    if not register_dir.is_dir():
        die(f'the kit has no tests directory ({register_dir}); clone the kit again')

# Create missing directories privately (0700) so --container-mirror add trusted() succeeds.
old_umask = os.umask(0o077)
try:
    recipe_dir_abs.mkdir(mode=0o700, parents=True, exist_ok=True)
    os.chmod(recipe_dir_abs, 0o700)
finally:
    os.umask(old_umask)

installed_recipes = []
for tool, version, filename, data in prepared_recipes:
    write_atomic(recipe_dir_abs, filename, data)
    installed_recipes.append((tool, version, recipe_dir_abs / filename))

write_atomic(recipe_dir_abs, mirror_filename, mirror_bytes)
mirror_path = recipe_dir_abs / mirror_filename

summary = ', '.join(f'{tool} {version}' for tool, version, _ in installed_recipes)
print(f'\nInstalled the JVM recipes ({summary}; {selected_arch}; nothing to build: images are pinned by digest)')
print(f'and the {mirror_name} Maven Central mirror profile.')

if register_hint:
    for tool, _, path in installed_recipes:
        print(f'Recipe ({tool}): {path}')
    print(f'Mirror profile: {mirror_path}')
    print(f'\nRegister the toolchains in dependency order with any sandbox wrapper ({wrappers}), for example:\n')
    for _, _, path in installed_recipes:
        print(f'  cd {shlex.quote(str(register_dir))} && sandbox-container --container-toolchain add {shlex.quote(str(path))}')
    print('\nOptionally register and verify the Maven Central mirror profile (for mirror or provider mode):\n')
    print(f'  cd {shlex.quote(str(register_dir))} && sandbox-container --container-mirror add {shlex.quote(str(mirror_path))}')
    print(f'  sandbox-container --container-mirror verify {shlex.quote(mirror_name)}')
    print('\nRun registration commands as printed, not from ~: the wrappers refuse files inside the directory they run from.')
PY
