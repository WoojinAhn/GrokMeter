"""Installer integration tests: real archives, plist parsing, and filesystem swaps."""

import hashlib
import json
import os
from pathlib import Path
import plistlib
import shutil
import signal
import subprocess
import sys
import tempfile
import time
import unittest
import zipfile


INSTALLER = Path(__file__).resolve().parents[1] / "install.sh"
BASE_URL = "https://github.com/WoojinAhn/GrokMeter/releases/download/v0.11.0/"
ARM_ZIP = "GrokMeter-0.11.0.zip"
INTEL_ZIP = "GrokMeter-0.11.0-x86_64.zip"
LEGACY_ZIP = "CursorMeter-0.11.0.zip"
BUNDLE_ID = "com.woojin.CursorMeter"

# HTTP and app launch are isolated; mv/ps delegate to macOS except fault injection.
MOCK_TOOL = r'''
import json
import os
from pathlib import Path
import signal
import subprocess
import sys

command = Path(sys.argv[0]).name
args = sys.argv[1:]
root = Path(os.environ["INSTALL_TEST_ROOT"])
config = json.loads((root / "config.json").read_text())
with (root / "calls.jsonl").open("a") as calls:
    calls.write(json.dumps([command, *args]) + "\n")
def introduce_entrant():
    target = Path(config["race_target"])
    if target.exists() or target.is_symlink():
        target.rename(root / "race-original")
    kind = config.get("race_kind", "file")
    if kind == "file":
        target.write_text("unrelated entrant")
    else:
        directory = root / "unrelated-directory" if kind == "symlink" else target
        directory.mkdir()
        (directory / "entrant-marker").write_text("unrelated entrant")
        if kind == "symlink":
            target.symlink_to(directory)
if command == "uname":
    print(config["arch"])
    sys.exit(config.get("uname_status", 0))
elif command == "sysctl":
    assert args == ["-in", "sysctl.proc_translated"], args
    print(config["translated"])
    sys.exit(config.get("sysctl_status", 0))
elif command == "curl":
    url = next(a for a in args if a.startswith("https://"))
    source = root / "release.json" if url.endswith("/releases/latest") else root / "assets" / url.rsplit("/", 1)[1]
    if config.get("curl_fail") == ("release" if url.endswith("/releases/latest") else "asset"):
        sys.exit(22)
    if "-o" in args:
        Path(args[args.index("-o") + 1]).write_bytes(source.read_bytes())
    else:
        sys.stdout.buffer.write(source.read_bytes())
elif command == "open":
    if config.get("race_after_open"):
        introduce_entrant()
    if config.get("smoke_runner") and not config.get("open_status"):
        sys.path.insert(0, config["smoke_runner"])
        from test_release_app import run_scenario
        report = run_scenario(Path(args[-1]) / "Contents/MacOS/GrokMeter", "startup", 15)
        (root / "smoke-report.json").write_text(json.dumps(report))
        sys.exit(0 if report["status"] == "passed" else 1)
    sys.exit(config.get("open_status", 0))
elif command == "mv":
    counter = root / "move-count"
    n = int(counter.read_text()) + 1 if counter.exists() else 1
    counter.write_text(str(n))
    if n == config.get("race_on_move"):
        introduce_entrant()
    if n in config.get("fail_moves", []):
        sys.exit(1)
    status = subprocess.call(["/bin/mv", *args])
    if n in config.get("error_after_moves", []):
        sys.exit(1)
    if n == config.get("signal_after_move"):
        os.kill(os.getppid(), signal.SIGTERM)
    sys.exit(status)
elif command == "ps":
    if "-axo" in args and config.get("race_on_ps"):
        counter = root / "scan-count"
        n = int(counter.read_text()) + 1 if counter.exists() else 1
        counter.write_text(str(n))
        if n == config["race_on_ps"]:
            introduce_entrant()
    if config.get("relaunch_pid") and "-p" in args and args[args.index("-p") + 1] == str(config["relaunch_pid"]):
        result = subprocess.run(["/bin/ps", *args], capture_output=True, text=True)
        marker = root / "relaunched-pid"
        if result.stdout.strip() != config["relaunch_executable"] and not marker.exists():
            child = subprocess.Popen([config["relaunch_executable"], "60"], start_new_session=True,
                                     stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            marker.write_text(str(child.pid))
        sys.stdout.write(result.stdout)
        sys.exit(result.returncode)
    if config.get("exit_race") and "-p" in args:
        try:
            os.kill(config["exit_race"], signal.SIGTERM)
        except ProcessLookupError:
            pass
        sys.exit(1)
    if config.get("ps_fail"):
        sys.exit(1)
    os.execv("/bin/ps", ["ps", *args])
elif command in ("pgrep", "pkill"):
    sys.exit(1)  # Never allow the old installer to signal real apps during RED.
else:
    raise AssertionError("Unexpected mock: " + command)
'''


@unittest.skipUnless(sys.platform == "darwin", "stock macOS installer tools required")
class InstallerTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.process_temp = tempfile.TemporaryDirectory(prefix="grokmeter-process-fixture-")
        cls.addClassCleanup(cls.process_temp.cleanup)
        cls.process_binary = Path(cls.process_temp.name) / "sleeper"
        # Apple's /bin/sleep has arm64e slices restricted to platform code on
        # macOS 15. Compile ordinary native test code instead of re-signing it.
        subprocess.run(
            ["/usr/bin/clang", f"--target={os.uname().machine}-apple-macos14.0",
             "-x", "c", "-", "-o", str(cls.process_binary)],
            input="#include <unistd.h>\nint main(void) { sleep(60); return 0; }\n",
            text=True, check=True, capture_output=True, timeout=30,
        )

    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="grokmeter install test ")
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name).resolve()
        self.bin = self.root / "bin"
        self.bin.mkdir()
        for command in ("uname", "sysctl", "curl", "open", "mv", "ps", "pgrep", "pkill"):
            mock = self.bin / command
            mock.write_text(f"#!{sys.executable}\n" + MOCK_TOOL)
            mock.chmod(0o755)
        self.install_dir = self.root / "Applications with spaces"
        self.install_dir.mkdir()
        self.app = self.install_dir / "GrokMeter.app"
        self.legacy = self.install_dir / "CursorMeter.app"
        self.assets = self.root / "assets"
        self.assets.mkdir()

    def bundle(self, path, name=None, identity=BUNDLE_ID, executable=None):
        name = name or path.stem
        binary = path / "Contents/MacOS" / name
        binary.parent.mkdir(parents=True)
        binary.write_text("existing " + name)
        binary.chmod(0o755)
        info = {"CFBundleIdentifier": identity, "CFBundleExecutable": executable or name}
        (path / "Contents/Info.plist").write_bytes(plistlib.dumps(info))
        return binary

    def archive(self, filename, identity=BUNDLE_ID, executable=None, payload_name=None):
        name = payload_name or filename.split("-", 1)[0]
        info = {"CFBundleIdentifier": identity, "CFBundleExecutable": executable or name}
        with zipfile.ZipFile(self.assets / filename, "w") as archive:
            archive.writestr(f"{name}.app/Contents/Info.plist", plistlib.dumps(info))
            entry = zipfile.ZipInfo(f"{name}.app/Contents/MacOS/{name}")
            entry.external_attr = (0o100755 << 16)
            archive.writestr(entry, "new installation: " + filename)

    def run_installer(self, arch="arm64", translated="", assets=None, corrupt=None,
                      checksums=True, release_body="", tag="v0.11.0", via_stdin=False,
                      custom=None, release=None, raw_json=None, asset_options=None, **config):
        config.update(arch=arch, translated=translated)
        (self.root / "config.json").write_text(json.dumps(config))
        (self.root / "calls.jsonl").write_text("")
        names = []
        for name in assets if assets is not None else (INTEL_ZIP, ARM_ZIP):
            if not (self.assets / name).exists():
                self.archive(name, **(asset_options or {}))
            names.append(name)
            if checksums:
                digest = "0" * 64 if name == corrupt else hashlib.sha256((self.assets / name).read_bytes()).hexdigest()
                (self.assets / f"{name}.sha256").write_text(f"{digest}  {name}\n")
                names.append(name + ".sha256")
        if release is None:
            release = {"assets": [{"name": name, "browser_download_url": BASE_URL + name} for name in names], "body": release_body}
            if tag is not None:
                release["tag_name"] = tag
        (self.root / "release.json").write_text(raw_json if raw_json is not None else json.dumps(release))
        env = dict(os.environ, PATH=f"{self.bin}:/usr/bin:/bin:/usr/sbin:/sbin",
                   APP_INSTALL_DIR=str(self.install_dir), INSTALL_TEST_ROOT=str(self.root))
        env.pop("APP_DEST", None)
        if custom is not None:
            env["APP_DEST"] = str(custom)
        # Safety for RED against the original installer, which ignores APP_INSTALL_DIR.
        script = INSTALLER.read_text()
        if "APP_INSTALL_DIR" not in script and custom is None:
            env["APP_DEST"] = str(self.app)
        command = ["/bin/bash"] if via_stdin else ["/bin/bash", str(INSTALLER)]
        self.result = subprocess.run(command, env=env, input=script if via_stdin else None,
                                     capture_output=True, text=True, timeout=30)
        calls = self.root / "calls.jsonl"
        self.calls = [json.loads(line) for line in calls.read_text().splitlines()] if calls.exists() else []
        return self.result.stdout + self.result.stderr

    def assert_installed(self, name=ARM_ZIP, destination=None):
        self.assertEqual(self.result.returncode, 0, self.result.stdout + self.result.stderr)
        app = destination or self.app
        executable = "CursorMeter" if name.startswith("CursorMeter") else "GrokMeter"
        self.assertTrue((app / "Contents/MacOS" / executable).is_file(), "expected executable missing")
        self.assertEqual((app / "Contents/MacOS" / executable).read_text(), "new installation: " + name)
        self.assertFalse(list(self.install_dir.glob(".grokmeter-install-*")))
        self.assertFalse(any(call[0] in ("pgrep", "pkill") for call in self.calls))

    def assert_preserved(self, *apps):
        self.assertNotEqual(self.result.returncode, 0, self.result.stdout + self.result.stderr)
        for app in apps:
            self.assertEqual((app / "Contents/MacOS" / app.stem).read_text(), "existing " + app.stem)
            self.assertFalse((app / app.name).exists(), "rollback nested the old bundle")

    def process(self, app, ignore_term=False):
        return self.launch_binary(self.bundle(app), ignore_term)

    def launch_binary(self, binary, ignore_term=False):
        shutil.copyfile(self.process_binary, binary)
        binary.chmod(0o755)
        subprocess.run(["/usr/bin/codesign", "-s", "-", "-f", str(binary)], check=True, capture_output=True)
        subprocess.run(["/usr/bin/codesign", "--verify", "--strict", str(binary)], check=True, capture_output=True)
        def ignore():
            signal.signal(signal.SIGTERM, signal.SIG_IGN)
        process = subprocess.Popen([str(binary), "60"], preexec_fn=ignore if ignore_term else None)
        def cleanup():
            if process.poll() is None:
                process.kill()
            process.wait()
        self.addCleanup(cleanup)
        time.sleep(0.05)
        self.assertIsNone(process.poll(), "test process failed to start")
        return process

    def test_process_fixture_uses_supported_native_architecture(self):
        self.process(self.legacy)
        binary = self.legacy / "Contents/MacOS/CursorMeter"
        architecture = subprocess.check_output(["/usr/bin/lipo", "-archs", str(binary)], text=True).strip()
        self.assertEqual(architecture, os.uname().machine)
        signature = subprocess.run(["/usr/bin/codesign", "--verify", "--strict", str(binary)],
                                   capture_output=True, text=True)
        self.assertEqual(signature.returncode, 0, signature.stderr)

    def test_fresh_native_apple_silicon(self):
        self.run_installer()
        self.assert_installed()
        self.assertFalse(any(c[0] == "sysctl" for c in self.calls))
        self.assertTrue(any("https://api.github.com/repos/WoojinAhn/GrokMeter/releases/latest" in c for c in self.calls))

    def test_migrate_legacy_only(self):
        self.bundle(self.legacy)
        self.run_installer()
        self.assert_installed()
        self.assertFalse(self.legacy.exists())

    def test_replace_new_only(self):
        self.bundle(self.app)
        self.run_installer()
        self.assert_installed()

    def test_replace_both(self):
        self.bundle(self.app)
        self.bundle(self.legacy)
        self.run_installer()
        self.assert_installed()
        self.assertFalse(self.legacy.exists())

    def test_prefer_new_when_both_asset_names_exist(self):
        self.run_installer(assets=(LEGACY_ZIP, ARM_ZIP))
        self.assert_installed()

    def test_legacy_fallback_without_checksum(self):
        self.bundle(self.legacy)
        output = self.run_installer(assets=(LEGACY_ZIP,), checksums=False)
        self.assert_installed(LEGACY_ZIP, self.legacy)
        self.assertIn("publishes no checksum", output)
        self.assertFalse(self.app.exists())

    def test_legacy_fallback_refuses_existing_new_app(self):
        self.bundle(self.app)
        self.bundle(self.legacy)
        self.run_installer(assets=(LEGACY_ZIP,))
        self.assert_preserved(self.app, self.legacy)
        self.assertFalse(any(c[0] == "open" for c in self.calls))

    def test_custom_destination_never_migrates_sibling(self):
        self.bundle(self.legacy)
        self.run_installer(custom=self.app)
        self.assert_installed()
        self.assertTrue(self.legacy.exists())

    def test_custom_legacy_destination(self):
        self.bundle(self.app)
        self.run_installer(assets=(LEGACY_ZIP,), custom=self.legacy)
        self.assert_installed(LEGACY_ZIP, self.legacy)
        self.assertEqual((self.app / "Contents/MacOS/GrokMeter").read_text(), "existing GrokMeter")

    def test_custom_legacy_fallback_cannot_replace_renamed_new_bundle(self):
        binary = self.bundle(self.legacy, name="GrokMeter")
        self.run_installer(assets=(LEGACY_ZIP,), custom=self.legacy)
        self.assertNotEqual(self.result.returncode, 0)
        self.assertEqual(binary.read_text(), "existing GrokMeter")

    def test_custom_fallback_cannot_relabel_legacy(self):
        self.bundle(self.app)
        self.run_installer(assets=(LEGACY_ZIP,), custom=self.app)
        self.assert_preserved(self.app)

    def test_large_compact_release_via_stdin(self):
        self.run_installer(arch="x86_64", via_stdin=True, release_body="Release notes. " * 100000)
        self.assert_installed(INTEL_ZIP)

    def test_missing_release_tag(self):
        self.bundle(self.app)
        self.run_installer(tag=None)
        self.assert_preserved(self.app)

    def test_malformed_json(self):
        self.bundle(self.app)
        self.run_installer(raw_json='{"tag_name":"v0.11.0", BROKEN')
        self.assert_preserved(self.app)

    def test_unsafe_version(self):
        self.bundle(self.app)
        self.run_installer(tag="v../../escape")
        self.assert_preserved(self.app)

    def test_asset_decoys_do_not_match(self):
        self.bundle(self.app)
        release = {"tag_name": "v0.11.0", "assets": [
            {"name": "prefix" + ARM_ZIP, "browser_download_url": BASE_URL + ARM_ZIP},
            {"name": "GrokMeter-0X11X0.zip", "browser_download_url": BASE_URL + "GrokMeter-0X11X0.zip"}],
            "body": {"browser_download_url": BASE_URL + ARM_ZIP}}
        self.run_installer(release=release)
        self.assert_preserved(self.app)

    def test_duplicate_selected_asset(self):
        self.bundle(self.app)
        entry = {"name": ARM_ZIP, "browser_download_url": BASE_URL + ARM_ZIP}
        self.run_installer(release={"tag_name": "v0.11.0", "assets": [entry, entry]})
        self.assert_preserved(self.app)

    def test_duplicate_checksum(self):
        self.bundle(self.app)
        entry = {"name": ARM_ZIP + ".sha256", "browser_download_url": BASE_URL + ARM_ZIP + ".sha256"}
        self.run_installer(release={"tag_name": "v0.11.0", "assets": [
            {"name": ARM_ZIP, "browser_download_url": BASE_URL + ARM_ZIP}, entry, entry]})
        self.assert_preserved(self.app)

    def test_insecure_url(self):
        self.bundle(self.app)
        self.run_installer(release={"tag_name": "v0.11.0", "assets": [{"name": ARM_ZIP, "browser_download_url": "http://example.com/" + ARM_ZIP}]})
        self.assert_preserved(self.app)

    def test_legacy_repo_download_url(self):
        self.run_installer(release={"tag_name": "v0.11.0", "assets": [{"name": ARM_ZIP, "browser_download_url": BASE_URL.replace("GrokMeter", "CursorMeter") + ARM_ZIP}]})
        self.assert_installed()

    def test_architecture_rules(self):
        for translated, expected in (("", INTEL_ZIP), ("0", INTEL_ZIP), ("1", ARM_ZIP)):
            with self.subTest(translated=translated):
                self.run_installer(arch="x86_64", translated=translated)
                self.assert_installed(expected)

    def test_architecture_failures(self):
        self.bundle(self.app)
        for args in ({"arch": "riscv64"}, {"uname_status": 1}, {"arch": "x86_64", "sysctl_status": 1}, {"arch": "x86_64", "translated": "unexpected"}):
            with self.subTest(args=args):
                self.run_installer(**args)
                self.assert_preserved(self.app)

    def test_missing_intel_never_uses_arm(self):
        self.bundle(self.app)
        self.run_installer(arch="x86_64", assets=(ARM_ZIP,))
        self.assert_preserved(self.app)

    def test_checksum_failure(self):
        self.bundle(self.app)
        self.run_installer(corrupt=ARM_ZIP)
        self.assert_preserved(self.app)
        self.assertFalse(any(c[0] in ("mv", "open") for c in self.calls))

    def test_invalid_archive(self):
        self.bundle(self.app)
        (self.assets / ARM_ZIP).write_bytes(b"not an archive")
        self.run_installer()
        self.assert_preserved(self.app)

    def test_bad_payload_identity_or_executable(self):
        self.bundle(self.app)
        for options in ({"identity": "wrong.id"}, {"executable": "CursorMeter"}, {"payload_name": "CursorMeter"}):
            with self.subTest(options=options):
                self.archive(ARM_ZIP, **options)
                self.run_installer()
                self.assert_preserved(self.app)
                self.assertFalse(any(c[0] in ("mv", "open") for c in self.calls))

    def test_occupied_target_file(self):
        self.app.write_text("unrelated")
        self.run_installer()
        self.assertNotEqual(self.result.returncode, 0)
        self.assertEqual(self.app.read_text(), "unrelated")

    def test_occupied_target_symlink(self):
        self.app.symlink_to(self.root / "missing")
        self.run_installer()
        self.assertNotEqual(self.result.returncode, 0)
        self.assertTrue(self.app.is_symlink())

    def test_unknown_legacy_identity_prevents_all_moves(self):
        self.bundle(self.app)
        self.bundle(self.legacy, identity="unrelated.app")
        self.run_installer()
        self.assert_preserved(self.app, self.legacy)
        self.assertFalse(any(c[0] in ("mv", "open") for c in self.calls))

    def test_only_process_inside_replaced_bundle_is_terminated(self):
        target = self.process(self.legacy)
        unrelated = self.process(self.root / "Unrelated/CursorMeter.app")
        self.run_installer()
        self.assert_installed()
        self.assertIsNotNone(target.poll())
        self.assertIsNone(unrelated.poll())

    def test_undeclared_helper_inside_valid_bundle_survives(self):
        target = self.process(self.legacy)
        helper = self.launch_binary(self.legacy / "Contents/MacOS/UnverifiedHelper")
        self.run_installer()
        self.assert_installed()
        self.assertIsNotNone(target.poll())
        self.assertIsNone(helper.poll())

    def test_forward_migration_terminates_declared_new_name_in_old_bundle(self):
        target = self.launch_binary(self.bundle(self.legacy, name="GrokMeter"))
        self.run_installer()
        self.assert_installed()
        self.assertIsNotNone(target.poll())

    def test_relaunched_target_aborts_before_displacing_bundles(self):
        target = self.process(self.legacy)
        binary = self.legacy / "Contents/MacOS/CursorMeter"
        before = binary.read_bytes()
        marker = self.root / "relaunched-pid"
        def cleanup():
            if marker.exists():
                try:
                    os.kill(int(marker.read_text()), signal.SIGKILL)
                except ProcessLookupError:
                    pass
        self.addCleanup(cleanup)
        self.run_installer(relaunch_pid=target.pid, relaunch_executable=str(binary))
        self.assertTrue(marker.exists(), "relaunch race was not exercised")
        self.assertNotEqual(self.result.returncode, 0)
        self.assertEqual(binary.read_bytes(), before)
        self.assertFalse(self.app.exists())
        self.assertFalse(any(c[0] in ("mv", "open") for c in self.calls))

    def test_process_from_absent_target_is_not_terminated(self):
        process = self.process(self.legacy)
        self.legacy.rename(self.root / "Moved elsewhere.app")
        self.run_installer()
        self.assert_installed()
        self.assertIsNone(process.poll())

    def test_custom_does_not_terminate_sibling_process(self):
        sibling = self.process(self.legacy)
        self.run_installer(custom=self.app)
        self.assert_installed()
        self.assertIsNone(sibling.poll())

    def test_all_targets_validated_before_termination(self):
        process = self.process(self.app)
        self.bundle(self.legacy, identity="wrong.id")
        self.run_installer()
        self.assertNotEqual(self.result.returncode, 0)
        self.assertIsNone(process.poll())

    def test_termination_timeout_preserves_bundles(self):
        process = self.process(self.legacy, ignore_term=True)
        before = (self.legacy / "Contents/MacOS/CursorMeter").read_bytes()
        self.run_installer()
        self.assertNotEqual(self.result.returncode, 0)
        self.assertIsNone(process.poll())
        self.assertEqual((self.legacy / "Contents/MacOS/CursorMeter").read_bytes(), before)
        self.assertFalse(self.app.exists())

    def test_process_exit_race_is_not_install_failure(self):
        process = self.process(self.legacy)
        self.run_installer(exit_race=process.pid)
        self.assert_installed()

    def test_move_failures_restore_both_bundles(self):
        self.bundle(self.app)
        self.bundle(self.legacy)
        for failed_move in (1, 2, 3):
            with self.subTest(failed_move=failed_move):
                (self.root / "move-count").unlink(missing_ok=True)
                self.run_installer(fail_moves=[failed_move])
                self.assert_preserved(self.app, self.legacy)
                self.assertFalse(list(self.install_dir.glob(".grokmeter-install-*")))

    def test_completed_move_reporting_failure_restores_both_bundles(self):
        self.bundle(self.app)
        self.bundle(self.legacy)
        for completed_move in (1, 2, 3):
            with self.subTest(completed_move=completed_move):
                (self.root / "move-count").unlink(missing_ok=True)
                self.run_installer(error_after_moves=[completed_move])
                self.assert_preserved(self.app, self.legacy)
                self.assertFalse(list(self.install_dir.glob(".grokmeter-install-*")))

    def test_new_occupant_after_validation_is_preserved(self):
        self.run_installer(race_on_ps=2, race_target=str(self.app))
        self.assertNotEqual(self.result.returncode, 0)
        self.assertEqual(self.app.read_text(), "unrelated entrant")
        self.assertFalse(any(c[0] in ("mv", "open") for c in self.calls))

    def test_replaced_target_after_validation_is_preserved(self):
        self.bundle(self.app)
        self.run_installer(race_on_ps=2, race_target=str(self.app))
        self.assertNotEqual(self.result.returncode, 0)
        self.assertEqual(self.app.read_text(), "unrelated entrant")
        self.assertEqual((self.root / "race-original/Contents/MacOS/GrokMeter").read_text(), "existing GrokMeter")
        self.assertFalse(any(c[0] in ("mv", "open") for c in self.calls))

    def test_target_changed_during_displacement_is_restored(self):
        self.bundle(self.app)
        self.run_installer(race_on_move=1, race_target=str(self.app))
        self.assertNotEqual(self.result.returncode, 0)
        self.assertEqual(self.app.read_text(), "unrelated entrant")
        self.assertEqual((self.root / "race-original/Contents/MacOS/GrokMeter").read_text(), "existing GrokMeter")
        self.assertFalse(any(c[0] == "open" for c in self.calls))
        self.assertFalse(list(self.install_dir.glob(".grokmeter-install-*")))

    def assert_entrant_and_backup_preserved(self, kind):
        self.assertNotEqual(self.result.returncode, 0)
        if kind == "file":
            self.assertEqual(self.app.read_text(), "unrelated entrant")
        else:
            self.assertEqual((self.app / "entrant-marker").read_text(), "unrelated entrant")
            self.assertEqual([p.name for p in self.app.iterdir()], ["entrant-marker"])
            self.assertEqual(self.app.is_symlink(), kind == "symlink")
        retained = list(self.install_dir.glob(".grokmeter-install-*"))
        self.assertEqual(len(retained), 1)
        self.assertTrue(any(p.read_text() == "existing GrokMeter" for p in retained[0].rglob("Contents/MacOS/GrokMeter")))
        self.assertIn(str(retained[0]), self.result.stdout + self.result.stderr)

    def test_new_entrants_during_placement_are_preserved(self):
        for kind in ("file", "directory", "symlink"):
            with self.subTest(kind=kind):
                # Each race needs its own complete installation transaction.
                fixture = InstallerTests()
                fixture.setUp()
                try:
                    fixture.bundle(fixture.app)
                    fixture.run_installer(race_on_move=2, race_target=str(fixture.app), race_kind=kind)
                    fixture.assert_entrant_and_backup_preserved(kind)
                    self.assertFalse(any(c[0] == "open" for c in fixture.calls))
                finally:
                    fixture.doCleanups()

    def test_replaced_new_bundle_before_success_preserves_entrant(self):
        self.bundle(self.app)
        self.run_installer(race_after_open=True, race_target=str(self.app))
        self.assert_entrant_and_backup_preserved("file")

    def test_new_entrant_during_restore_keeps_backup(self):
        self.bundle(self.app)
        self.run_installer(open_status=1, race_on_move=4, race_target=str(self.app), race_kind="directory")
        self.assert_entrant_and_backup_preserved("directory")

    def test_launch_failure_restores_both_without_nesting(self):
        self.bundle(self.app)
        self.bundle(self.legacy)
        self.run_installer(open_status=1)
        self.assert_preserved(self.app, self.legacy)
        self.assertFalse(list(self.install_dir.glob(".grokmeter-install-*")))

    def test_launch_failure_on_legacy_only_removes_new_app(self):
        self.bundle(self.legacy)
        self.run_installer(open_status=1)
        self.assert_preserved(self.legacy)
        self.assertFalse(self.app.exists())

    def test_restore_failure_retains_backup_and_prints_recovery_path(self):
        self.bundle(self.app)
        output = self.run_installer(open_status=1, fail_moves=[4])
        self.assertNotEqual(self.result.returncode, 0)
        retained = list(self.install_dir.glob(".grokmeter-install-*"))
        self.assertEqual(len(retained), 1, output)
        backup = list(retained[0].rglob("Contents/MacOS/GrokMeter"))
        self.assertTrue(any(p.read_text() == "existing GrokMeter" for p in backup))
        self.assertIn(str(retained[0]), output)
        self.assertFalse(self.app.exists())

    def test_signal_after_displacement_rolls_back(self):
        self.bundle(self.app)
        self.run_installer(signal_after_move=1)
        self.assert_preserved(self.app)


if __name__ == "__main__":
    unittest.main()
