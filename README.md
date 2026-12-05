# Forever Addons by SWD

Four small addons for World of Warcraft: Forever (interface 16001). Each one works on its own, and they're built to sit side by side without getting in each other's way.

| Addon | What it does | Needs |
| --- | --- | --- |
| [**Wayflare**](https://github.com/skyweezydeezy/Wayflare) | Search NPCs and show them on the World Map | [QuestieDB for Forever](https://github.com/Questie/QuestieDB/releases/latest) for its NPC data |
| [**RealmPulse**](https://github.com/skyweezydeezy/RealmPulse) | A movable latency light | Nothing |
| [**Coinwise**](https://github.com/skyweezydeezy/Coinwise) | Decides what to vendor, auction or keep, then sells it | Nothing |
| [**Packwise**](https://github.com/skyweezydeezy/Packwise) | All your bags in one window, split into Auction, Vendor and Keep by value | Nothing; uses Coinwise for prices when installed |

## Install all of them (Windows)

[**Download ForeverAddons-Setup.exe**](https://github.com/skyweezydeezy/ForeverAddons/releases/latest/download/ForeverAddons-Setup.exe)

1. Close WoW and double-click **ForeverAddons-Setup.exe**.
2. Check that it found your `_forever_` folder, pick the addons you want (all are ticked), and click **Install**.
3. To update later, download and run the newest setup. Your settings stay put, because they live in the WTF folder, which the setup never touches.

The setup includes Wayflare, RealmPulse, Coinwise and Packwise. It doesn't include QuestieDB: if you leave QuestieDB ticked, the setup downloads the official Forever release and checks it against the SHA-256 digest published with it. You can uninstall from Windows **Settings > Apps**. Uninstalling leaves QuestieDB in place.

Windows may say "Windows protected your PC" because the setup isn't code-signed. Click **More info**, then **Run anyway**.

### Auto-updater (advanced)

[Update-ForeverAddons.zip](https://github.com/skyweezydeezy/ForeverAddons/releases/latest/download/Update-ForeverAddons.zip) is a PowerShell script you run on demand. It checks each addon's GitHub project and only replaces an addon when a newer version is out. Extract it, close WoW, and double-click **Update Forever Addons.cmd**.

## Install just one

Each addon's own page has a drag-and-drop ZIP. Copy the folder inside it into `World of Warcraft\_forever_\Interface\AddOns`.

## How the family fits together

- Every addon has its own folder, TOC and SavedVariables, and only creates globals that start with its own name.
- None of them depends on another. Wayflare's only dependency, QuestieDB, is optional: without it Wayflare still loads and tells you what to install. Packwise reads Coinwise's decisions through `CoinwiseAPI` when Coinwise is installed, and sorts on its own when it isn't.
- Their minimap buttons start at different spots on the minimap rim. Packwise has none: it opens wherever your bags do.
- Each addon repo has `scripts/package.py`, which builds its ZIP with everything under one top-level folder named after the addon.

## Building the downloads

The **Build bundle** GitHub Action builds both downloads from each addon's `main` branch. Every push to this repo's `main` also publishes them as a new release, tagged `vYEAR.MONTH.N` (for example `v2026.12.3`), which is what the download links above point to. Nothing needs to be clicked. Pushing a `v*` tag by hand also works.

- `ForeverAddons-Setup.exe` is built with [Inno Setup](https://jrsoftware.org/isinfo.php) from `setup/ForeverAddons.iss`. `scripts/stage_setup.py` unpacks each addon's own package, and `scripts/questiedb_release.py` looks up the current QuestieDB Forever release and its digest.
- `Update-ForeverAddons.zip` is built by `scripts/build_bundle.py`, which packages each addon with its own `package.py` and wraps them with the PowerShell updater:

```
python scripts/build_bundle.py ../Wayflare ../RealmPulse ../Coinwise ../Packwise
```

## License

Wayflare, RealmPulse, Coinwise, Packwise and the installers in this repository are free software under the [GNU General Public License v3](LICENSE.md). Each addon ships a copy of the license in its folder. QuestieDB is a separate project under its own license.

## Credits

QuestieDB is an independent project by Code: Logonz, with data from Muehe, TheCrux (BreakBB), Drejjmit, Dyaxler, Cheeq, TechnoHunter, Yttrium and many other contributors. [Source](https://github.com/Questie/QuestieDB) · [License and notices](https://github.com/Questie/QuestieDB/blob/master/LICENSE.md)
