"""Opt-in real release archive installation, isolated from live settings and auth.

CM_INSTALLER_PACKAGE=/absolute/GrokMeter-<version>.zip python3 -m unittest \
    discover -s Scripts/tests -p 'test_install*.py'

Only HTTP and LaunchServices are replaced. The launch wrapper invokes the
packaged binary's bounded, isolated --release-smoke-test mode.
"""

import hashlib
import json
import os
from pathlib import Path
import plistlib
import shutil
import sys
import unittest
import zipfile

try:
    from . import test_install as fixture_module
except ImportError:
    import test_install as fixture_module


@unittest.skipUnless(sys.platform == "darwin" and os.environ.get("CM_INSTALLER_PACKAGE"),
                     "set CM_INSTALLER_PACKAGE to a real native GrokMeter release archive")
class PackagedInstallerTests(unittest.TestCase):
    def setUp(self):
        self.fixture = fixture_module.InstallerTests()
        self.fixture.setUp()
        self.addCleanup(self.fixture.doCleanups)
        self.package = Path(os.environ["CM_INSTALLER_PACKAGE"]).resolve()
        shutil.copyfile(self.package, self.fixture.assets / self.package.name)
        with zipfile.ZipFile(self.package) as archive:
            self.info = plistlib.loads(archive.read("GrokMeter.app/Contents/Info.plist"))
            self.binary_hash = hashlib.sha256(archive.read("GrokMeter.app/Contents/MacOS/GrokMeter")).hexdigest()
        expected = Path(str(self.package) + ".sha256").read_text().split()[0]
        self.assertEqual(hashlib.sha256(self.package.read_bytes()).hexdigest(), expected)

    def install(self, **config):
        return self.fixture.run_installer(
            assets=(self.package.name,), tag="v" + self.info["CFBundleShortVersionString"],
            arch="x86_64" if self.package.name.endswith("-x86_64.zip") else "arm64",
            smoke_runner=str(Path(__file__).resolve().parents[1]), **config)

    def assert_real_install(self):
        self.assertEqual(self.fixture.result.returncode, 0, self.fixture.result.stdout + self.fixture.result.stderr)
        binary = self.fixture.app / "Contents/MacOS/GrokMeter"
        self.assertEqual(hashlib.sha256(binary.read_bytes()).hexdigest(), self.binary_hash)
        report = json.loads((self.fixture.root / "smoke-report.json").read_text())
        self.assertEqual(report["status"], "passed", report)
        self.assertEqual(report["completion"]["completedRefreshes"], 2)
        self.assertFalse(list(self.fixture.install_dir.glob(".grokmeter-install-*")))

    def test_real_archive_fresh_install(self):
        self.install()
        self.assert_real_install()

    def test_real_archive_migrates_legacy(self):
        self.fixture.bundle(self.fixture.legacy)
        self.install()
        self.assert_real_install()
        self.assertFalse(self.fixture.legacy.exists())

    def test_real_archive_launch_failure_restores_legacy(self):
        self.fixture.bundle(self.fixture.legacy)
        self.install(open_status=1)
        self.fixture.assert_preserved(self.fixture.legacy)
        self.assertFalse(self.fixture.app.exists())


if __name__ == "__main__":
    unittest.main()
