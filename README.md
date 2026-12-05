# WoW AddOns by SWD

Four small addons for World of Warcraft: Forever (interface 16001). Each one works on its own, and they're built to sit side by side without getting in each other's way.

| Addon | What it does | Needs |
| --- | --- | --- |
| [**Wayflare**](https://github.com/skyweezydeezy/Wayflare) | Search NPCs and show them on the World Map | [QuestieDB for Forever](https://github.com/Questie/QuestieDB/releases/latest) for its NPC data |
| [**RealmPulse**](https://github.com/skyweezydeezy/RealmPulse) | A movable latency light | Nothing |
| [**Coinwise**](https://github.com/skyweezydeezy/Coinwise) | Decides what to vendor, auction or keep, then sells it | Nothing |
| [**Packwise**](https://github.com/skyweezydeezy/Packwise) | All your bags in one window, split into Auction, Vendor and Keep by value | Nothing; uses Coinwise for prices when installed |

## Install all of them (Windows)

[**Download WoW-AddOns-Setup.exe**](https://github.com/skyweezydeezy/WoW-AddOns/releases/latest/download/WoW-AddOns-Setup.exe)

1. Close WoW and double-click **WoW-AddOns-Setup.exe**.
2. Check that it found your `_forever_` folder, pick the addons you want (all are ticked), and click **Install**.
3. To update later, download and run the newest setup. Your settings stay put, because they live in the WTF folder, which the setup never touches.

The setup includes Wayflare, RealmPulse, Coinwise and Packwise. It doesn't include QuestieDB: if you leave QuestieDB ticked, the setup downloads the official Forever release and checks it against the SHA-256 digest published with it. You can uninstall from Windows **Settings > Apps**. Uninstalling leaves QuestieDB in place.

Windows may say "Windows protected your PC" because the setup isn't code-signed. Click **More info**, then **Run anyway**.

### Auto-updater (advanced)

[Update-WoW-AddOns.zip](https://github.com/skyweezydeezy/WoW-AddOns/releases/latest/download/Update-WoW-AddOns.zip) is a PowerShell script you run on demand. Extract it, close WoW, and double-click **Update WoW AddOns.cmd**. Each run reads the addon list in [`addons.json`](addons.json), installs any addon it doesn't have yet, only replaces an addon when a newer version is out, and replaces itself when a newer updater is published. You only download it once. (Copies from before updater 2.0.0 can't update themselves, so download it one more time to get there.)

## Install just one

Each addon's own page has a drag-and-drop ZIP. Copy the folder inside it into `World of Warcraft\_forever_\Interface\AddOns`.

## How the family fits together

- Every addon has its own folder, TOC and SavedVariables, and only creates globals that start with its own name.
- None of them depends on another. Wayflare's only dependency, QuestieDB, is optional: without it Wayflare still loads and tells you what to install. Packwise reads Coinwise's decisions through `CoinwiseAPI` when Coinwise is installed, and sorts on its own when it isn't.
- Their minimap buttons start at different spots on the minimap rim. Packwise has none: it opens wherever your bags do.
- Each addon repo has `scripts/package.py`, which builds its ZIP with everything under one top-level folder named after the addon.

## Adding an addon to the family

Add one entry to [`addons.json`](addons.json): its name, `skyweezydeezy/<repo>`, the ZIP path inside that repo (`{version}` is filled in from its TOC) and a one-line description. The updater, the setup and the bundle all read that list, so the next run of the updater installs the new addon for everyone.

When you change `installer/Update-WoWAddOns.ps1`, raise `$UpdaterVersion` at its top and `updater.version` in `addons.json` to the same number, so existing copies replace themselves. `python scripts/manifest.py` checks the list and that the two numbers match; the **Build bundle** action runs it too.

## Building the downloads

The **Build bundle** GitHub Action builds both downloads from each addon's `main` branch on every push. Push a tag such as `v2026.12.1` to publish them as a release, which is what the download links above point to.

- `scripts/checkout_addons.py addons` clones every addon in `addons.json` into `addons/`.
- `WoW-AddOns-Setup.exe` is built with [Inno Setup](https://jrsoftware.org/isinfo.php) from `setup/WoW-AddOns.iss`. `scripts/stage_setup.py` unpacks each addon's own package and writes the wizard's addon list from `addons.json`, and `scripts/questiedb_release.py` looks up the current QuestieDB Forever release and its digest.
- `Update-WoW-AddOns.zip` is built by `scripts/build_bundle.py`, which packages each addon with its own `package.py` and wraps them with the PowerShell updater and a copy of `addons.json`. With each addon checked out next to this repository:

```
python scripts/build_bundle.py ..
```

## License

Wayflare, RealmPulse, Coinwise, Packwise and the installers in this repository are free software under the [GNU General Public License v3](LICENSE.md). Each addon ships a copy of the license in its folder. QuestieDB is a separate project under its own license.

## Credits

QuestieDB is an independent project by Code: Logonz, with data from Muehe, TheCrux (BreakBB), Drejjmit, Dyaxler, Cheeq, TechnoHunter, Yttrium and many other contributors. [Source](https://github.com/Questie/QuestieDB) · [License and notices](https://github.com/Questie/QuestieDB/blob/master/LICENSE.md)
