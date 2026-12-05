"""Source tree, distribution content, and deterministic package checks."""
import hashlib
import importlib.util
import json
from pathlib import Path
import tempfile
import unittest
import xml.etree.ElementTree as ET
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
PACKAGE = ROOT / "plasmoid"
SPEC = importlib.util.spec_from_file_location("plasmoid_build", ROOT / "scripts/build.py")
BUILD = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(BUILD)


class PackageTests(unittest.TestCase):
    def test_metadata_and_config_parse(self):
        metadata = json.loads((PACKAGE / "metadata.json").read_text(encoding="utf-8"))
        self.assertEqual(metadata["KPackageStructure"], "Plasma/Applet")
        self.assertEqual(metadata["KPlugin"]["Id"], "com.quietpaper.prayertimes")
        self.assertEqual(metadata["KPlugin"]["Name"], "Plasma Prayer Times")
        self.assertRegex(metadata["KPlugin"]["Version"], r"^\d+\.\d+\.\d+$")
        self.assertTrue((PACKAGE / "contents/ui/main.qml").is_file())
        self.assertTrue((PACKAGE / "contents/ui/PrayerLogic.js").is_file())
        self.assertEqual(ET.parse(PACKAGE / "contents/config/main.xml").getroot().tag.split('}')[-1], "kcfg")

    def test_distribution_contains_only_installable_files(self):
        with tempfile.TemporaryDirectory() as tmp:
            output = BUILD.build(dist_dir=Path(tmp))
            with ZipFile(output) as archive:
                self.assertIsNone(archive.testzip())
                expected = {
                    path.relative_to(PACKAGE).as_posix(): path.read_bytes()
                    for path in PACKAGE.rglob('*') if path.is_file()
                }
                self.assertEqual(set(archive.namelist()), set(expected))
                for name, contents in expected.items():
                    self.assertEqual(archive.read(name), contents, name)
                self.assertNotIn("README.md", archive.namelist())

    def test_build_is_reproducible(self):
        with tempfile.TemporaryDirectory() as first, tempfile.TemporaryDirectory() as second:
            a = BUILD.build(dist_dir=Path(first))
            b = BUILD.build(dist_dir=Path(second))
            self.assertEqual(hashlib.sha256(a.read_bytes()).digest(),
                             hashlib.sha256(b.read_bytes()).digest())


if __name__ == "__main__":
    unittest.main()
