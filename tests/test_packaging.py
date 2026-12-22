import os, plistlib, subprocess, sys, tempfile, unittest, zipfile
from pathlib import Path
SCRIPT = Path(__file__).resolve().parents[1] / "scripts" / "verify_ipa.py"
class PackagingTest(unittest.TestCase):
    def make(self, ident="org.personal.zwei.psp", rom=False):
        fp = Path(self.tmp.name) / "sample.ipa"
        with zipfile.ZipFile(fp, "w") as z:
            p = "Payload/PPSSPP.app/"
            z.writestr(p+"Info.plist", plistlib.dumps({"CFBundleIdentifier":ident, "CFBundleDisplayName":"Zwei Offline", "CFBundleExecutable":"PPSSPP"}))
            z.writestr(p+"PPSSPP", b"fixture not executable")
            z.writestr(p+"PPSSPP-LICENSE.txt", "fixture")
            if rom: z.writestr(p+"Zwei.iso", "fixture not a game")
        return subprocess.run([sys.executable, str(SCRIPT), str(fp)], capture_output=True).returncode
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
    def tearDown(self):
        self.tmp.cleanup()
    def test_valid(self):
        self.assertEqual(self.make(), 0)
    def test_wrong_bundle(self):
        self.assertNotEqual(self.make(ident="wrong"), 0)
    def test_game_file_rejected(self):
        self.assertNotEqual(self.make(rom=True), 0)
if __name__ == "__main__":
    unittest.main()
