# Changelog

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
