"""Read and check addons.json, the one list of addons the family ships.

The PowerShell updater, scripts/build_bundle.py, scripts/stage_setup.py and
scripts/checkout_addons.py all read this file. The updater applies the same
rules before it trusts a list it downloads.

Run it directly to check the file, including that "updater.version" matches
$UpdaterVersion in installer/Update-WoWAddOns.ps1:

    python scripts/manifest.py
"""
from pathlib import Path
import json
import re

ROOT = Path(__file__).resolve().parents[1]
MANIFEST = ROOT / "addons.json"
UPDATER = ROOT / "installer" / "Update-WoWAddOns.ps1"
SCHEMA = 1

NAME = re.compile(r"[A-Za-z][A-Za-z0-9]{0,39}")
REPO = re.compile(r"skyweezydeezy/[A-Za-z0-9._-]+")
ZIP = re.compile(r"([A-Za-z0-9_-]+/)*[A-Za-z0-9_-]+(-\{version\})?\.zip")
FILE = re.compile(r"[A-Za-z0-9_][A-Za-z0-9_.-]*")
VERSION = re.compile(r"\d+\.\d+\.\d+")


def load(path=MANIFEST):
    data = json.loads(Path(path).read_text(encoding="utf-8"))
    check(data)
    return data


def check(data):
    def fail(message):
        raise SystemExit(f"addons.json: {message}")

    if data.get("schema") != SCHEMA:
        fail(f"schema must be {SCHEMA}")
    if not VERSION.fullmatch(str(data.get("updater", {}).get("version", ""))):
        fail("updater.version must look like 1.2.3")
    addons = data.get("addons")
    if not isinstance(addons, list) or not addons:
        fail("addons must be a non-empty list")
    names = [addon.get("name") for addon in addons]
    if len(set(names)) != len(names):
        fail("addon names must be unique")
    for addon in addons:
        name = addon.get("name", "")
        if not NAME.fullmatch(name):
            fail(f"bad addon name {name!r}")
        if not str(addon.get("description", "")).strip():
            fail(f"{name} needs a description")
        source = addon.get("source")
        if source == "questiedb":
            if name != "QuestieDB":
                fail("only QuestieDB can use the questiedb source")
        elif source == "github":
            if not REPO.fullmatch(addon.get("repo", "")):
                fail(f"{name}: repo must be skyweezydeezy/<name>")
            if not ZIP.fullmatch(addon.get("zip", "")) or ".." in addon["zip"]:
                fail(f"{name}: zip must be a path like downloads/{name}-{{version}}.zip")
        else:
            fail(f"{name}: source must be github or questiedb")
        for needed in addon.get("needs", []):
            if needed not in names:
                fail(f"{name} needs {needed}, which isn't in the list")
        for extra in addon.get("ignore", []):
            if not FILE.fullmatch(extra):
                fail(f"{name}: bad ignore entry {extra!r}")


def github_addons(data):
    return [addon for addon in data["addons"] if addon["source"] == "github"]


if __name__ == "__main__":
    data = load()
    script = UPDATER.read_text(encoding="utf-8")
    match = re.search(r"^\$UpdaterVersion = \[version\]'(\d+\.\d+\.\d+)'", script, re.MULTILINE)
    if not match:
        raise SystemExit("Update-WoWAddOns.ps1 has no $UpdaterVersion line")
    if match.group(1) != data["updater"]["version"]:
        raise SystemExit(f"addons.json says updater {data['updater']['version']} but "
                         f"Update-WoWAddOns.ps1 is {match.group(1)}. Bump both together.")
    if not script.rstrip().endswith("# End of Update-WoWAddOns.ps1"):
        raise SystemExit("Update-WoWAddOns.ps1 must end with '# End of Update-WoWAddOns.ps1'")
    print(f"addons.json OK: {len(data['addons'])} addons, updater {match.group(1)}")
