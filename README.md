# WoW AddOns by SWD

Three small addons for World of Warcraft: Forever (interface 16001). Each one works on its own, and they're built to sit side by side without getting in each other's way.

| Addon | What it does | Needs |
| --- | --- | --- |
| [**Wayflare**](https://github.com/skyweezydeezy/Wayflare) | Search NPCs and show them on the World Map | [QuestieDB for Forever](https://github.com/Questie/QuestieDB/releases/latest) for its NPC data |
| [**RealmPulse**](https://github.com/skyweezydeezy/RealmPulse) | A movable latency light | Nothing |
| [**Coinwise**](https://github.com/skyweezydeezy/Coinwise) | Decides what to vendor, auction or keep, then sells it | Nothing |

## Install all of them (Windows)

[**Download Update-WoW-AddOns.zip**](https://github.com/skyweezydeezy/WoW-AddOns/releases/latest/download/Update-WoW-AddOns.zip)

1. Extract the ZIP to a folder you can keep.
2. Close WoW and double-click **Update WoW AddOns.cmd**.
3. Run it again any time to update. It only replaces an addon when a newer version is out, and your settings stay put.

The installer ships with a copy of each addon and also checks each addon's GitHub project, installing whichever is newer. QuestieDB is downloaded from its official Forever release and checked against its published SHA-256 digest.

## Install just one

Each addon's own page has a drag-and-drop ZIP. Copy the folder inside it into `World of Warcraft\_forever_\Interface\AddOns`.

## How the family fits together

- Every addon has its own folder, TOC and SavedVariables, and only creates globals that start with its own name.
- None of them depends on another. Wayflare's only dependency, QuestieDB, is optional: without it Wayflare still loads and tells you what to install.
- Their minimap buttons start at different spots on the minimap rim.
- Each addon repo has `scripts/package.py`, which builds its ZIP with everything under one top-level folder named after the addon.

## Building the bundle

`scripts/build_bundle.py` packages each addon with its own `package.py` and wraps them with the installer:

```
python scripts/build_bundle.py ../Wayflare ../RealmPulse ../Coinwise
```

The **Build bundle** GitHub Action does the same thing from each addon's `main` branch on every push. Push a tag such as `v2026.12.1` to publish the ZIP as a release, which is what the download link above points to.

## Credits

QuestieDB is an independent project by Code: Logonz, with data from Muehe, TheCrux (BreakBB), Drejjmit, Dyaxler, Cheeq, TechnoHunter, Yttrium and many other contributors. [Source](https://github.com/Questie/QuestieDB) · [License and notices](https://github.com/Questie/QuestieDB/blob/master/LICENSE.md)
