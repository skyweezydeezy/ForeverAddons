"""Clone every GitHub addon in addons.json into <folder>/<Name>.

Usage: python scripts/checkout_addons.py <folder>
"""
from pathlib import Path
import subprocess
import sys

from manifest import load, github_addons

if len(sys.argv) != 2:
    raise SystemExit(__doc__)
folder = Path(sys.argv[1]).resolve()
folder.mkdir(parents=True, exist_ok=True)
for addon in github_addons(load()):
    target = folder / addon["name"]
    if target.exists():
        print(f"{addon['name']} already checked out")
        continue
    subprocess.run(["git", "clone", "--depth", "1", f"https://github.com/{addon['repo']}.git", str(target)], check=True)
