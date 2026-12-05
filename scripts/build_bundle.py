"""Build Update-WoW-AddOns.zip: the family updater plus a copy of each addon.

Usage: python scripts/build_bundle.py <folder> [output]

<folder> holds a checkout of each GitHub addon in addons.json, named after it
(scripts/checkout_addons.py makes one). Each addon is packaged with its own
scripts/package.py, so the bundle always holds exactly what that addon ships on
its own. addons.json goes in too, so the updater still works offline.
"""
from pathlib import Path
import re
import subprocess
import sys
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED

from manifest import MANIFEST, load, github_addons

INSTALLER_FILES = ["Update WoW AddOns.cmd", "Update-WoWAddOns.ps1", "README.txt"]

root = Path(__file__).resolve().parents[1]
if len(sys.argv) not in (2, 3):
    raise SystemExit(__doc__)
folder = Path(sys.argv[1]).resolve()
checkouts = {addon["name"]: folder / addon["name"] for addon in github_addons(load())}
destination = Path(sys.argv[2]).resolve() if len(sys.argv) == 3 else root / "dist" / "Update-WoW-AddOns.zip"
destination.parent.mkdir(parents=True, exist_ok=True)


def toc_version(text):
    return re.search(r"^## Version: (\d+\.\d+\.\d+)\s*$", text, re.MULTILINE).group(1)


with ZipFile(destination, "w") as archive:
    for name in INSTALLER_FILES:
        archive.writestr(ZipInfo(name), (root / "installer" / name).read_bytes(), compress_type=ZIP_DEFLATED)
    archive.writestr(ZipInfo("addons.json"), MANIFEST.read_bytes(), compress_type=ZIP_DEFLATED)
    for name, checkout in checkouts.items():
        script = checkout / "scripts" / "package.py"
        if not script.is_file():
            raise SystemExit(f"{name} has no scripts/package.py on this branch. Merge its family packaging PR first.")
        built = subprocess.run([sys.executable, str(script)],
                               check=True, capture_output=True, text=True).stdout.strip().splitlines()[-1]
        package = Path(built)
        with ZipFile(package) as addon:
            entries = addon.namelist()
            stray = [entry for entry in entries if not entry.startswith(f"{name}/")]
            if stray:
                raise SystemExit(f"{name} package has files outside {name}/: {stray}")
            version = toc_version(addon.read(f"{name}/{name}.toc").decode("utf-8"))
        archive.writestr(ZipInfo(f"addons/{name}-{version}.zip"), package.read_bytes(), compress_type=ZIP_DEFLATED)
        print(f"bundled {name} {version}")
print(destination)
