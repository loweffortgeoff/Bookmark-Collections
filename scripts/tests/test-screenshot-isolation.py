#!/usr/bin/env python3
"""Exercise the Mac preflight without opening an app. Run after screenshots.sh setup mac."""
from pathlib import Path
import plistlib
import shutil
import subprocess
import sys
import tempfile
import unittest

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "screenshots"))
import prepare

WORK = prepare.REPO / "build/Screenshots.noindex"
APP = WORK / "mac/dd/Build/Products/Debug/Tucked Screenshots.app"


class ScreenshotIsolation(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.folder = Path(temp.name)

    def verify(self, app):
        return subprocess.run([WORK / "MacWindow", app, "--verify"], capture_output=True).returncode

    def test_changed_graph_stops_preparation(self):
        relative = Path("BookmarkCollections.xcodeproj/project.pbxproj")
        project = self.folder / relative
        project.parent.mkdir()
        project.write_text((prepare.REPO / relative).read_text().replace("Embed Foundation Extensions", "Other"))
        with self.assertRaisesRegex(SystemExit, "Embed Foundation Extensions"):
            prepare.isolate_mac(self.folder)

    def test_signed_product_and_seed(self):
        self.assertEqual(self.verify(APP), 0)
        resources = APP / "Contents/Resources"
        self.assertEqual((resources / "Capture.json").read_bytes(), (prepare.SEED / "Capture.json").read_bytes())
        # Xcode can re-encode the plist. Compare the decoded preview bytes.
        self.assertEqual(plistlib.loads((resources / "Previews.plist").read_bytes()),
                         plistlib.loads((prepare.SEED / "Previews.plist").read_bytes()))

    def test_rejects_unsafe_products(self):
        for change in ("signature", "extension", "entitlement", "scheme", "shortcuts"):
            with self.subTest(change=change):
                app = self.folder / (change + ".app")
                shutil.copytree(APP, app, symlinks=True)
                contents = app / "Contents"
                if change == "signature":
                    (contents / "Resources/Capture.json").write_text("altered")
                elif change == "extension":
                    (contents / "PlugIns/Unexpected.appex").mkdir(parents=True)
                elif change == "shortcuts":
                    (contents / "Resources/Metadata.appintents").mkdir()
                elif change == "entitlement":
                    entitlements = self.folder / "incorrect.plist"
                    entitlements.write_bytes(plistlib.dumps({
                        "com.apple.security.app-sandbox": True,
                        "com.apple.security.files.user-selected.read-write": True,
                        "com.apple.security.application-groups": ["group.com.loweffortapps.BookmarkCollections.Testing"],
                    }))
                    subprocess.run(["codesign", "--force", "-s", "-", "--entitlements", entitlements, app], check=True)
                    subprocess.run(["codesign", "--verify", "--strict", app], check=True)
                elif change == "scheme":
                    info = contents / "Info.plist"
                    data = plistlib.loads(info.read_bytes())
                    data["CFBundleURLTypes"][0]["CFBundleURLSchemes"].append("com.loweffortapps.tucked.testing")
                    info.write_bytes(plistlib.dumps(data))
                self.assertNotEqual(self.verify(app), 0)


if __name__ == "__main__":
    unittest.main()
