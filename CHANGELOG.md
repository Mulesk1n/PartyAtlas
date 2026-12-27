# Changelog

## v0.10.0
- Add Dungeons: automatic tracking of five-player instances, complete/incomplete run history, boss encounters, observed combat/idle time, wipes, low-mana pulls, player totals and Hall of Fame. Short exits and reloads can resume the same run.
- Read public native damage-meter sessions after combat; never use the restricted combat log. Unavailable stats stay unavailable. Completion uses native completion events or the manual Mark complete control for custom dungeons.
- Log observed self-loot, coin loot and cached Auctionator estimates; enter estimated consumable costs manually. Show per-run financial estimates and a Finances shortcut.
- Merge matching reports with existing private, deferred snapshot sync without summing duplicate player statistics. Preserve previous group data and the normal window-focus fix.
- Add simulated dungeon lifecycle, native-meter isolation, privacy, sync and UI tests. Live-client verification remains necessary.

## v0.9.2
- Let bags and other game windows share normal window focus with PartyAtlas. The dashboard uses the normal MEDIUM frame strata and native click/show raising rather than DIALOG. Its movable/resizable host no longer receives mouse input; actual modal dialogs retain their existing priority.
- Keep group data, size preferences, all eight resize handles and prior finance/rare features unchanged. Updated the version notice to work for either addon manager.

## v0.9.1
- The secret button now has no explanatory text in Settings. Its existing opt-in toggle is unchanged.
- Finances shows confirmed AH payout mail by seller, sold item, optional quantity, first-seen time and payout, with period totals and paginated sales. Up to 100 recent records per character per private group are retained. The addon only reads the mailbox; pending, ordinary, buyer and zero-money mail are excluded.
- Display a sticky newer-version notice and minimap indicator after a current group member advertises a newer release. Show a short, humorous one-time release notes window on the next login after updating; OK acknowledges the version. No direct web access or automatic installation in-game.

## v0.9.0
- Add the Rares tab: log only independently confirmed positive kill XP for a verified rare or rare elite; combine the same rare death across synced characters and show each recipient's XP, zone and time.
- Keep up to 100 recent XP-confirmed rare kills per character per group; synchronize via existing private snapshots, respecting offline, combat and dungeon rules. No restricted combat-log access or proximity-based credit.

## v0.8.9
- Add the opt-in Zaks Secret Button at the bottom of Settings. Your normal successful Ritual of Summoning casts automatically trigger one of 50 shuffled party/raid announcements; no macro needed.
- Match the local player's ritual cast GUID and group target; ignore failed, interrupted, unrelated and duplicate cast events. No changes to sync, macros or group data.

## v0.8.8
- Replace proportional scaling with real, native-sized window resizing: fixed font/icon scale, independently adjustable width and height, all eight edges/corners, screen bounds and minimum readable dimensions.
- Make roster columns, character details, professions, quest panels, finance chart/market watch/ledger and ticker adapt to window width; keep sidebar members accessible by scrolling.
- Save and migrate dimensions locally; right-click any resize handle to reset. Test geometry, persistence, edge anchoring and compact pages.

## v0.8.7
- Remove the redundant Characters sidebar tab. Overview and individual character details remain available.
- Add a bottom-right drag grip for proportional dashboard resizing, screen bounds, a saved local size and right-click reset.

## v0.8.6
- Replace missing ticker arrow font glyphs with packaged green/up and red/down textures.

## v0.8.5
- Replace paged Auctionator quotes with a continuous right-to-left ticker tape, auto-looping and pausing on hover.
- Guard wallet sampling, snapshots and session deltas against transient zero values at login, loading and logout. A genuine zero is recorded after five seconds of stable observation.
- Add a user-confirmed correction for exact drop-to-zero-and-recovery or old cached zero entries in the local character history. Back up the original locally, preserve unrelated transactions and sync the corrected totals.

## v0.8.4
- Redesign Finances as a gold exchange with a rotating Auctionator price ticker, market watch, crosshair chart, fit-to-data zoom, 24-hour range, and ranked wallet ledger.
- Read local Auctionator unit prices and, when compatible history is available, compare with the previous recorded day low; missing prices or comparisons stay blank. No additional scans, sharing or chat output.
- Preserve existing wallet history and sync.

## v0.8.3
- Fix the bug/suggestion form so the report editor receives mouse and keyboard focus.
- Keep the draft intact during sync refreshes and page changes; clear only on successful submission.
- Add feedback-form typing, focus, and submission regression tests.

## v0.8.2
- Remove sleeping poses, floating Zs and offline card dimming.
- Use textured NPC base templates for cached standing gear previews instead of bare race display records.
- Show explicit offline status with last-seen time.
- Preserve all roster, character and finance data from prior builds.
- Initial GitHub / WowUp release setup. Offline rendering still needs live verification.

## v0.8.1
- GUID-based character model matching and better fallback handling.
- Improved enchantment icons and descriptions, finance chart dates and temporary status messages.

## v0.8.0
- Finances dashboard and wallet history.
- Quiet background sync and scoped delivery-error handling.
- Private bug and suggestion submission.

