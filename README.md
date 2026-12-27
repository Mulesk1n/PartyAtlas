# PartyAtlas
*Your entire party, at a glance.*

PartyAtlas is a WoW Forever addon for a persistent private adventuring group.
It shares character snapshots, equipment, professions, quest progress,
wallet history, dungeon run summaries, and bug/suggestion reports with authorized group members.
It keeps the existing data and group roster cached between sessions.

## Install and update
1. Install [WowUp](https://wowup.io/) and select WoW Forever.
2. Open Get Addons → Install from URL and paste this repository's URL:
   https://github.com/Mulesk1n/PartyAtlas
3. Install PartyAtlas and enable Auto Update in My Addons.
4. Restart the game after updates and open `/pa` or `/pl`.

Alternatively, install PartyAtlas from [CurseForge](https://www.curseforge.com/wow/addons/partyatlas) once the desired release is approved.

Manual installation is also supported: download the `-forever.zip` asset
from Releases, close WoW, and extract its `PartyLedger` folder into
`Interface/AddOns`. Do not remove or replace WTF/SavedVariables.
The folder name stays PartyLedger for compatibility with prior versions.

Offline model previews approximate character appearance using cached gear.
Actual appearance and some client-specific behavior require in-game testing.

## Dungeon analytics
Open **Dungeons** to record five-player instances, review completed and
incomplete runs, compare timings, and see observed player statistics and
Hall of Fame awards. Entering an instance starts a run; brief exits pause it.
Use **Mark complete** after the final boss when the client does not provide
a dungeon-completion event (especially custom Forever content).

Public native damage-meter sessions are read after combat, not the restricted
combat log. Missing/restricted metrics remain unavailable. Timings, low-mana
pulls, boss events and kill/death/wipe counts are observations, not guarantees.
Coin and item loot use recognized English self-only chat messages; Auctionator
prices are estimates, and estimated consumables are entered manually.
Recent per-character summaries sync only using the existing authorized group
snapshot mechanism outside dungeons/combat. Shared reports are matched and
merged conservatively. See PartyLedger/README.txt for limitations and retention.

## Auction sales and version notices
Open the mailbox to record completed, positive AH seller invoices, then use
Finances > Auction House Sales. The payout includes returned deposits and is
net of the auction fee; it may still be in the mailbox and is not profit.
Only invoices observed while running the addon are recorded. Identical
invoices are deduplicated using available invoice and expiry details; unusual
indistinguishable mail can be undercounted. The most recent 100 sales per
character per private group are retained and shared using existing sync rules.
No buyer names, mail contents, or mailbox actions are collected/performed.

PartyAtlas cannot check GitHub directly from WoW. Once an authorized group
member updates and syncs, older clients (v0.9.1 onward) display an update
notice; CurseForge or WowUp handles downloading the release. A humorous changelog
appears at first login for each version until OK is clicked.

## Maintainer: publish a version
1. Commit the updated source under `PartyLedger/`, increasing the version
   in both `PartyLedger/PartyLedger.toc` and `PartyLedger/Codec.lua`.
2. Add humorous notes for the new version in PartyLedger/ReleaseNotes.lua,
   run the local tests and add an entry to CHANGELOG.md. Push the versioned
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

