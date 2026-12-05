"""Build Update-ForeverAddons.zip: the family installer plus a copy of each addon.

Usage: python scripts/build_bundle.py <Wayflare checkout> <RealmPulse checkout> <Coinwise checkout> <Packwise checkout> [output]

Each addon is packaged with its own scripts/package.py, so the bundle always
holds exactly what that addon ships on its own.
"""
from pathlib import Path
import re
import subprocess
import sys
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED

ADDONS = ["Wayflare", "RealmPulse", "Coinwise", "Packwise"]
INSTALLER_FILES = ["Update Forever Addons.cmd", "Update-ForeverAddons.ps1", "README.txt"]

root = Path(__file__).resolve().parents[1]
if len(sys.argv) not in (len(ADDONS) + 1, len(ADDONS) + 2):
    raise SystemExit(__doc__)
checkouts = dict(zip(ADDONS, (Path(p).resolve() for p in sys.argv[1:len(ADDONS) + 1])))
destination = Path(sys.argv[len(ADDONS) + 1]).resolve() if len(sys.argv) == len(ADDONS) + 2 else root / "dist" / "Update-ForeverAddons.zip"
destination.parent.mkdir(parents=True, exist_ok=True)


def toc_version(text):
    return re.search(r"^## Version: (\d+\.\d+\.\d+)\s*$", text, re.MULTILINE).group(1)


with ZipFile(destination, "w") as archive:
    for name in INSTALLER_FILES:
        archive.writestr(ZipInfo(name), (root / "installer" / name).read_bytes(), compress_type=ZIP_DEFLATED)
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
