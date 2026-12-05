"""Unpack each addon's own package into build/addons/<Name> for the setup wizard.

Usage: python scripts/stage_setup.py <Wayflare checkout> <RealmPulse checkout> <Coinwise checkout> <Stashwise checkout>
"""
from pathlib import Path
import shutil
import subprocess
import sys
from zipfile import ZipFile

ADDONS = ["Wayflare", "RealmPulse", "Coinwise", "Stashwise"]

root = Path(__file__).resolve().parents[1]
if len(sys.argv) != len(ADDONS) + 1:
    raise SystemExit(__doc__)
staging = root / "build" / "addons"
shutil.rmtree(staging, ignore_errors=True)
staging.mkdir(parents=True)
for name, checkout in zip(ADDONS, (Path(p).resolve() for p in sys.argv[1:len(ADDONS) + 1])):
    script = checkout / "scripts" / "package.py"
    if not script.is_file():
        raise SystemExit(f"{name} has no scripts/package.py on this branch. Merge its family packaging PR first.")
    built = subprocess.run([sys.executable, str(script)],
                           check=True, capture_output=True, text=True).stdout.strip().splitlines()[-1]
    with ZipFile(built) as package:
        names = package.namelist()
        if any(not entry.startswith(f"{name}/") or ".." in entry.split("/") for entry in names):
            raise SystemExit(f"{name} package has unexpected paths")
        package.extractall(staging)
    print(f"staged {name}")
