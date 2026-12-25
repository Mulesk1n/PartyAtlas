# PartyAtlas
*Your entire party, at a glance.*

PartyAtlas is a WoW Forever addon for a persistent private adventuring group.
It shares character snapshots, equipment, professions, quest progress,
wallet history, and bug/suggestion reports with authorized group members.
It keeps the existing data and group roster cached between sessions.

## Install and update
1. Install [WowUp](https://wowup.io/) and select WoW Forever.
2. Open Get Addons → Install from URL and paste this repository's URL:
   https://github.com/Mulesk1n/PartyAtlas
3. Install PartyAtlas and enable Auto Update in My Addons.
4. Restart the game after updates and open `/pa` or `/pl`.

Manual installation is also supported: download the `-forever.zip` asset
from Releases, close WoW, and extract its `PartyLedger` folder into
`Interface/AddOns`. Do not remove or replace WTF/SavedVariables.
The folder name stays PartyLedger for compatibility with prior versions.

Offline model previews approximate character appearance using cached gear.
Actual appearance and some client-specific behavior require in-game testing.

## Maintainer: publish a version
1. Commit the updated source under `PartyLedger/`, increasing the version
   in both `PartyLedger/PartyLedger.toc` and `PartyLedger/Codec.lua`.
2. Run the local tests and add an entry to CHANGELOG.md. Push the versioned
   change to the main branch only when it is intended for distribution.
3. GitHub Actions starts automatically when the addon TOC or the release
   workflow changes on main. It checks Lua syntax, runs the simulated
   multiplayer tests, packages `PartyAtlas-vX.Y.Z-forever.zip`, and publishes
   the new version as a release if all checks pass. An existing published
   version is never overwritten. A new version requires a new version number.
4. WowUp checks the same repository for releases and installs updates for
   players who enabled Auto Update. Restart WoW to load the new addon.

Manual Run workflow remains available as a fallback. A successful test run
for an already published version does not create another release.
The repository contains code and synthetic test fixtures only; never
add your game's WTF, SavedVariables, or other private character data.

## Local validation
From the repository root, using Lua 5.4 and Python 3:
```bash
for f in PartyLedger/*.lua; do luac5.4 -p "$f"; done
lua5.4 tests/partyatlas_mock.lua
python3 scripts/package.py
```
