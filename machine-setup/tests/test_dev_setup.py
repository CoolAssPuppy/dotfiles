"""Check the fresh-Mac setup contract without installing tools or touching projects."""
import os
import shutil
import tempfile
import pathlib
import subprocess
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[1]


class SetupContract(unittest.TestCase):
    def test_project_plan_contains_all_apps_and_release_tool(self):
        result = subprocess.run(['bash', str(ROOT / 'prepare-projects.sh'), '--plan'], capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stderr)
        for repo in ['futurenerds', 'tripmaster', 'mail-notifier', 'meeting-notifier', 'ship']:
            self.assertIn('CoolAssPuppy/' + repo, result.stdout)
        self.assertIn('No repositories or services changed', result.stdout)

    def test_mobile_plan_does_not_accept_licenses_or_start_devices(self):
        result = subprocess.run(['bash', str(ROOT / 'setup-mobile.sh'), '--plan'], capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('platforms;android-37', result.stdout)
        self.assertIn('platforms;android-36', result.stdout)
        self.assertIn('interactive', result.stdout)

    def test_mobile_setup_creates_device_using_installed_sdk_tools(self):
        with tempfile.TemporaryDirectory() as directory:
            root = pathlib.Path(directory)
            binaries = root / 'bin'
            binaries.mkdir()
            commands = {
                'xcodebuild': 'exit 0',
                'brew': 'echo /unused/java',
                'xcrun': 'echo "iOS 27 com.apple.CoreSimulator"',
                'avdmanager': 'echo "wrong SDK root" >&2; exit 1',
                'sdkmanager': """case "$*" in
  *'cmdline-tools;latest'*)
    mkdir -p "$ANDROID_HOME/cmdline-tools/latest/bin"
    cat > "$ANDROID_HOME/cmdline-tools/latest/bin/avdmanager" <<'AVD'
#!/bin/bash
case "$1" in
  list) exit 0 ;;
  create)
    echo "$*" >> "$ANDROID_HOME/created.log"
    while [ $# -gt 0 ]; do [ "$1" = --name ] && name="$2"; shift; done
    mkdir -p "$ANDROID_AVD_HOME/$name.avd"
    printf 'hw.ramSize=1536\nhw.keyboard=no\n' > "$ANDROID_AVD_HOME/$name.avd/config.ini" ;;
esac
AVD
    chmod +x "$ANDROID_HOME/cmdline-tools/latest/bin/avdmanager" ;;
esac""",
            }
            for name, body in commands.items():
                command = binaries / name
                command.write_text('#!/bin/bash\n' + body + '\n')
                command.chmod(0o755)
            environment = dict(os.environ, PATH=str(binaries) + ':/usr/bin:/bin',
                               ANDROID_HOME=str(root / 'sdk'), ANDROID_AVD_HOME=str(root / 'avd'))
            result = subprocess.run(['bash', str(ROOT / 'setup-mobile.sh')],
                                    env=environment, capture_output=True, text=True)
            self.assertEqual(result.returncode, 0, result.stderr)
            created = (root / 'sdk/created.log').read_text()
            for avd in ['Pixel_9_Pro_XL', 'Recto_Pixel', 'Medium_Phone_API_36.1']:
                self.assertIn('--name ' + avd + ' ', created)
            self.assertIn('android-36.1;google_apis_playstore;arm64-v8a', created)
            recto = (root / 'avd/Recto_Pixel.avd/config.ini').read_text().splitlines()
            self.assertEqual([l for l in recto if l.startswith('hw.ramSize=')], ['hw.ramSize=3072'])
            self.assertIn('disk.dataPartition.size=16G', recto)
            self.assertIn('hw.keyboard=yes', recto)
            self.assertNotIn('hw.keyboard=no', recto)

    def test_update_lists_packages_that_failed_in_brew_sync_once_at_the_end(self):
        with tempfile.TemporaryDirectory() as directory:
            root = pathlib.Path(directory)
            for name in ['dev-update.sh', 'brew-sync.sh', 'lib.sh']:
                shutil.copy2(ROOT / name, root / name)
            (root / 'Brewfile').write_text('brew "git-lfs"\nbrew "gh"\n')
            brew = root / 'brew'
            brew.write_text('''#!/bin/bash
case "$*" in
  "install --formula git-lfs") echo "certificate rejected" >&2; exit 1 ;;
  *) exit 0 ;;
esac
''')
            brew.chmod(0o755)
            env = dict(os.environ, PATH=str(root) + ':/usr/bin:/bin:/usr/sbin:/sbin', BRAIN=str(root / 'no-brain'))
            result = subprocess.run(['bash', str(root / 'dev-update.sh')], env=env, capture_output=True, text=True)
            output = result.stdout + result.stderr

            self.assertNotEqual(result.returncode, 0)
            self.assertIn('Homebrew cleanup', output, 'the run must continue past the failed package')
            self.assertEqual(output.count('did not complete'), 1, output)
            summary = output[output.index('did not complete'):]
            self.assertIn('Install git-lfs', summary)
            self.assertNotIn('Install gh', summary)

    def test_unknown_setup_option_fails_without_installing(self):
        for name in ['prepare-projects.sh', 'setup-mobile.sh']:
            result = subprocess.run(['bash', str(ROOT / name), '--unknown'], capture_output=True, text=True)
            self.assertNotEqual(result.returncode, 0)


if __name__ == '__main__':
    unittest.main()
