import os
import plistlib
import pty
import select
import shutil
import subprocess
import tempfile
import termios
import time
import unittest
from pathlib import Path


REPO = Path(__file__).resolve().parents[1]


class SetupTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory(prefix="mac-setup-test-")
        self.addCleanup(temporary.cleanup)
        root = Path(temporary.name).resolve()
        self.home = root / "home with spaces"
        self.checkout = self.home / ".config-files"
        self.checkout.mkdir(parents=True)
        self.log = root / "calls"
        self.log.touch()
        tools = root / "tools"
        self.bin = tools / "bin"
        self.bin.mkdir(parents=True)
        self.gpg_home = self.home / "GnuPG"
        self.finder_prefs = root / "fixture Finder.plist"
        self.dock_prefs = root / "fixture Dock.plist"
        self.menubar_store = (
            self.home / "Library/Group Containers/com.apple.MenuBar/Library/Preferences/com.apple.MenuBar.plist"
        )
        self.menubar_store.parent.mkdir(parents=True)
        self.menubar_store.touch()
        self.menubar_prefs = root / "fixture Menu Bar.plist"
        self.menubar_prefs.write_bytes(plistlib.dumps({"TrailingItemPreferredPositions": {}}))
        self.env = {
            "HOME": str(self.home),
            "GNUPGHOME": str(self.gpg_home),
            "PATH": f"{self.bin}:/usr/bin:/bin",
            "GIT_CONFIG_NOSYSTEM": "1",
            "FIXTURE_LOG": str(self.log),
            "FIXTURE_PREFIX": str(tools),
            "FIXTURE_FINDER_PREFS": str(self.finder_prefs),
            "FIXTURE_DOCK_PREFS": str(self.dock_prefs),
            "FIXTURE_MENUBAR_PREFS": str(self.menubar_prefs),
        }

        for path in (
            "scripts", "work/menubar", "private/menubar", "raycast/shared-scripts",
            "private/raycast/scripts", "work/raycast/scripts",
        ):
            shutil.copytree(REPO / path, self.checkout / path, symlinks=True)
        for profile in ("work", "private"):
            for name in ("Brewfile", "Brewfile.optional", "Brewfile.app-store", "dock-apps.txt"):
                path = Path(profile) / name
                shutil.copyfile(REPO / path, self.checkout / path)
            (self.checkout / profile / "dock-apps.txt").write_text(f"~/Apps/{profile}.app\n")
            (self.home / "Apps" / f"{profile}.app").mkdir(parents=True)
        for path in (
            ".vimrc", ".p10k.zsh", ".zshrc", ".hushlogin", "karabiner/karabiner.json",
        ):
            target = self.checkout / path
            target.parent.mkdir(parents=True, exist_ok=True)
            target.touch()
        zed_settings = self.checkout / "zed/settings.json"
        zed_settings.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(REPO / "zed/settings.json", zed_settings)
        for path in ("git/.gitconfig", "work/git/.gitconfig", "private/git/.gitconfig"):
            target = self.checkout / path
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(REPO / path, target)
        subprocess.run(
            ["/usr/bin/git", "init", "-q", str(self.checkout)],
            env=self.env, check=True,
        )

        self.stub("uname", 'case "$1" in -s) echo Darwin;; -m) echo arm64;; *) exit 99;; esac')
        self.stub("sw_vers", 'echo 27.2')
        self.stub("xcode-select", 'test "$*" = -p')
        self.stub("xcrun", 'test "$*" = "--no-cache --find clang"')
        self.stub("curl", 'echo "unexpected network request" >> "$FIXTURE_LOG"; exit 99')
        self.stub("git", '''
case "$1:$2" in
    "-C:$HOME/.config-files") exec /usr/bin/git "$@" ;;
    clone:https://github.com/NvChad/starter)
        mkdir "$3"; echo nvchad >> "$FIXTURE_LOG" ;;
    *) exit 99 ;;
esac
''')
        self.stub("brew", '''
case "$1" in
    --prefix) printf '%s\\n' "$FIXTURE_PREFIX" ;;
    bundle)
        test "$#:$2:$3:$4:$5" = '6:install:--verbose:--no-upgrade:--file'
        test "$HOMEBREW_NO_INSTALL_CLEANUP" = 1
        test -f "$6"
        printf 'bundle:%s\\n' "$6" >> "$FIXTURE_LOG"
        case "$6" in
            */Brewfile) status=$BUNDLE_STATUS ;;
            */Brewfile.optional) status=$OPTIONAL_STATUS ;;
            */Brewfile.app-store) status=$APP_STORE_STATUS ;;
            *) exit 99 ;;
        esac
        if [[ "$status" != 0 ]]; then
            exit "$status"
        fi
        # Model the Karabiner service starting during the core install.
        if [[ "$6" == */Brewfile && ! -e "$HOME/.config/karabiner" ]]; then
            mkdir -p "$HOME/.config/karabiner"
            printf '{}\\n' > "$HOME/.config/karabiner/karabiner.json"
        fi ;;
    *) exit 99 ;;
esac
''')
        self.stub("gpgconf", '''
case "$*" in
    '--list-dirs homedir') printf '%s\\n' "$GNUPGHOME" ;;
    '--reload gpg-agent') echo gpg-reload >> "$FIXTURE_LOG" ;;
    *) exit 99 ;;
esac
''')
        self.stub("pinentry-mac", "exit 99")
        self.stub("defaults", '''
if [[ "$2" == com.apple.finder ]]; then
    exec /usr/bin/defaults "$1" "${FIXTURE_FINDER_PREFS%.plist}" "${@:3}"
fi
if [[ "$2" == "$HOME/Library/Group Containers/com.apple.MenuBar/Library/Preferences/com.apple.MenuBar" ]]; then
    printf 'defaults:menubar:%s:%s\\n' "$1" "$3" >> "$FIXTURE_LOG"
    exec /usr/bin/defaults "$1" "${FIXTURE_MENUBAR_PREFS%.plist}" "${@:3}"
fi
if [[ "$2" == com.apple.dock ]]; then
    printf 'defaults:dock:%s:%s\\n' "$1" "$3" >> "$FIXTURE_LOG"
    exec /usr/bin/defaults "$1" "${FIXTURE_DOCK_PREFS%.plist}" "${@:3}"
fi
printf 'defaults:%s\\n' "$*" >> "$FIXTURE_LOG"
''')
        self.stub("killall", 'printf \'killall:%s\\n\' "$*" >> "$FIXTURE_LOG"')
        self.stub("osascript", '''test "$*" = '-l JavaScript'
script=$(cat)
[[ "$script" == *com.apple.symbolichotkeys* ]]
if [[ "$script" == *TISEnableInputSource* || "$script" == *TISSelectInputSource* ||
      "$script" == *TISDisableInputSource* ]]; then
    echo 'Setup must not change keyboard input sources.' >&2
    exit 99
fi
echo 'osascript:spotlight' >> "$FIXTURE_LOG"''')
        self.stub("pgrep", '''
case "$*" in
    "-U $UID -x Finder"|"-U $UID -x ControlCenter"|"-U $UID -x Dock"|"-U $UID -x MenuBarAgent") exit 0 ;;
    *) exit 1 ;;
esac
''')

    def stub(self, name, body):
        executable = self.bin / name
        executable.write_text(f"#!/bin/bash\nset -e\n{body}\n")
        executable.chmod(0o755)

    def run_script(
        self, script, *args, profile="", bundle_status=0, optional_status=0,
        app_store_status=0, app_store_reply="",
    ):
        self.log.write_text("")
        result = subprocess.run(
            ["/bin/bash", str(self.checkout / "scripts" / script), *args],
            input=f"{profile}\n{app_store_reply}",
            env={
                **self.env,
                "BUNDLE_STATUS": str(bundle_status),
                "OPTIONAL_STATUS": str(optional_status),
                "APP_STORE_STATUS": str(app_store_status),
            },
            capture_output=True, text=True, timeout=30,
        )
        return result, self.log.read_text().splitlines()

    def assert_git_profile(self, profile):
        def git_config(*args):
            return subprocess.check_output(
                ["/usr/bin/git", *args], env=self.env, text=True,
            ).splitlines()

        for legacy in ("private", "work"):
            (self.home / f".gitconfig-{legacy}").write_text(
                "[user]\n\temail = legacy@example.invalid\n\tsigningkey = legacy\n"
            )

        identity = self.checkout / profile / "git/.gitconfig"
        repos = [self.checkout]
        for folder in ("development/private/example", "development/work/example", "other/example"):
            repo = self.home / folder
            repo.mkdir(parents=True)
            subprocess.run(["/usr/bin/git", "init", "-q", str(repo)], env=self.env, check=True)
            repos.append(repo)

        for repo in repos:
            with self.subTest(profile=profile, repo=repo):
                for setting in ("user.email", "user.signingkey"):
                    expected = git_config("config", "--file", str(identity), "--get", setting)
                    self.assertEqual(
                        git_config("-C", str(repo), "config", "--get-all", setting), expected,
                    )
                self.assertEqual(
                    git_config("-C", str(repo), "config", "--bool", "--get", "commit.gpgsign"),
                    ["true"],
                )

    def assert_menu_bar_clock(self, calls, *, running=True):
        prefix = "defaults:write com.apple.menuextra.clock "
        writes = [call for call in calls if call.startswith(prefix)]
        self.assertCountEqual([call[len(prefix):] for call in writes], [
            "IsAnalog -bool false",
            "Show24Hour -bool true",
            "ShowSeconds -bool true",
            "ShowAMPM -bool false",
            "FlashDateSeparators -bool false",
            "ShowDayOfWeek -bool false",
            "ShowDate -int 2",
        ])
        self.assertFalse(any("AppleICUForce" in call for call in calls), calls)
        restart = "killall:ControlCenter"
        self.assertEqual(calls.count(restart), int(running))
        if running:
            self.assertLess(calls.index(writes[-1]), calls.index(restart))

    def assert_profile_setup(self, profile, expected_commands):
        existing_zed_settings = self.home / ".config/zed/settings.json"
        existing_zed_settings.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(REPO / "zed/settings.json", existing_zed_settings)
        result, calls = self.run_script("mac-setup.sh", profile=profile, app_store_reply="yes\n")
        self.assertEqual(result.returncode, 0, result.stderr)
        core_bundle = f"bundle:{self.checkout}/{profile}/Brewfile"
        optional_bundle = f"{core_bundle}.optional"
        app_store_bundle = f"{core_bundle}.app-store"
        self.assertEqual(
            [call for call in calls if call.startswith("bundle:")],
            [core_bundle, optional_bundle, app_store_bundle],
        )
        self.assertIn("nvchad", calls)
        self.assert_menu_bar_order(calls, wifi_position=220.5 if profile == "private" else 197.5)
        self.assertTrue((self.home / ".config/nvim").is_dir())
        self.assertTrue((self.home / ".vimrc").is_symlink())
        self.assertEqual(self.pinned_dock_apps(), [str(self.home / "Apps" / f"{profile}.app")])
        self.assertGreater(calls.index("defaults:dock:write:persistent-apps"), calls.index(app_store_bundle))
        self.assert_menu_bar_clock(calls)
        self.assert_menu_bar_order(calls, wifi_position=220.5 if profile == "private" else 197.5)
        self.assertIn("killall:Dock", calls)
        self.assertIn("killall:Finder", calls)
        self.assertIn("defaults:write NSGlobalDomain _HIHideMenuBar -bool false", calls)
        self.assertIn("defaults:write NSGlobalDomain ApplePressAndHoldEnabled -bool true", calls)
        self.assertIn("osascript:spotlight", calls)
        self.assertIn("defaults:write com.apple.HIToolbox AppleFnUsageType -int 1", calls)
        self.assertIn("gpg-reload", calls)
        self.assertGreater(calls.index(optional_bundle), calls.index("gpg-reload"))
        self.assertIn("Open the Mac App Store and sign in", result.stderr)
        phases = (
            "Core software", "Configs and macOS preferences", "GnuPG",
            "Optional Homebrew apps", "Mac App Store apps", "Dock",
        )
        announcements = [line for line in result.stdout.splitlines() if line.startswith("==> ")]
        self.assertEqual(announcements, [
            "==> Checking setup prerequisites and config paths...",
            *(f"==> {phase}" for phase in phases),
        ])
        self.assertIn(f"Setup summary ({profile})", result.stdout)
        for phase in phases:
            self.assertIn(f"{phase}: complete", result.stdout)
        self.assertNotIn("Retry:", result.stdout)
        karabiner = self.home / ".config/karabiner"
        self.assertTrue(karabiner.is_symlink())
        self.assertEqual(karabiner.resolve(), self.checkout / "karabiner")
        identity = self.home / ".gitconfig-profile"
        self.assertTrue(identity.is_symlink())
        self.assertEqual(identity.resolve(), self.checkout / profile / "git/.gitconfig")
        self.assert_git_profile(profile)
        raycast = self.checkout / "raycast/scripts"
        self.assertTrue(raycast.is_symlink())
        self.assertEqual(raycast.resolve(), self.checkout / profile / "raycast/scripts")
        self.assertEqual({script.name for script in raycast.iterdir()}, expected_commands)
        qr = raycast / "create-qr-code.swift"
        self.assertEqual(qr.resolve(), self.checkout / "raycast/shared-scripts/create-qr-code.swift")
        self.assertTrue(os.access(qr, os.X_OK))

        zed_settings = self.home / ".config/zed/settings.json"
        self.assertTrue(zed_settings.is_symlink())
        self.assertEqual(zed_settings.resolve(), self.checkout / "zed/settings.json")
        self.assertEqual(zed_settings.read_bytes(), (self.checkout / "zed/settings.json").read_bytes())
        zed_link_inode = zed_settings.lstat().st_ino
        nvim_config = self.home / ".config/nvim/init.lua"
        nvim_config.write_text("-- keep local config\n")
        link_inode = raycast.lstat().st_ino
        result, calls = self.run_script("mac-setup.sh", profile=profile, app_store_reply="\nyes\n")
        self.assertIn("Enter yes or skip", result.stderr)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(
            [call for call in calls if call.startswith("bundle:")],
            [core_bundle, optional_bundle, app_store_bundle],
        )
        self.assertNotIn("nvchad", calls)
        self.assertEqual(nvim_config.read_text(), "-- keep local config\n")
        self.assertEqual(zed_settings.lstat().st_ino, zed_link_inode)
        self.assertEqual(raycast.lstat().st_ino, link_inode)
        self.assertFalse((raycast / "scripts").exists())

    def test_work_profile_and_rerun(self):
        self.assert_profile_setup("work", {
            "create-qr-code.swift", "copy-browser-tab-url.sh",
            "demote-privileges.sh", "elevate-privileges.sh",
        })

    def test_private_profile_and_rerun(self):
        self.assert_profile_setup("private", {"create-qr-code.swift"})

    def test_config_only_needs_no_install_tools_or_brewfile(self):
        for name in ("brew", "git", "xcode-select", "xcrun"):
            self.stub(name, f'echo "unexpected {name}" >> "$FIXTURE_LOG"; exit 99')
        (self.bin / "pinentry-mac").unlink()
        (self.checkout / "private/Brewfile").unlink()
        (self.checkout / "scripts/install-software.sh").unlink()

        result, calls = self.run_script("mac-setup.sh", "--config-only", profile="private")

        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("Core software: skipped (--config-only)", result.stdout)
        self.assertIn("Configs and macOS preferences: complete", result.stdout)
        self.assertIn("GnuPG: skipped (gpgconf or pinentry-mac not on PATH)", result.stdout)
        self.assertIn("Mac App Store apps: skipped (--config-only)", result.stdout)
        self.assertNotIn("Retry:", result.stdout)
        self.assertTrue(all(call.startswith(("defaults:", "killall:", "osascript:spotlight")) for call in calls), calls)
        self.assertEqual(self.pinned_dock_apps(), [str(self.home / "Apps/private.app")])
        self.assert_menu_bar_clock(calls)
        self.assert_menu_bar_order(calls, wifi_position=220.5)
        self.assertIn("killall:Dock", calls)
        self.assertIn("killall:Finder", calls)
        self.assertIn("defaults:write NSGlobalDomain _HIHideMenuBar -bool false", calls)
        self.assertIn("defaults:write NSGlobalDomain ApplePressAndHoldEnabled -bool true", calls)
        self.assertIn("osascript:spotlight", calls)
        self.assertIn("defaults:write com.apple.HIToolbox AppleFnUsageType -int 1", calls)
        self.assertTrue((self.home / ".zshrc").is_symlink())
        self.assertTrue((self.home / ".config/karabiner").is_symlink())
        self.assertEqual(
            (self.home / ".gitconfig-profile").resolve(),
            self.checkout / "private/git/.gitconfig",
        )
        self.assertEqual(
            (self.checkout / "raycast/scripts").resolve(),
            self.checkout / "private/raycast/scripts",
        )
        self.assertTrue((self.home / ".config/zed/settings.json").is_symlink())
        self.assertFalse((self.home / ".config/nvim").exists())
        self.assertFalse(self.gpg_home.exists())

    def test_config_only_configures_gpg_using_installed_tools(self):
        self.stub("brew", 'echo "unexpected brew" >> "$FIXTURE_LOG"; exit 99')

        result, calls = self.run_script("mac-setup.sh", "--config-only", profile="work")

        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("gpg-reload", calls)
        self.assertNotIn("unexpected brew", calls)
        self.assertEqual(
            (self.gpg_home / "gpg-agent.conf").read_text(),
            f"pinentry-program {self.bin}/pinentry-mac\n",
        )
        self.assertEqual(
            (self.checkout / "raycast/scripts").resolve(),
            self.checkout / "work/raycast/scripts",
        )

    def test_menu_bar_clock_defaults_work_without_control_center_running(self):
        self.stub("pgrep", "exit 1")
        result, calls = self.run_script("configure-menubar.sh")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assert_menu_bar_clock(calls, running=False)

    def test_finder_defaults_merge_without_resetting_folder_views(self):
        folder_state = self.home / ".DS_Store"
        folder_state.write_bytes(b"existing folder view")
        original = {
            "ShowPathbar": False,
            "ShowStatusBar": False,
            "ShowRecentTags": True,
            "FXPreferredViewStyle": "Nlsv",
            "StandardViewSettings": {
                "IconViewSettings": {"arrangeBy": "name", "iconSize": 64},
                "ListViewSettings": {"sortColumn": "name"},
            },
        }
        self.finder_prefs.write_bytes(plistlib.dumps(original))
        original.update(ShowPathbar=True, ShowStatusBar=True, ShowRecentTags=False)
        original["StandardViewSettings"]["IconViewSettings"]["arrangeBy"] = "grid"

        for _ in range(2):
            result, calls = self.run_script("configure-finder.sh")
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertEqual(calls, ["killall:Finder"])
            self.assertEqual(plistlib.loads(self.finder_prefs.read_bytes()), original)
            self.assertEqual(folder_state.read_bytes(), b"existing folder view")

    def test_finder_defaults_work_without_saved_view_settings(self):
        self.stub("pgrep", "exit 1")
        result, calls = self.run_script("configure-finder.sh")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(calls, [])
        self.assertEqual(plistlib.loads(self.finder_prefs.read_bytes()), {
            "ShowPathbar": True,
            "ShowStatusBar": True,
            "ShowRecentTags": False,
            "StandardViewSettings": {"IconViewSettings": {"arrangeBy": "grid"}},
        })

    def assert_menu_bar_order(self, calls, *, wifi_position=197.5):
        write = "defaults:menubar:write:TrailingItemPreferredPositions"
        self.assertEqual(calls.count(write), 1)
        self.assertLess(calls.index(write), calls.index("killall:MenuBarAgent"))
        prefs = plistlib.loads(self.menubar_prefs.read_bytes())
        self.assertEqual(prefs["TrailingItemPreferredPositions"]["module:WiFi"], wifi_position)

    def test_menu_bar_order_merges_without_changing_other_preferences(self):
        self.menubar_prefs.write_bytes(plistlib.dumps({
            "TrailingItemPreferredPositions": {"module:Clock": 0.0, "module:WiFi": 999.0},
            "OtherPreference": True,
        }))
        for _ in range(2):
            result, calls = self.run_script("configure-menubar-order.sh")
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assert_menu_bar_order(calls)
            prefs = plistlib.loads(self.menubar_prefs.read_bytes())
            self.assertEqual(prefs["TrailingItemPreferredPositions"]["module:Clock"], 0.0)
            self.assertIs(prefs["OtherPreference"], True)

    def test_menu_bar_order_uses_private_profile_layout(self):
        result, calls = self.run_script("configure-menubar-order.sh", "private")

        self.assertEqual(result.returncode, 0, result.stderr)
        self.assert_menu_bar_order(calls, wifi_position=220.5)
        prefs = plistlib.loads(self.menubar_prefs.read_bytes())
        positions = prefs["TrailingItemPreferredPositions"]
        self.assertEqual(positions["module:BentoBox-0"], 56.5)
        self.assertEqual(
            positions["status:notion.id::5c1f8e2a-7d43-4b9e-a6f0-3e8b2d91c47a"],
            456.5,
        )
        self.assertEqual(
            positions["status:com.raycast.macos::c:n:koinzhang/menubar-weather::-::menubar-weather"],
            636.5,
        )

    def test_menu_bar_order_skips_unsupported_or_unavailable_store(self):
        before = self.menubar_prefs.read_bytes()
        for version in ("26.6", "28.0"):
            with self.subTest(version=version):
                self.stub("sw_vers", f"echo {version}")
                result, calls = self.run_script("configure-menubar-order.sh")
                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertIn("Skipping menu bar order", result.stdout)
                self.assertEqual(calls, [])
                self.assertEqual(self.menubar_prefs.read_bytes(), before)

        self.stub("sw_vers", "echo 27.2")
        self.menubar_store.unlink()
        result, calls = self.run_script("configure-menubar-order.sh")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("inaccessible", result.stderr)
        self.assertEqual(calls, [])
        self.assertFalse(self.menubar_store.exists())
        self.assertEqual(self.menubar_prefs.read_bytes(), before)

    def test_invalid_menu_bar_order_stops_preflight(self):
        (self.checkout / "private/menubar/positions.txt").write_text("5 module:WiFi\n")
        result, calls = self.run_script("mac-setup.sh", "--check", profile="private")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Expected a numeric position, tab", result.stderr)
        self.assertEqual(calls, [])

    def pinned_dock_apps(self):
        prefs = plistlib.loads(self.dock_prefs.read_bytes())
        return [tile["tile-data"]["file-data"]["_CFURLString"] for tile in prefs["persistent-apps"]]

    def test_dock_applies_order_and_preserves_stacks(self):
        stacks = [{"tile-type": "directory-tile", "tile-data": {"file-label": "Downloads"}}]
        self.dock_prefs.write_bytes(plistlib.dumps({"persistent-others": stacks, "show-recents": True}))
        second = self.home / "Apps/One & Two.app"
        second.mkdir()
        (self.checkout / "private/dock-apps.txt").write_text(
            f"# My apps\n{second}\n~/Apps/Not installed.app\n~/Apps/private.app"
        )
        for _ in range(2):
            result, calls = self.run_script("configure-dock.sh", "private")
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertIn("Skipping Dock app not installed", result.stderr)
            self.assertEqual(self.pinned_dock_apps(), [str(second), str(self.home / "Apps/private.app")])
            self.assertEqual(calls.count("defaults:dock:write:persistent-apps"), 1)
            self.assertEqual(calls[-1], "killall:Dock")
            prefs = plistlib.loads(self.dock_prefs.read_bytes())
            self.assertEqual(prefs["persistent-others"], stacks)
            self.assertIs(prefs["show-recents"], True)

    def test_dock_keeps_pins_when_no_configured_apps_are_installed(self):
        (self.checkout / "private/dock-apps.txt").write_text("~/Apps/Missing.app\n")
        result, calls = self.run_script("configure-dock.sh", "private")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("keeping existing pins", result.stderr)
        self.assertNotIn("defaults:dock:write:persistent-apps", calls)

    def test_invalid_dock_list_stops_preflight(self):
        (self.checkout / "private/dock-apps.txt").write_text("Applications/Not absolute.app\n")
        result, calls = self.run_script("mac-setup.sh", "--check", profile="private")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Expected an absolute or ~/ app bundle path", result.stderr)
        self.assertEqual(calls, [])

    def test_preflight_is_read_only(self):
        before = {path: path.lstat().st_mtime_ns for path in self.home.rglob("*")}
        result, calls = self.run_script("mac-setup.sh", "--check", profile="private")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("Preflight passed", result.stdout)
        self.assertFalse(self.finder_prefs.exists())
        self.assertFalse(self.dock_prefs.exists())
        self.assertNotIn("Setup summary", result.stdout)
        self.assertEqual(calls, [])
        self.assertEqual({path: path.lstat().st_mtime_ns for path in self.home.rglob("*")}, before)

    def test_terminal_arrow_keys_select_profile(self):
        def wait_for_menu(terminal, marker):
            output = b""
            deadline = time.monotonic() + 5
            while marker not in output:
                ready, _, _ = select.select([terminal], [], [], max(0, deadline - time.monotonic()))
                self.assertTrue(ready, f"Expected {marker!r} in the menu, saw {output!r}")
                output += os.read(terminal, 4096)

        for expected in ("private", "work"):
            with self.subTest(profile=expected):
                master, slave = pty.openpty()
                try:
                    input_flags = termios.ICANON | termios.ECHO
                    terminal_state = termios.tcgetattr(slave)[3] & input_flags
                    with subprocess.Popen(
                        ["/bin/bash", str(self.checkout / "scripts/mac-setup.sh"), "--check"],
                        stdin=slave, stderr=slave, stdout=subprocess.PIPE,
                        env={**self.env, "TERM": "xterm"}, text=True,
                    ) as process:
                        try:
                            wait_for_menu(master, b"  Private")
                            os.write(master, b"\x1b[B")
                            wait_for_menu(master, b"> Private")
                            if expected == "work":
                                os.write(master, b"\x1bOA")
                                wait_for_menu(master, b"> Work")
                            os.write(master, b"\n")
                            stdout, _ = process.communicate(timeout=10)
                            self.assertEqual(process.returncode, 0)
                            self.assertIn(f"Setup profile: {expected}\n", stdout)
                            self.assertEqual(termios.tcgetattr(slave)[3] & input_flags, terminal_state)
                        finally:
                            if process.poll() is None:
                                process.kill()
                finally:
                    os.close(slave)
                    os.close(master)

    def test_preflight_rejects_different_zed_settings(self):
        existing = self.home / ".config/zed/settings.json"
        existing.parent.mkdir(parents=True)
        existing.write_text('{"theme":"user-custom"}\n')

        result, calls = self.run_script("mac-setup.sh", "--check", profile="private")

        self.assertNotEqual(result.returncode, 0)
        self.assertIn(str(existing), result.stderr)
        self.assertEqual(existing.read_text(), '{"theme":"user-custom"}\n')
        self.assertEqual(calls, [])

    def test_conflicts_stop_setup_before_install(self):
        zshrc = self.home / ".zshrc"
        zshrc.write_text("keep my shell config\n")
        gitconfig = self.home / ".gitconfig"
        gitconfig.symlink_to(self.home / "missing-gitconfig")
        for args in (("--check",), ("--config-only",), ()):
            with self.subTest(args=args):
                result, calls = self.run_script("mac-setup.sh", *args, profile="work")
                self.assertNotEqual(result.returncode, 0)
                self.assertIn(str(zshrc), result.stderr)
                self.assertIn(str(gitconfig), result.stderr)
                self.assertEqual(calls, [])
                self.assertEqual(zshrc.read_text(), "keep my shell config\n")
                self.assertTrue(gitconfig.is_symlink())

    def test_existing_karabiner_config_is_preserved(self):
        config = self.home / ".config/karabiner/karabiner.json"
        config.parent.mkdir(parents=True)
        config.write_text('{"profiles":[]}\n')

        result, calls = self.run_script("mac-setup.sh", profile="private")

        self.assertNotEqual(result.returncode, 0)
        self.assertIn(str(config.parent), result.stderr)
        self.assertEqual(calls, [])
        self.assertFalse(config.parent.is_symlink())
        self.assertEqual(config.read_text(), '{"profiles":[]}\n')

    def test_failed_install_does_not_apply_remaining_configs(self):
        result, calls = self.run_script("mac-setup.sh", profile="private", bundle_status=42)
        self.assertEqual(result.returncode, 42, result.stderr)
        self.assertEqual(calls, [f"bundle:{self.checkout}/private/Brewfile"])
        self.assertTrue((self.home / ".config/karabiner").is_symlink())
        self.assertFalse((self.home / ".zshrc").exists())
        self.assertFalse(self.gpg_home.exists())
        self.assertIn("Core software: failed (exit 42)", result.stdout)
        self.assertIn("Configs and macOS preferences: not run", result.stdout)
        self.assertIn("Mac App Store apps: not run", result.stdout)
        self.assertIn("Retry: /bin/bash ", result.stdout)
        self.assertIn("/scripts/mac-setup.sh", result.stdout)

    def test_config_failure_identifies_phase_and_preserves_mode_in_retry(self):
        self.stub("osascript", "exit 43")
        result, calls = self.run_script("mac-setup.sh", "--config-only", profile="private")
        self.assertEqual(result.returncode, 43, result.stderr)
        self.assertIn("Configs and macOS preferences: failed (exit 43)", result.stdout)
        self.assertIn("/scripts/mac-setup.sh --config-only", result.stdout)
        self.assertIn("GnuPG: not run", result.stdout)
        self.assertNotIn("gpg-reload", calls)

    def test_app_store_manifest_is_required_unless_skipped(self):
        (self.checkout / "work/Brewfile.app-store").unlink()
        for args in (("--check",), ()):
            with self.subTest(args=args):
                result, calls = self.run_script("mac-setup.sh", *args, profile="work")
                self.assertNotEqual(result.returncode, 0)
                self.assertIn("Missing or unreadable Brewfile", result.stderr)
                self.assertIn("work/Brewfile.app-store", result.stderr)
                self.assertEqual(calls, [])

        result, calls = self.run_script(
            "mac-setup.sh", "--check", "--skip-app-store", profile="work",
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(calls, [])

        result, calls = self.run_script("mac-setup.sh", "--skip-app-store", profile="work")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(
            [call for call in calls if call.startswith("bundle:")],
            [f"bundle:{self.checkout}/work/Brewfile{suffix}" for suffix in ("", ".optional")],
        )
        self.assertNotIn("type yes", result.stderr)
        self.assertIn("Mac App Store apps: skipped (sign in before retrying)", result.stdout)
        self.assertIn("--app-store work", result.stdout)

    def test_app_store_requires_affirmative_confirmation(self):
        for reply in ("", "skip\n"):
            with self.subTest(reply=reply):
                result, calls = self.run_script(
                    "mac-setup.sh", profile="private", app_store_reply=reply,
                )
                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertIn("type yes", result.stderr)
                self.assertIn("Mac App Store apps: skipped (sign in before retrying)", result.stdout)
                self.assertIn("--app-store private", result.stdout)
                self.assertEqual(
                    [call for call in calls if call.startswith("bundle:")],
                    [f"bundle:{self.checkout}/private/Brewfile{suffix}" for suffix in ("", ".optional")],
                )
                self.assertIn("gpg-reload", calls)

    def test_app_store_failure_preserves_core_setup_and_prints_retry(self):
        result, calls = self.run_script(
            "mac-setup.sh", profile="private", app_store_reply="yes\n", app_store_status=42,
        )
        self.assertEqual(result.returncode, 42, result.stderr)
        self.assertIn("Check App Store sign-in", result.stderr)
        self.assertIn("Mac App Store apps: failed (exit 42)", result.stdout)
        self.assertIn("/scripts/install-software.sh --app-store private", result.stdout)
        self.assertIn("Configs and macOS preferences: complete", result.stdout)
        self.assertLess(
            calls.index(f"bundle:{self.checkout}/private/Brewfile.app-store"),
            calls.index("defaults:dock:write:persistent-apps"),
        )
        self.assertIn("gpg-reload", calls)
        self.assertTrue((self.home / ".gitconfig-profile").is_symlink())

    def test_optional_app_failure_does_not_stop_app_store_install(self):
        result, calls = self.run_script(
            "mac-setup.sh", profile="private", app_store_reply="yes\n", optional_status=41,
        )
        self.assertEqual(result.returncode, 41, result.stderr)
        self.assertIn("Optional Homebrew apps installation failed", result.stderr)
        self.assertIn("Continuing setup", result.stderr)
        self.assertIn("Optional Homebrew apps: failed (exit 41)", result.stdout)
        self.assertIn("GnuPG: complete", result.stdout)
        self.assertIn("Mac App Store apps: complete", result.stdout)
        self.assertIn("/scripts/install-software.sh --optional private", result.stdout)
        self.assertEqual(
            [call for call in calls[calls.index("gpg-reload") + 1:] if call.startswith("bundle:")],
            [f"bundle:{self.checkout}/private/Brewfile.{name}" for name in ("optional", "app-store")],
        )
        self.assertTrue((self.home / ".gitconfig-profile").is_symlink())

    def test_missing_optional_manifest_does_not_block_core_setup(self):
        (self.checkout / "work/Brewfile.optional").unlink()
        result, calls = self.run_script("mac-setup.sh", "--skip-app-store", profile="work")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Missing or unreadable Brewfile", result.stderr)
        self.assertIn("work/Brewfile.optional", result.stderr)
        self.assertIn("gpg-reload", calls)
        self.assertLess(calls.index("gpg-reload"), calls.index("defaults:dock:write:persistent-apps"))
        self.assertIn("Optional Homebrew apps: failed (exit 1)", result.stdout)
        self.assertIn("/scripts/install-software.sh --optional work", result.stdout)

    def test_bundle_announces_start_and_failure_and_preserves_input(self):
        self.stub("brew", '''
case "$1" in
    --prefix) printf '%s\\n' "$FIXTURE_PREFIX" ;;
    bundle)
        printf 'Installer prompt\\n' >&2
        read -r reply
        test "$reply" = 'continue'
        echo 'Native Brew output'
        exit 42 ;;
    *) exit 99 ;;
esac
''')
        result, _ = self.run_script(
            "install-software.sh", "--optional", "private", profile="continue",
        )
        self.assertEqual(result.returncode, 42, result.stderr)
        label = "Installing packages from private/Brewfile.optional"
        self.assertIn("Native Brew output", result.stdout)
        self.assertRegex(
            result.stderr,
            rf"(?m)^\[install\] {label}\.\.\.\nInstaller prompt\n"
            rf"\[install\] Failed: {label} \(exit 42, \d+s\)\n\Z",
        )

    def test_optional_retry_installs_only_its_bundle(self):
        core = self.checkout / "private/Brewfile"
        optional = self.checkout / "private/Brewfile.optional"
        self.assertNotIn('cask "mactracker"', core.read_text())
        self.assertIn('cask "mactracker"', optional.read_text())
        result, calls = self.run_script("install-software.sh", "--optional", "private")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(calls, [f"bundle:{optional}"])

    def test_brewfiles_install_zed_not_neovim_or_vs_code(self):
        for profile in ("work", "private"):
            with self.subTest(profile=profile):
                profile_dir = REPO / profile
                core = (profile_dir / "Brewfile").read_text()
                self.assertIn('cask "zed"', core)
                self.assertIn('brew "neovim"', core)
                self.assertNotIn('cask "visual-studio-code"', core)

    def test_app_store_retry_does_not_run_core_setup(self):
        for profile in ("work", "private"):
            with self.subTest(profile=profile):
                result, calls = self.run_script(
                    "install-software.sh", "--app-store", profile, app_store_status=42,
                )
                self.assertEqual(result.returncode, 42, result.stderr)
                self.assertEqual(calls, [f"bundle:{self.checkout}/{profile}/Brewfile.app-store"])
                result, retry_calls = self.run_script("install-software.sh", "--app-store", profile)
                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertEqual(retry_calls, calls)

    def run_terminal(self, prefix, *, login):
        shutil.copyfile(REPO / ".zshrc", self.checkout / ".zshrc")
        shutil.copytree(REPO / "aliases", self.checkout / "aliases")
        (self.home / ".zshrc").symlink_to(self.checkout / ".zshrc")
        self.log.write_text("")
        return subprocess.run(
            [
                "/bin/zsh", "-d", "-i", *(["-l"] if login else []), "-c",
                'print -rl -- "$HOMEBREW_PREFIX" "$path[1]" "$path[2]" "$EDITOR" "$HOMEBREW_EDITOR"',
            ],
            env={
                **self.env,
                "FIXTURE_PREFIX": str(prefix),
                "ZDOTDIR": str(self.home),
                "EDITOR": "",
                "HOMEBREW_EDITOR": "",
            },
            capture_output=True, text=True, timeout=30,
        )

    def test_login_terminal_finds_homebrew_without_optional_tools(self):
        prefix = self.home / "custom brew"
        (prefix / "bin").mkdir(parents=True)

        result = self.run_terminal(prefix, login=True)

        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stderr, "")
        self.assertEqual(
            result.stdout.splitlines(),
            [str(prefix), str(prefix / "bin"), str(prefix / "sbin"), "vim", "vim"],
        )

    def test_interactive_terminal_loads_optional_tools_once(self):
        prefix = self.bin.parent
        self.stub("nvim", "exit 99")
        self.stub("fzf", """test "$*" = --zsh; echo 'echo fzf >> "$FIXTURE_LOG"'""")
        self.stub("zoxide", """test "$*" = 'init --cmd cd zsh'; echo 'echo zoxide >> "$FIXTURE_LOG"'""")
        self.stub("rbenv", """test "$*" = 'init - zsh'; echo 'echo rbenv >> "$FIXTURE_LOG"'""")
        nvm_dir = self.home / ".nvm"
        nvm_dir.mkdir()
        (nvm_dir / "nvm.sh").write_text('echo nvm >> "$FIXTURE_LOG"\n')
        (nvm_dir / "bash_completion").write_text('echo nvm-completion >> "$FIXTURE_LOG"\n')
        plugin = prefix / "share/zsh-autosuggestions/zsh-autosuggestions.zsh"
        plugin.parent.mkdir(parents=True)
        plugin.write_text('echo autosuggestions >> "$FIXTURE_LOG"\n')

        result = self.run_terminal(prefix, login=False)

        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stderr, "")
        self.assertEqual(result.stdout.splitlines()[-2:], ["nvim", "nvim"])
        self.assertCountEqual(
            self.log.read_text().splitlines(),
            ["autosuggestions", "zoxide", "fzf", "rbenv", "nvm", "nvm-completion"],
        )


if __name__ == "__main__":
    unittest.main()
