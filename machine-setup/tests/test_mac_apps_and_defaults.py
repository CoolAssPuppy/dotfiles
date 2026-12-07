"""Run the app installer and the macOS defaults script against fake system tools.

Only tools this repo does not control are faked: curl, hdiutil, defaults,
dockutil, pmset, sudo and killall. Each fake records its arguments so the test
can check what the real script would have done to the Mac.
"""
import os
import pathlib
import subprocess
import tempfile
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[1]

FEED = '''<rss><channel>
<item><enclosure url="https://example.test/app/App-2.9.0.dmg"/></item>
<item><enclosure url="https://example.test/app/App-2.10.0.dmg"/></item>
</channel></rss>'''

SPARKLE_APP_NAMES = ['Rex', 'Link Opener', 'Mail Notifier', 'MeetingNotifier']


def make_tool(directory, name, body):
    path = directory / name
    path.write_text('#!/bin/bash\n' + body + '\n')
    path.chmod(0o755)


def run_script(name, env):
    return subprocess.run(['bash', str(ROOT / name)], env=env, capture_output=True, text=True)


class SparkleApps(unittest.TestCase):
    def run_sparkle(self, team='955GSY56UT', gatekeeper_accepts=True, signature_intact=True):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        root = pathlib.Path(directory.name)
        bin_dir, apps = root / 'bin', root / 'Applications'
        bin_dir.mkdir()
        (apps / 'Rex.app').mkdir(parents=True)
        log = root / 'downloads.log'
        (root / 'feed.xml').write_text(FEED)
        make_tool(bin_dir, 'curl', f'''
out=""; url=""
while [ $# -gt 0 ]; do case "$1" in -o) out="$2"; shift 2 ;; -*) shift ;; *) url="$1"; shift ;; esac; done
if [ -n "$out" ]; then echo "$url" >> "{log}"; echo dmg > "$out"; else cat "{root / 'feed.xml'}"; fi''')
        app_dirs = ' '.join(f'"$mnt/{n}.app"' for n in SPARKLE_APP_NAMES)
        make_tool(bin_dir, 'hdiutil', f'''
if [ "$1" = attach ]; then
  while [ $# -gt 0 ]; do [ "$1" = -mountpoint ] && mnt="$2"; shift; done
  mkdir -p {app_dirs}
fi''')
        verify = 'exit 0' if signature_intact else 'echo "invalid signature" >&2; exit 1'
        make_tool(bin_dir, 'codesign', f'if [ "$1" = -dv ]; then echo "TeamIdentifier={team}" >&2; else {verify}; fi')
        make_tool(bin_dir, 'spctl', 'exit 0' if gatekeeper_accepts else 'echo rejected >&2; exit 3')
        env = {**os.environ, 'PATH': f'{bin_dir}:/usr/bin:/bin:/usr/sbin:/sbin', 'APPS_DIR': str(apps)}
        result = run_script('sparkle-apps.sh', env)
        downloads = log.read_text().splitlines() if log.exists() else []
        return result, apps, downloads

    def test_installs_missing_apps_from_newest_dmg_and_skips_present_ones(self):
        result, apps, downloads = self.run_sparkle()

        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        for name in SPARKLE_APP_NAMES:
            self.assertTrue((apps / f'{name}.app').is_dir(), name)
        self.assertEqual(len(downloads), 3, 'Rex was present and must not be downloaded')
        self.assertTrue(all(url.endswith('App-2.10.0.dmg') for url in downloads), downloads)

    def test_refuses_app_signed_by_another_developer(self):
        result, apps, _ = self.run_sparkle(team='EVIL123456')

        self.assertNotEqual(result.returncode, 0)
        self.assertFalse((apps / 'Link Opener.app').exists())
        self.assertIn('EVIL123456', result.stdout + result.stderr)

    def test_refuses_app_with_a_broken_signature(self):
        result, apps, _ = self.run_sparkle(signature_intact=False)

        self.assertNotEqual(result.returncode, 0)
        self.assertFalse((apps / 'Link Opener.app').exists())

    def test_refuses_app_that_gatekeeper_rejects(self):
        result, apps, _ = self.run_sparkle(gatekeeper_accepts=False)

        self.assertNotEqual(result.returncode, 0)
        self.assertFalse((apps / 'Link Opener.app').exists())


class MacosDefaults(unittest.TestCase):
    def run_defaults(self, has_battery=True, chrome_is_default=False):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        root = pathlib.Path(directory.name)
        bin_dir, apps, home = root / 'bin', root / 'Applications', root / 'home'
        bin_dir.mkdir()
        (home / 'My Drive').mkdir(parents=True)
        for name in ['Google Chrome', 'Claude', 'Rex', 'Notion', 'Pure Paste', 'Tailscale']:
            (apps / f'{name}.app').mkdir(parents=True)
        calls = root / 'calls.log'
        record = f'echo "$(basename "$0") $*" >> "{calls}"'
        for tool in ['dockutil', 'killall', 'open']:
            make_tool(bin_dir, tool, record)
        handlers = ('echo "LSHandlerRoleAll = \\"com.google.chrome\\";"; echo "LSHandlerURLScheme = https;"'
                    if chrome_is_default else 'exit 1')
        make_tool(bin_dir, 'defaults', f'if [ "$1" = read ]; then {handlers}; else {record}; fi')
        # Tailscale is already a login item; the others are not.
        make_tool(bin_dir, 'osascript', f'''case "$*" in
  *"get the path of every login item"*) echo "{apps}/Tailscale.app, missing value" ;;
  *"get the name of every login item"*) echo "Tailscale, Pure Paste" ;;
  *) {record} ;;
esac''')
        battery = "echo ' -InternalBattery-0 (id=1) 100%; charged'" if has_battery else 'echo "Now drawing from AC Power"'
        make_tool(bin_dir, 'pmset', f'if [ "$1 $2" = "-g batt" ]; then {battery}; else {record}; fi')
        make_tool(bin_dir, 'sudo', 'if [ "$1" = -v ]; then exit 0; fi; "$@"')
        env = {**os.environ, 'PATH': f'{bin_dir}:/usr/bin:/bin:/usr/sbin:/sbin',
               'APPS_DIR': str(apps), 'HOME': str(home)}

        result = run_script('macos-defaults.sh', env)

        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        return result.stdout, calls.read_text().splitlines()

    def test_dock_lists_present_apps_in_order_and_reports_missing_ones(self):
        stdout, calls = self.run_defaults(has_battery=True)
        added = [c.split('--add ', 1)[1].split(' --')[0] for c in calls if c.startswith('dockutil --add')]
        names = [pathlib.Path(p).name for p in added]
        self.assertEqual(names, ['Messages.app', 'Music.app', 'Google Chrome.app', 'Claude.app', 'Rex.app', 'Notion.app', 'Downloads'])
        self.assertIn('dockutil --remove all --no-restart', calls)
        self.assertIn('WhatsApp', stdout)
        self.assertIn('defaults write com.apple.dock autohide -bool true', calls)

    def test_finder_new_window_opens_google_drive_when_it_exists(self):
        _, calls = self.run_defaults(has_battery=True)
        self.assertTrue(any('NewWindowTargetPath -string file://' in c and 'My%20Drive' in c for c in calls), calls)

    def test_battery_power_settings_apply_only_on_a_laptop(self):
        _, laptop = self.run_defaults(has_battery=True)
        _, desktop = self.run_defaults(has_battery=False)
        self.assertIn('pmset -c sleep 0 displaysleep 5 womp 1', laptop)
        self.assertIn('pmset -b displaysleep 3', laptop)
        self.assertIn('pmset -c sleep 0 displaysleep 5 womp 1', desktop)
        self.assertFalse(any(c.startswith('pmset -b') for c in desktop))

    def test_login_items_added_for_installed_apps_not_already_listed(self):
        _, calls = self.run_defaults()
        added = [c for c in calls if c.startswith('osascript') and 'make login item' in c]
        # Pure Paste is listed by name with no path, so only Claude is added.
        self.assertEqual(len(added), 1, added)
        self.assertIn('Claude.app', added[0])

    def test_chrome_made_default_browser_only_when_it_is_not_already(self):
        _, calls = self.run_defaults(chrome_is_default=False)
        self.assertIn('open -a Google Chrome --args --make-default-browser', calls)
        _, calls = self.run_defaults(chrome_is_default=True)
        self.assertFalse(any(c.startswith('open ') for c in calls))

    def test_region_trackpad_spaces_screensaver_fn_key_and_clock(self):
        _, calls = self.run_defaults()
        for expected in [
            'defaults write NSGlobalDomain AppleLocale -string en_US',
            'defaults write NSGlobalDomain AppleMeasurementUnits -string Centimeters',
            'defaults write NSGlobalDomain AppleMetricUnits -bool true',
            'defaults write NSGlobalDomain AppleTemperatureUnit -string Celsius',
            'defaults write NSGlobalDomain com.apple.trackpad.forceClick -bool false',
            'defaults write NSGlobalDomain AppleSpacesSwitchOnActivate -bool false',
            'defaults -currentHost write com.apple.screensaver idleTime -int 120',
            'defaults write com.apple.HIToolbox AppleFnUsageType -int 3',
            'defaults write com.apple.menuextra.clock ShowDayOfWeek -bool true',
        ]:
            self.assertIn(expected, calls)


if __name__ == '__main__':
    unittest.main()
