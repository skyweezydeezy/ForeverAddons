"""Stage the addons in addons.json for the setup wizard.

Usage: python scripts/stage_setup.py <folder>

<folder> holds a checkout of each GitHub addon in addons.json, named after it
(scripts/checkout_addons.py makes one). Each addon's own package is unpacked
into build/addons/<Name>, and build/setup-addons.iss is written with the
wizard's component, cleanup and file lines, plus build/setup-names.iss with the
addon names. setup/WoW-AddOns.iss includes both.
"""
from pathlib import Path
import shutil
import subprocess
import sys
from zipfile import ZipFile

from manifest import load, github_addons

root = Path(__file__).resolve().parents[1]
if len(sys.argv) != 2:
    raise SystemExit(__doc__)
folder = Path(sys.argv[1]).resolve()
data = load()
staging = root / "build" / "addons"
shutil.rmtree(staging, ignore_errors=True)
staging.mkdir(parents=True)
for addon in github_addons(data):
    name = addon["name"]
    script = folder / name / "scripts" / "package.py"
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


def inno(text):
    return text.replace('"', '""').replace("{", "{{")


shipped = [addon["name"] for addon in github_addons(data)]
listed = ", ".join(shipped[:-1]) + " and " + shipped[-1] if len(shipped) > 1 else shipped[0]
HEADER = "; Written by scripts/stage_setup.py from addons.json. Don't edit by hand."
(root / "build" / "setup-names.iss").write_text(f'{HEADER}\n#define AddonNames "{listed}"\n', encoding="utf-8")
lines = [HEADER, "", "[Components]"]
for addon in data["addons"]:
    lines.append(f'Name: "{addon["name"].lower()}"; Description: "{inno(addon["description"])}"; Types: full')
lines += ["", "[InstallDelete]",
          "; Replace each selected addon cleanly. Settings live in the WTF folder and are not touched."]
for name in shipped:
    lines.append(f'Type: filesandordirs; Name: "{{app}}\\Interface\\AddOns\\{name}"; Components: {name.lower()}')
lines += ["", "[Files]"]
for name in shipped:
    lines.append(f'Source: "..\\build\\addons\\{name}\\*"; DestDir: "{{app}}\\Interface\\AddOns\\{name}"; '
                 f"Components: {name.lower()}; Flags: recursesubdirs ignoreversion")
(root / "build" / "setup-addons.iss").write_text("\n".join(lines) + "\n", encoding="utf-8")
print("wrote build/setup-addons.iss and build/setup-names.iss")
