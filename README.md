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
2. Test the game build first. Add an entry to CHANGELOG.md.
3. On GitHub select Actions → Publish PartyAtlas → Run workflow → main.
4. The workflow checks Lua syntax, runs the simulated multiplayer tests,
   creates a correctly structured `PartyAtlas-vX.Y.Z-forever.zip`, and
   publishes the version as a GitHub release. It refuses duplicate tags.
5. WowUp checks the same repository for releases and installs updates for
   players who enabled Auto Update. Restart WoW to load the new addon.

The workflow does not run automatically when source code is committed:
the maintainer decides when the tested build is ready for the group.
The repository contains code and synthetic test fixtures only; never
add your game's WTF, SavedVariables, or other private character data.

## Local validation
From the repository root, using Lua 5.4 and Python 3:
```bash
for f in PartyLedger/*.lua; do luac5.4 -p "$f"; done
lua5.4 tests/partyatlas_mock.lua
python3 scripts/package.py
```
