"""Host unit tests for jvm-toolchain recipes, mirror profile, and build.sh."""

import json
import os
from pathlib import Path
import re
import shutil
import stat
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
KIT = 'jvm-toolchain'
VERSION = (ROOT / 'VERSION').read_text(encoding='utf-8').strip()
# The variables of a Hull session that provides the guest cache and scratch.
SESSION = {'PATH': os.environ.get('PATH', '/usr/bin:/bin'),
           'HULL_CACHE_DIR': '/hull-cache', 'HULL_SCRATCH_DIR': '/hull-scratch'}
MAINTAINERS = '\n## Maintainers: working from a clone\n'
# The Hull wrappers that the registration hint of both build scripts names.
WRAPPERS = 'hull-core, hull-amber, hull-cobalt, hull-jade, hull-opal, hull-quartz or hull-slate'
BUILD_SH = ROOT / 'build.sh'
JAVA_RECIPE = ROOT / 'recipes/java21.x86_64.json'
MAVEN_RECIPE = ROOT / 'recipes/maven3.9.x86_64.json'
JAVA_ARM64_RECIPE = ROOT / 'recipes/java21.aarch64.json'
MAVEN_ARM64_RECIPE = ROOT / 'recipes/maven3.9.aarch64.json'
MIRROR_PROFILE = ROOT / 'mirrors/maven-central.json'


def path_is_trusted(path):
    """Return True when path and every existing ancestor satisfy sandbox trusted()."""
    uid = os.getuid()
    resolved = path.resolve(strict=False)
    for candidate in (path, *path.parents, resolved, *resolved.parents):
        if not os.path.lexists(candidate):
            continue
        info = os.stat(candidate)
        if info.st_uid not in (0, uid) or (info.st_mode & 0o022):
            return False
    return True


def trusted_temp_root():
    """Find a writable directory with trusted ancestors, or return None."""
    candidates = []
    for var in ('JVM_TOOLCHAIN_TEST_TMPDIR', 'HULL_TEST_TMPDIR'):
        value = os.environ.get(var, '').strip()
        if value:
            candidates.append(Path(value))
    home = Path.home()
    candidates.extend([home / '.cache', home, Path(tempfile.gettempdir())])
    for candidate in candidates:
        try:
            candidate.mkdir(mode=0o700, parents=True, exist_ok=True)
        except OSError:
            continue
        if candidate.is_dir() and os.access(candidate, os.W_OK | os.X_OK) and path_is_trusted(candidate):
            return candidate
    return None


class RecipeAndMirrorTests(unittest.TestCase):
    def test_java21_and_maven39_recipes_are_pinned_schema_2(self):
        java = json.loads(JAVA_RECIPE.read_text(encoding='utf-8'))
        self.assertEqual(java['schema'], 2)
        self.assertEqual(java['name'], 'java21')
        self.assertEqual(java['version'], '21.0.13.1')
        self.assertIs(java['default'], True)
        self.assertEqual(java['path'], ['bin'])
        self.assertEqual(java['env'], {'JAVA_HOME': {'toolchain': ''}})
        self.assertEqual(java['check'], ['java', '-version'])
        self.assertEqual(java['sources'], [{
            'image': 'docker.io/library/eclipse-temurin@sha256:e96f80a2a47215f3bab2927bbdae032cbd0bee7a402a5efd0a6b55e8dc55771a',
            'path': '/opt/java/openjdk',
        }])

        maven = json.loads(MAVEN_RECIPE.read_text(encoding='utf-8'))
        self.assertEqual(maven['schema'], 2)
        self.assertEqual(maven['name'], 'maven3.9')
        self.assertEqual(maven['version'], '3.9.16')
        self.assertIs(maven['default'], True)
        self.assertEqual(maven['path'], ['bin'])
        self.assertEqual(maven['requires'], ['java21'])
        self.assertEqual(maven['registries'], ['maven-central'])
        self.assertEqual(maven['env'], {
            'MAVEN_HOME': {'toolchain': ''},
            'MAVEN_OPTS': {'value': '-Dmaven.repo.local=/hull-cache/maven/repository -Djava.io.tmpdir=/hull-scratch'},
        })
        self.assertEqual(maven['check'], ['mvn', '-v'])
        self.assertEqual(maven['sources'], [{
            'image': 'docker.io/library/maven@sha256:99e61abcff91a9b1333463bd8451fb18495d6eba9250ac66a338b518f8278320',
            'path': '/usr/share/maven',
        }])
        self.assertFalse(any('jansi' in note for note in maven['notes']))
        self.assertTrue(any('--hull-mirror add <file>' in note for note in maven['notes']))

    def test_recipes_keep_data_off_memory_and_home_storage(self):
        # toolchain-kit-storage: caches go to /hull-cache, executed data to /hull-scratch.
        for path in (JAVA_RECIPE, JAVA_ARM64_RECIPE, MAVEN_RECIPE, MAVEN_ARM64_RECIPE):
            recipe = json.loads(path.read_text(encoding='utf-8'))
            self.assertNotIn('TMPDIR', recipe['env'], f'{path.name} sets TMPDIR')
            for name, item in recipe['env'].items():
                with self.subTest(recipe=path.name, variable=name):
                    self.assertNotRegex(item.get('value', ''), r'(^|[\s=:])(/tmp|/var/tmp|/hull-home)(/|:|\s|$)',
                                        f'{path.name}: {name} names /tmp, /var/tmp or /hull-home')

    def test_aarch64_java21_and_maven39_recipes_are_pinned_schema_2(self):
        java_x86 = json.loads(JAVA_RECIPE.read_text(encoding='utf-8'))
        java_arm = json.loads(JAVA_ARM64_RECIPE.read_text(encoding='utf-8'))
        self.assertEqual(java_arm['sources'], [{
            'image': 'docker.io/library/eclipse-temurin@sha256:d0f10a14974ebf2f1902a4d1930a30e88f852a41766fbe8468e18b4b4f346dec',
            'path': '/opt/java/openjdk',
        }])
        for key in ('schema', 'name', 'version', 'path', 'env', 'check', 'default'):
            self.assertEqual(java_arm[key], java_x86[key], f'java21 mismatch in {key}')

        maven_x86 = json.loads(MAVEN_RECIPE.read_text(encoding='utf-8'))
        maven_arm = json.loads(MAVEN_ARM64_RECIPE.read_text(encoding='utf-8'))
        self.assertEqual(maven_arm['sources'], [{
            'image': 'docker.io/library/maven@sha256:71a6832f657180ea206901ffc548c0e73a257cb09b4912619177586d0268d59c',
            'path': '/usr/share/maven',
        }])
        for key in ('schema', 'name', 'version', 'path', 'env', 'requires', 'registries', 'notes', 'check', 'default'):
            self.assertEqual(maven_arm[key], maven_x86[key], f'maven3.9 mismatch in {key}')

    def test_maven_central_mirror_profile_is_reviewed_public_schema_1(self):
        profile = json.loads(MIRROR_PROFILE.read_text(encoding='utf-8'))
        self.assertEqual(profile, {
            'schema': 1,
            'name': 'maven-central',
            'revision': '1',
            'default': False,
            'upstreams': [{
                'id': 'central',
                'ecosystem': 'maven',
                'base_url': 'https://repo1.maven.org/maven2/',
            }],
        })

    def test_repo_text_files_use_lf_and_no_bom(self):
        patterns = ('.gitignore', '.gitattributes', 'build.sh', 'build.ps1', 'README.md',
                    'recipes/*.json', 'mirrors/*.json', 'tests/*.py', 'tests/*.sh', 'tests/*.ps1')
        checked = 0
        for pattern in patterns:
            for path in sorted(ROOT.glob(pattern)):
                if not path.is_file():
                    continue
                checked += 1
                raw = path.read_bytes()
                self.assertNotIn(b'\r', raw, f'CRLF found in {path.relative_to(ROOT)}')
                self.assertFalse(raw.startswith(b'\xef\xbb\xbf'), f'UTF-8 BOM found in {path.relative_to(ROOT)}')
        self.assertGreaterEqual(checked, 6)


class BuildShTests(unittest.TestCase):
    def setUp(self):
        self.trusted_root = trusted_temp_root()
        if self.trusted_root is not None:
            self.tmp = tempfile.TemporaryDirectory(prefix='jvm-tc-test-', dir=str(self.trusted_root))
            self.addCleanup(self.tmp.cleanup)
            self.work = Path(self.tmp.name)
            os.chmod(self.work, 0o700)
        else:
            self.work = None

    def require_trusted_work(self):
        if self.work is None:
            self.skipTest('No private trusted temp root found; set JVM_TOOLCHAIN_TEST_TMPDIR to a 0700 directory')
        return self.work

    def run_build(self, *args, script=BUILD_SH, env=None, cwd=None):
        run_env = dict(os.environ) if env is None else dict(env)
        return subprocess.run(
            ['bash', str(script), *args],
            cwd=str(cwd or script.parent),
            env=run_env,
            capture_output=True,
            text=True,
            timeout=30,
        )

    def base_env(self, home):
        return {
            'PATH': os.environ.get('PATH', '/usr/bin:/bin'),
            'HOME': str(home),
        }

    def test_help_exits_zero(self):
        result = self.run_build('--help')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('--arch', result.stdout)
        self.assertIn('--mirror-name', result.stdout)

    def test_default_install_creates_0700_dir_and_ordered_registration_hints(self):
        work = self.require_trusted_work()
        home = work / 'home'
        home.mkdir(mode=0o700)
        result = self.run_build('--arch', 'x86_64', env=self.base_env(home))
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn(f'any sandbox wrapper ({WRAPPERS})', result.stdout)

        out_dir = home / '.config/jvm-toolchain'
        java_out = out_dir / 'java21-21.0.13.1.json'
        maven_out = out_dir / 'maven3.9-3.9.16.json'
        mirror_out = out_dir / 'maven-central-mirror-1.json'
        self.assertTrue(out_dir.is_dir())
        self.assertEqual(stat.S_IMODE(out_dir.stat().st_mode), 0o700)
        self.assertEqual(java_out.read_bytes(), JAVA_RECIPE.read_bytes())
        self.assertEqual(maven_out.read_bytes(), MAVEN_RECIPE.read_bytes())
        self.assertEqual(mirror_out.read_bytes(), MIRROR_PROFILE.read_bytes())
        self.assertEqual(
            sorted(p.name for p in out_dir.iterdir()),
            ['java21-21.0.13.1.json', 'maven-central-mirror-1.json', 'maven3.9-3.9.16.json'],
        )
        java_idx = result.stdout.find('--hull-toolchain add ' + str(java_out))
        maven_idx = result.stdout.find('--hull-toolchain add ' + str(maven_out))
        mirror_idx = result.stdout.find('--hull-mirror add ' + str(mirror_out))
        self.assertGreater(java_idx, -1)
        self.assertGreater(maven_idx, java_idx)
        self.assertGreater(mirror_idx, maven_idx)
        self.assertIn('hull-core --hull-mirror verify maven-central', result.stdout)

    def test_xdg_config_home_and_custom_recipe_dir_with_special_chars(self):
        work = self.require_trusted_work()
        home = work / 'home'
        xdg = work / 'xdg'
        home.mkdir(mode=0o700)
        xdg.mkdir(mode=0o700)
        env = self.base_env(home)
        env['XDG_CONFIG_HOME'] = str(xdg)
        result = self.run_build('--arch', 'amd64', env=env)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertTrue((xdg / 'jvm-toolchain/java21-21.0.13.1.json').is_file())
        self.assertTrue((xdg / 'jvm-toolchain/maven3.9-3.9.16.json').is_file())
        self.assertTrue((xdg / 'jvm-toolchain/maven-central-mirror-1.json').is_file())

        spaced = work / "operator's jvm dir"
        result = self.run_build('--arch', 'x64', '--recipe-dir', str(spaced), env=env)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("operator'\"'\"'s jvm dir/java21-21.0.13.1.json", result.stdout)
        self.assertIn("operator'\"'\"'s jvm dir/maven3.9-3.9.16.json", result.stdout)
        self.assertIn("operator'\"'\"'s jvm dir/maven-central-mirror-1.json", result.stdout)

    def test_atomic_reinstall_replaces_all_three_files(self):
        work = self.require_trusted_work()
        out_dir = work / 'out'
        out_dir.mkdir(mode=0o700)
        for name in ('java21-21.0.13.1.json', 'maven3.9-3.9.16.json', 'maven-central-mirror-1.json'):
            (out_dir / name).write_text('{"stale": true}\n', encoding='utf-8')
        result = self.run_build('--arch', 'x86_64', '--recipe-dir', str(out_dir), env=self.base_env(work))
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual((out_dir / 'java21-21.0.13.1.json').read_bytes(), JAVA_RECIPE.read_bytes())
        self.assertEqual((out_dir / 'maven3.9-3.9.16.json').read_bytes(), MAVEN_RECIPE.read_bytes())
        self.assertEqual((out_dir / 'maven-central-mirror-1.json').read_bytes(), MIRROR_PROFILE.read_bytes())
        self.assertEqual(len(list(out_dir.iterdir())), 3)

    def test_aarch64_and_arm64_install_exact_aarch64_recipes(self):
        work = self.require_trusted_work()
        for arch_arg in ('aarch64', 'arm64'):
            with self.subTest(arch=arch_arg):
                out_dir = work / f'out-{arch_arg}'
                result = self.run_build('--arch', arch_arg, '--recipe-dir', str(out_dir), env=self.base_env(work))
                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertEqual((out_dir / 'java21-21.0.13.1.json').read_bytes(), JAVA_ARM64_RECIPE.read_bytes())
                self.assertEqual((out_dir / 'maven3.9-3.9.16.json').read_bytes(), MAVEN_ARM64_RECIPE.read_bytes())
                self.assertEqual((out_dir / 'maven-central-mirror-1.json').read_bytes(), MIRROR_PROFILE.read_bytes())
                self.assertIn('; aarch64;', result.stdout)

    def test_unsupported_architecture_fails_without_writing(self):
        work = self.require_trusted_work()
        out_dir = work / 'arch-out'
        for bad_arch in ('riscv64', 'ppc64le'):
            with self.subTest(arch=bad_arch):
                result = self.run_build('--arch', bad_arch, '--recipe-dir', str(out_dir), env=self.base_env(work))
                self.assertNotEqual(result.returncode, 0)
                self.assertIn('aarch64', result.stderr)
                self.assertIn('x86_64', result.stderr)
                self.assertFalse(out_dir.exists())

    def test_refuses_root_user(self):
        work = self.require_trusted_work()
        fake_bin = work / 'fake-bin'
        fake_bin.mkdir(mode=0o700)
        fake_id = fake_bin / 'id'
        fake_id.write_text('#!/bin/sh\necho 0\n', encoding='utf-8')
        os.chmod(fake_id, 0o755)
        out_dir = work / 'root-out'
        env = self.base_env(work)
        env['PATH'] = f"{fake_bin}:{env['PATH']}"
        result = self.run_build('--arch', 'x86_64', '--recipe-dir', str(out_dir), env=env)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('root', result.stderr.lower())
        self.assertFalse(out_dir.exists())

    def test_refuses_recipe_dir_inside_kit(self):
        for target in (ROOT, ROOT / 'nested-recipes'):
            with self.subTest(target=target):
                result = self.run_build('--arch', 'x86_64', '--recipe-dir', str(target))
                self.assertNotEqual(result.returncode, 0)
                self.assertIn('inside the kit', result.stderr)

    def test_refuses_untrusted_ancestor_and_symlink_recipe_dir(self):
        result = self.run_build('--arch', 'x86_64', '--recipe-dir', '/tmp/jvm-toolchain-untrusted-test')
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('unsafe directory permissions', result.stderr)

        work = self.require_trusted_work()
        gw = work / 'gw-parent'
        gw.mkdir(mode=0o700)
        os.chmod(gw, 0o775)
        target = gw / 'out'
        result = self.run_build('--arch', 'x86_64', '--recipe-dir', str(target), env=self.base_env(work))
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('chmod 700', result.stderr)
        self.assertFalse(target.exists())

        real_dir = work / 'real-out'
        real_dir.mkdir(mode=0o700)
        link_dir = work / 'link-out'
        link_dir.symlink_to(real_dir)
        result = self.run_build('--arch', 'x86_64', '--recipe-dir', str(link_dir), env=self.base_env(work))
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('symlink', result.stderr)

    def test_kit_cloned_in_home_uses_tests_as_register_dir(self):
        work = self.require_trusted_work()
        home = work / 'home'
        home.mkdir(mode=0o700)
        kit_copy = home / 'jvm-toolchain'
        (kit_copy / 'recipes').mkdir(parents=True)
        (kit_copy / 'mirrors').mkdir(parents=True)
        (kit_copy / 'tests').mkdir(parents=True)
        shutil.copy2(BUILD_SH, kit_copy / 'build.sh')
        shutil.copy2(JAVA_RECIPE, kit_copy / 'recipes/java21.x86_64.json')
        shutil.copy2(MAVEN_RECIPE, kit_copy / 'recipes/maven3.9.x86_64.json')
        shutil.copy2(MIRROR_PROFILE, kit_copy / 'mirrors/maven-central.json')
        result = self.run_build('--arch', 'x86_64', script=kit_copy / 'build.sh', env=self.base_env(home))
        self.assertEqual(result.returncode, 0, result.stderr)
        expected_cd = f'cd {kit_copy / "tests"} && '
        self.assertEqual(result.stdout.count(expected_cd + 'hull-core --hull-toolchain add'), 2)
        self.assertIn(expected_cd + 'hull-core --hull-mirror add', result.stdout)

    def test_kit_in_home_without_tests_directory_is_refused(self):
        work = self.require_trusted_work()
        home = work / 'home'
        home.mkdir(mode=0o700)
        kit_copy = home / f'{KIT}-v{VERSION}'
        (kit_copy / 'recipes').mkdir(parents=True)
        (kit_copy / 'mirrors').mkdir(parents=True)
        shutil.copy2(BUILD_SH, kit_copy / 'build.sh')
        shutil.copy2(JAVA_RECIPE, kit_copy / 'recipes/java21.x86_64.json')
        shutil.copy2(MAVEN_RECIPE, kit_copy / 'recipes/maven3.9.x86_64.json')
        shutil.copy2(MIRROR_PROFILE, kit_copy / 'mirrors/maven-central.json')
        result = self.run_build('--arch', 'x86_64', script=kit_copy / 'build.sh', env=self.base_env(home))
        self.assertNotEqual(result.returncode, 0)
        self.assertIn(f'the kit has no tests directory ({kit_copy / "tests"}); move the kit into a subdirectory '
                      'such as ~/kits/ and run the build again', result.stderr)
        self.assertEqual(sorted(path.name for path in home.iterdir()), [kit_copy.name])

    def test_custom_mirror_name_default_and_no_register_hint(self):
        work = self.require_trusted_work()
        out_dir = work / 'custom-mirror'
        result = self.run_build(
            '--arch', 'x86_64',
            '--recipe-dir', str(out_dir),
            '--mirror-name', 'corporate-maven',
            '--mirror-default',
            '--no-register-hint',
            env=self.base_env(work),
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        mirror_out = out_dir / 'corporate-maven-mirror-1.json'
        data = json.loads(mirror_out.read_text(encoding='utf-8'))
        self.assertEqual(data['name'], 'corporate-maven')
        self.assertIs(data['default'], True)
        self.assertEqual(data['upstreams'][0]['base_url'], 'https://repo1.maven.org/maven2/')
        self.assertNotIn('--hull-toolchain add', result.stdout)
        self.assertNotIn('--hull-mirror add', result.stdout)

    def test_rejects_invalid_mirror_name_without_writing(self):
        work = self.require_trusted_work()
        out_dir = work / 'bad-mirror'
        for bad in ('BadName', '', '../escape', 'maven central'):
            with self.subTest(bad=bad):
                result = self.run_build('--arch', 'x86_64', '--recipe-dir', str(out_dir),
                                        '--mirror-name', bad, env=self.base_env(work))
                self.assertNotEqual(result.returncode, 0)
                self.assertFalse(out_dir.exists())


class SmokeScriptTests(unittest.TestCase):
    def setUp(self):
        root = trusted_temp_root()
        self.tmp = tempfile.TemporaryDirectory(prefix='jvm-tc-smoke-', dir=str(root) if root is not None else None)
        self.addCleanup(self.tmp.cleanup)
        self.work = Path(self.tmp.name)

    def make_fake_toolchains(self, *, mvn_script=None):
        tc_root = self.work / 'toolchains'
        java_bin = tc_root / 'java21/bin'
        maven_bin = tc_root / 'maven3.9/bin'
        java_bin.mkdir(parents=True)
        maven_bin.mkdir(parents=True)

        fake_java = java_bin / 'java'
        fake_java.write_text(
            '#!/bin/sh\n'
            'if [ "$1" = "-version" ]; then echo \'openjdk version "21.0.13.1" 2026-10-20\' >&2; exit 0; fi\n'
            'if [ "$1" = "-cp" ] && [ "$3" = "Smoke" ]; then echo jvm-smoke-ok; exit 0; fi\n'
            'exit 1\n',
            encoding='utf-8',
        )
        os.chmod(fake_java, 0o755)

        fake_javac = java_bin / 'javac'
        fake_javac.write_text(
            '#!/bin/sh\n'
            'if [ "$1" = "-version" ]; then echo "javac 21.0.13.1"; exit 0; fi\n'
            '[ -f "$1" ] && exit 0\n'
            'exit 1\n',
            encoding='utf-8',
        )
        os.chmod(fake_javac, 0o755)

        fake_mvn = maven_bin / 'mvn'
        fake_mvn.write_text(
            mvn_script or (
                '#!/bin/sh\n'
                'if [ "$1" = "-v" ]; then\n'
                '  echo "Apache Maven 3.9.16"\n'
                '  exit 0\n'
                'fi\n'
                'exit 1\n'
            ),
            encoding='utf-8',
        )
        os.chmod(fake_mvn, 0o755)

        (tc_root / 'java21/env.sh').write_text(
            f"export JAVA_HOME='{tc_root / 'java21'}'\n"
            f"export PATH='{java_bin}':\"$PATH\"\n",
            encoding='utf-8',
        )
        (tc_root / 'maven3.9/env.sh').write_text(
            f". '{tc_root / 'java21/env.sh'}'\n"
            f"export MAVEN_HOME='{tc_root / 'maven3.9'}'\n"
            "export MAVEN_OPTS='-Dmaven.repo.local=/hull-cache/maven/repository -Djava.io.tmpdir=/hull-scratch'\n"
            f"export PATH='{maven_bin}':\"$PATH\"\n",
            encoding='utf-8',
        )
        return tc_root

    def test_smoke_jvm_reports_missing_toolchains_with_no_leftovers(self):
        workspace = self.work / 'ws-missing'
        workspace.mkdir()
        env = {**SESSION, 'HULL_TOOLCHAINS_MOUNT': str(self.work / 'missing')}
        result = subprocess.run(['bash', str(ROOT / 'tests/smoke-jvm.sh')], cwd=str(workspace),
                                env=env, capture_output=True, text=True, timeout=30)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('java21', result.stderr)
        self.assertIn('README.md', result.stderr)
        self.assertEqual(list(workspace.iterdir()), [])

    def test_smoke_jvm_passes_with_fake_toolchains_and_cleans_up(self):
        tc_root = self.make_fake_toolchains()
        workspace = self.work / 'ws-ok'
        workspace.mkdir()
        env = {**SESSION, 'HULL_TOOLCHAINS_MOUNT': str(tc_root)}
        result = subprocess.run(['bash', str(ROOT / 'tests/smoke-jvm.sh')], cwd=str(workspace),
                                env=env, capture_output=True, text=True, timeout=30)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('JVM offline smoke test passed (java21 21.0.13.1, maven3.9 3.9.16).', result.stdout)
        self.assertEqual(list(workspace.iterdir()), [])

    def test_smoke_jvm_fails_when_maven_cannot_load_its_native_library(self):
        tc_root = self.make_fake_toolchains(mvn_script=(
            '#!/bin/sh\n'
            'if [ "$1" = "-v" ]; then\n'
            '  echo "Failed to load native library:jansi-2.4.3-x-libjansi.so. The native library file at /tmp/x is not executable"\n'
            '  echo "Apache Maven 3.9.16"\n'
            '  exit 0\n'
            'fi\n'
            'exit 1\n'
        ))
        workspace = self.work / 'ws-jansi'
        workspace.mkdir()
        env = {**SESSION, 'HULL_TOOLCHAINS_MOUNT': str(tc_root)}
        result = subprocess.run(['bash', str(ROOT / 'tests/smoke-jvm.sh')], cwd=str(workspace),
                                env=env, capture_output=True, text=True, timeout=30)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('native console library', result.stderr)
        self.assertEqual(list(workspace.iterdir()), [])

    def test_smoke_tests_require_hull_cache_and_scratch(self):
        tc_root = self.make_fake_toolchains()
        workspace = self.work / 'ws-guard'
        workspace.mkdir()
        for script in ('tests/smoke-jvm.sh', 'tests/smoke-maven-mirror.sh'):
            for missing in ('HULL_CACHE_DIR', 'HULL_SCRATCH_DIR'):
                with self.subTest(script=script, missing=missing):
                    env = {**SESSION, 'HULL_TOOLCHAINS_MOUNT': str(tc_root)}
                    del env[missing]
                    result = subprocess.run(['bash', str(ROOT / script)], cwd=str(workspace),
                                            env=env, capture_output=True, text=True, timeout=30)
                    self.assertNotEqual(result.returncode, 0)
                    self.assertIn('HULL_CACHE_DIR=/hull-cache and HULL_SCRATCH_DIR=/hull-scratch', result.stderr)
                    self.assertIn('README prerequisites', result.stderr)
                    self.assertEqual(list(workspace.iterdir()), [])

    def test_smoke_maven_mirror_checks_settings_and_cleans_up(self):
        tc_root = self.make_fake_toolchains(mvn_script=(
            '#!/bin/sh\n'
            '[ -f pom.xml ] && grep -q "hamcrest-core" pom.xml && exit 0\n'
            'exit 1\n'
        ))
        workspace = self.work / 'ws-mirror'
        workspace.mkdir()
        settings = self.work / 'maven-settings.xml'
        settings.write_text(
            '<?xml version="1.0" encoding="UTF-8"?>\n'
            '<settings><mirrors><mirror>'
            '<id>hull-dependency-mirror</id>'
            '<mirrorOf>*</mirrorOf>'
            '<url>http://127.0.0.1:18081/mirror/maven-central/central/</url>'
            '</mirror></mirrors></settings>\n',
            encoding='utf-8',
        )
        base = {
            **SESSION,
            'HULL_TOOLCHAINS_MOUNT': str(tc_root),
            'HULL_MAVEN_SETTINGS': str(settings),
        }

        no_args = subprocess.run(['bash', str(ROOT / 'tests/smoke-maven-mirror.sh')], cwd=str(workspace),
                                 env=base, capture_output=True, text=True, timeout=30)
        self.assertNotEqual(no_args.returncode, 0)
        self.assertIn('MAVEN_ARGS', no_args.stderr)

        bad_coord = subprocess.run(
            ['bash', str(ROOT / 'tests/smoke-maven-mirror.sh'), 'invalid-coord'], cwd=str(workspace),
            env={**base, 'MAVEN_ARGS': f'--settings {settings}'}, capture_output=True, text=True, timeout=30,
        )
        self.assertNotEqual(bad_coord.returncode, 0)
        self.assertIn('groupId:artifactId:version', bad_coord.stderr)

        ok = subprocess.run(
            ['bash', str(ROOT / 'tests/smoke-maven-mirror.sh')], cwd=str(workspace),
            env={**base, 'MAVEN_ARGS': f'--settings {settings}'}, capture_output=True, text=True, timeout=30,
        )
        self.assertEqual(ok.returncode, 0, ok.stderr)
        self.assertIn('Maven mirror smoke test passed (org.hamcrest:hamcrest-core:1.3).', ok.stdout)
        self.assertEqual(list(workspace.iterdir()), [])


class ReadmeTests(unittest.TestCase):
    def test_readme_covers_platforms_ordering_mirror_and_smoke_tests(self):
        text = (ROOT / 'README.md').read_text(encoding='utf-8')
        for expected in (
            'Linux and WSL2',
            'Windows (Podman Machine)',
            'macOS (Apple Silicon Podman Machine)',
            'recipes/java21.x86_64.json',
            'recipes/maven3.9.x86_64.json',
            'recipes/java21.aarch64.json',
            'recipes/maven3.9.aarch64.json',
            'd0f10a14974ebf2f1902a4d1930a30e88f852a41766fbe8468e18b4b4f346dec',
            '71a6832f657180ea206901ffc548c0e73a257cb09b4912619177586d0268d59c',
            'aarch64',
            './build.sh',
            '.\\build.ps1',
            '--hull-toolchain add',
            '--hull-toolchain remove maven3.9',
            '--hull-toolchain remove java21',
            '--hull-mirror add',
            '--hull-mirror verify maven-central',
            'jansi',
            'MAVEN_ARGS',
            'tests/smoke-jvm.sh',
            'tests/smoke-maven-mirror.sh',
            'tests\\build_ps1_tests.ps1',
        ):
            with self.subTest(expected=expected):
                self.assertIn(expected, text)
        self.assertLess(text.index('--hull-toolchain remove maven3.9'),
                        text.index('--hull-toolchain remove java21'))
        self.assertNotIn('hull-ref-', text)
        self.assertNotIn('cd ~ &&', text)
        self.assertNotIn('cd "$HOME" &&', text)


    def test_readme_describes_libraries_and_podman_machine_recreation(self):
        text = (ROOT / 'README.md').read_text(encoding='utf-8')

        def section(heading):
            start = text.index(heading + '\n')
            match = re.search(r'^(?:##|###) ', text[start + len(heading) + 1:], re.M)
            end = start + len(heading) + 1 + match.start() if match else len(text)
            return text[start:end]

        operators = section('## Operators')
        windows = section('### Windows (Podman Machine)')
        macos = section('### macOS (Apple Silicon Podman Machine)')
        for expected in (
            '~/.local/share/hull-toolchains',
            '~/.local/share/hull-mirrors',
            'standalone WSL2',
            '%USERPROFILE%\\.config\\hull\\shared\\',
            '~/.config/hull/shared/',
        ):
            with self.subTest(section='Operators', expected=expected):
                self.assertIn(expected, operators)
        for expected in (
            '%USERPROFILE%\\.config\\hull\\shared\\mirrors\\',
            '%USERPROFILE%\\.config\\hull\\shared\\toolchains\\',
            'hull-core --hull-toolchain restore',
            'podman machine stop hull',
            'podman machine set hull --import-native-ca',
            'podman machine start hull',
        ):
            with self.subTest(section='Windows', expected=expected):
                self.assertIn(expected, windows)
        for expected in (
            '~/.config/hull/shared/mirrors/',
            '~/.config/hull/shared/toolchains/',
            'hull-core --hull-toolchain restore',
        ):
            with self.subTest(section='macOS', expected=expected):
                self.assertIn(expected, macos)
        with self.subTest(section='README'):
            self.assertNotIn('its toolchain and mirror libraries are removed', text)
            self.assertNotRegex(text, r'podman machine (?:stop|start|set)(?! hull\b)')

    def test_readme_names_the_minimum_hull_in_every_platform_section(self):
        text = (ROOT / 'README.md').read_text(encoding='utf-8')
        for title in ('### Linux and WSL2', '### Windows (Podman Machine)',
                      '### macOS (Apple Silicon Podman Machine)'):
            start = text.index(title + '\n')
            match = re.search(r'^(?:##|###) ', text[start + len(title) + 1:], re.M)
            end = start + len(title) + 1 + match.start() if match else len(text)
            section = text[start:end]
            for expected in ('**a Hull release at `v1.2.0` or later**',
                             'HULL_CACHE_DIR=/hull-cache',
                             'HULL_SCRATCH_DIR=/hull-scratch',
                             'echo "$HULL_CACHE_DIR $HULL_SCRATCH_DIR"'):
                with self.subTest(section=title, expected=expected):
                    self.assertIn(expected, section)

    def test_readme_installs_the_release_of_version(self):
        text = (ROOT / 'README.md').read_text(encoding='utf-8')
        operator, heading, maintainers = text.partition(MAINTAINERS)
        self.assertTrue(heading, 'missing maintainer section')
        for repo_only in ('git clone', 'git pull', 'tests/', 'tests\\', 'unittest', 'this checkout'):
            with self.subTest(repo_only=repo_only):
                self.assertNotIn(repo_only, operator)
        self.assertIn(f'git clone https://github.com/yarilc/{KIT}.git', maintainers)
        self.assertIn('git pull', maintainers)
        download = f'https://github.com/yarilc/{KIT}/releases/download/v{VERSION}/'
        attestation = f'--signer-workflow yarilc/{KIT}/.github/workflows/release.yml'
        sections = {
            '### Linux and WSL2': (f'{download}{KIT}-v{VERSION}.tar.gz', f"grep ' {KIT}-v{VERSION}.tar.gz$' SHA256SUMS | sha256sum -c -",
                                   f'tar -xzf {KIT}-v{VERSION}.tar.gz', f'cd ~/kits/{KIT}-v{VERSION}'),
            '### Windows (Podman Machine)': (f'{download}{KIT}-v{VERSION}.zip', 'Get-FileHash', 'Unblock-File',
                                             f'Expand-Archive -LiteralPath {KIT}-v{VERSION}.zip -DestinationPath C:\\Kits',
                                             f'Set-Location -LiteralPath C:\\Kits\\{KIT}-v{VERSION}'),
            '### macOS (Apple Silicon Podman Machine)': (f'{download}{KIT}-v{VERSION}.tar.gz',
                                                         f"grep ' {KIT}-v{VERSION}.tar.gz$' SHA256SUMS | shasum -a 256 -c -",
                                                         f'cd ~/kits/{KIT}-v{VERSION}'),
        }
        headings = list(sections)
        for index, title in enumerate(headings):
            start = operator.index(title + '\n')
            end = operator.index('\n## ', start)
            if index + 1 < len(headings):
                end = min(end, operator.index(headings[index + 1] + '\n'))
            section = operator[start:end]
            for expected in ('#### Install from a release', f'{download}SHA256SUMS', 'gh attestation verify',
                             attestation, *sections[title]):
                with self.subTest(section=title, expected=expected):
                    self.assertIn(expected, section)
        for expected in (f'cd /home/me/kits/{KIT}-v{VERSION} && hull-core --hull-toolchain add',
                         f"Set-Location -LiteralPath 'C:\\Kits\\{KIT}-v{VERSION}'",
                         'does not prove where the archive came from', '## Upgrading and rolling back',
                         'hull-core --hull-toolchain verify java21', 'hull-core --hull-toolchain verify maven3.9'):
            with self.subTest(expected=expected):
                self.assertIn(expected, operator)


if __name__ == '__main__':
    unittest.main()
