"""The bootstrap must preserve an installed app used for remote access."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]


class ExistingApps(unittest.TestCase):
    def test_manually_installed_app_is_not_reinstalled(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            for name in ['brew-sync.sh', 'lib.sh']:
                shutil.copyfile(ROOT / name, root / name)
            (root / 'Brewfile').write_text('tap "vendor/tools"\ncask "existing-app"\n')
            brew = root / 'brew'
            brew.write_text('''#!/bin/bash
case "$*" in
  update) exit 0 ;;
  "trust --help") exit 1 ;;
  "tap vendor/tools") exit 0 ;;
  "list --formula -1"|"list --cask -1"|"outdated --quiet") exit 0 ;;
  "info --json=v2 --cask existing-app")
    echo '{"casks":[{"artifacts":[{"app":["Utilities"]}]}]}' ;;
  *) echo "Unexpected brew command: $*" >&2; exit 99 ;;
esac
''')
            brew.chmod(0o755)
            env = {**os.environ, 'PATH': str(root) + ':/usr/bin:/bin:/usr/sbin:/sbin'}
            result = subprocess.run(['bash', str(root / 'brew-sync.sh')], env=env, capture_output=True, text=True)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertIn('Preserve existing existing-app', result.stdout)


    def test_installed_cask_is_recognized_by_its_short_name(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            for name in ['brew-sync.sh', 'lib.sh']:
                shutil.copyfile(ROOT / name, root / name)
            (root / 'Brewfile').write_text('cask "vendor/tools/installed-tool"\n')
            brew = root / 'brew'
            brew.write_text('''#!/bin/bash
case "$*" in
  update) exit 0 ;;
  "list --cask -1") echo installed-tool ;;
  "list --formula -1"|"outdated --quiet") exit 0 ;;
  *) echo "Unexpected brew command: $*" >&2; exit 99 ;;
esac
''')
            brew.chmod(0o755)
            env = {**os.environ, 'PATH': str(root) + ':/usr/bin:/bin:/usr/sbin:/sbin'}
            result = subprocess.run(['bash', str(root / 'brew-sync.sh')], env=env, capture_output=True, text=True)
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            self.assertIn('already installed and current', result.stdout)


    def test_failed_tap_package_and_sudo_are_reported_and_the_rest_installs(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            for name in ['brew-sync.sh', 'lib.sh']:
                shutil.copyfile(ROOT / name, root / name)
            (root / 'Brewfile').write_text(
                'tap "stripe/stripe-cli"\n'
                'brew "git-lfs"\n'
                'brew "stripe/stripe-cli/stripe"\n'
                'brew "gh"\n'
                'cask "some-app"\n'
            )
            calls = root / 'calls.log'
            brew = root / 'brew'
            brew.write_text(f'''#!/bin/bash
echo "$*" >> "{calls}"
case "$*" in
  update) echo "proxy blocked" >&2; exit 1 ;;
  "trust --help") exit 1 ;;
  "tap stripe/stripe-cli") echo "tap blocked" >&2; exit 1 ;;
  "list --formula -1"|"list --cask -1"|"outdated --quiet") exit 0 ;;
  "info --json=v2 --cask some-app") echo '{{"casks":[{{"artifacts":[]}}]}}' ;;
  "install --formula git-lfs") echo "certificate rejected" >&2; exit 1 ;;
  "install --formula stripe/stripe-cli/stripe") echo "no such tap" >&2; exit 1 ;;
  "install --formula gh"|"install --cask some-app") exit 0 ;;
  *) echo "Unexpected brew command: $*" >&2; exit 99 ;;
esac
''')
            brew.chmod(0o755)
            sudo = root / 'sudo'
            sudo.write_text('#!/bin/bash\necho "not in sudoers" >&2; exit 1\n')
            sudo.chmod(0o755)
            env = {**os.environ, 'PATH': str(root) + ':/usr/bin:/bin:/usr/sbin:/sbin'}
            result = subprocess.run(['bash', str(root / 'brew-sync.sh')], env=env, capture_output=True, text=True)
            output = result.stdout + result.stderr

            attempted = calls.read_text().splitlines()
            self.assertIn('install --formula gh', attempted, output)
            self.assertIn('install --cask some-app', attempted, output)
            self.assertNotEqual(result.returncode, 0, 'a run with failures must not report success')
            summary = output[output.index('did not complete'):]
            for label in ['Homebrew metadata', 'Tap stripe/stripe-cli', 'Install git-lfs', 'Install stripe']:
                self.assertIn(label, summary)
            self.assertNotIn('Install gh', summary)
            self.assertIn('certificate rejected', output)


if __name__ == '__main__':
    unittest.main()
