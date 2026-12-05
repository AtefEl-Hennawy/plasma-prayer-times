#!/usr/bin/env python3
"""Build an installable .plasmoid from the repository's unmodified package tree.

Uses only Python's standard library. ZIP timestamps and member order are fixed
so rebuilding an unchanged commit creates an identical artifact.
"""
import argparse
import json
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

ROOT = Path(__file__).resolve().parent.parent
PACKAGE = ROOT / "plasmoid"
DIST = ROOT / "dist"


def build(package_dir: Path = PACKAGE, dist_dir: Path = DIST) -> Path:
    metadata = json.loads((package_dir / "metadata.json").read_text(encoding="utf-8"))
    assert metadata["KPackageStructure"] == "Plasma/Applet", "Expected Plasma/Applet package"
    version = metadata["KPlugin"]["Version"]
    assert version and all(c.isdigit() or c == "." for c in version), "Unsafe version"
    assert (package_dir / "contents/ui/main.qml").is_file(), "Missing UI entry point"
    assert (package_dir / "contents/ui/PrayerLogic.js").is_file(), "Missing event logic"
    output = dist_dir / ("plasma-prayer-times-v" + version + ".plasmoid")
    dist_dir.mkdir(parents=True, exist_ok=True)

    # Only files under plasmoid/ are shipped; documentation and tests are not.
    paths = sorted(p for p in package_dir.rglob("*") if p.is_file())
    with ZipFile(output, "w") as archive:
        for path in paths:
            rel = path.relative_to(package_dir).as_posix()
            info = ZipInfo(rel, date_time=(2020, 1, 1, 0, 0, 0))
            info.compress_type = ZIP_DEFLATED
            info.external_attr = 0o644 << 16
            archive.writestr(info, path.read_bytes(), compresslevel=9)
    return output


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output-dir", type=Path, default=DIST)
    args = parser.parse_args()
    output = build(dist_dir=args.output_dir)
    print(f"Built {output} ({output.stat().st_size} bytes)")


if __name__ == "__main__":
    main()
