"""Print the official QuestieDB Forever release as Inno Setup defines.

Reads the latest release from the GitHub API and prints three lines for
GITHUB_ENV: QDB_VERSION, QDB_URL and QDB_SHA256. Fails unless the release has
exactly one QuestieDB-<version>-Forever.zip asset with a published SHA-256 digest.
"""
import json
import os
import re
import urllib.request

request = urllib.request.Request("https://api.github.com/repos/Questie/QuestieDB/releases/latest",
                                 headers={"Accept": "application/vnd.github+json"})
if os.environ.get("GH_TOKEN"):
    request.add_header("Authorization", f"Bearer {os.environ['GH_TOKEN']}")
release = json.load(urllib.request.urlopen(request))
match = re.fullmatch(r"v(\d+\.\d+\.\d+)", release["tag_name"])
if not match:
    raise SystemExit(f"Unexpected QuestieDB tag {release['tag_name']!r}")
version = match.group(1)
name = f"QuestieDB-{version}-Forever.zip"
url = f"https://github.com/Questie/QuestieDB/releases/download/v{version}/{name}"
assets = [a for a in release["assets"] if a["name"] == name and a["browser_download_url"] == url]
digest = assets[0].get("digest") or "" if len(assets) == 1 else ""
if not re.fullmatch(r"sha256:[0-9a-f]{64}", digest):
    raise SystemExit("The official QuestieDB Forever ZIP or its SHA-256 digest was not found.")
print(f"QDB_VERSION={version}")
print(f"QDB_URL={url}")
print(f"QDB_SHA256={digest[7:]}")
