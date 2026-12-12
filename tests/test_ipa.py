import plistlib
import sys
import tempfile
import unittest
import zipfile
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "lib"))
from ipa import validate

class IPATests(unittest.TestCase):
    def test_valid(self):
        with tempfile.TemporaryDirectory() as tmp:
            p=Path(tmp)/"app.ipa"
            with zipfile.ZipFile(p,"w") as z:
                z.writestr("Payload/Test.app/Info.plist",plistlib.dumps({"CFBundleIdentifier":"org.example.test","CFBundleExecutable":"Test"}))
            self.assertEqual(validate(p)["CFBundleIdentifier"],"org.example.test")
    def test_missing_metadata(self):
        with tempfile.TemporaryDirectory() as tmp:
            p=Path(tmp)/"bad.ipa"
            with zipfile.ZipFile(p,"w") as z:z.writestr("anything","not an app")
            with self.assertRaises(ValueError):validate(p)
    def test_not_zip(self):
        with tempfile.TemporaryDirectory() as tmp:
            p=Path(tmp)/"bad.ipa";p.write_text("not a zip")
            with self.assertRaises(zipfile.BadZipFile):validate(p)

if __name__=="__main__":unittest.main()
