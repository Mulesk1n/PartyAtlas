PARTYATLAS 0.10.0 — Dungeon Analytics
WoW Forever / Interface 16001

INSTALL / TEST
1. Back up Interface/AddOns/PartyLedger and WTF SavedVariables. The new ZIP
   retains the exact PartyLedger folder, TOC and existing SavedVariables.
2. Close WoW, replace ONLY the old Interface/AddOns/PartyLedger addon folder
   with the PartyLedger folder in this ZIP. Do not delete WTF/SavedVariables.
3. Launch the game and /pa (or /pl). Your existing group, aliases, cached
   characters, recipes, quests, minimap preferences and other data remain.
4. Test on one client first. Once comfortable, upgrade all group members.
   The private PartyAtlas070 protocol and group identity are unchanged, so
   old clients should still sync ordinary snapshots; they do not receive the
   finance history / feedback feature until updated. No fresh invites required.

NEW IN 0.10.0 — DUNGEON ANALYTICS
- Open PartyAtlas > Dungeons. The Overview shows an automatically tracked
  five-player instance run, sampled time, observed kills/deaths/wipes and
  available player data. Brief exits are paused for 120 seconds, then saved
  as incomplete if you don't return. Reloads and short disconnects resume
  a saved active run when the same dungeon is detected.
- Mark complete after the final boss, particularly for custom Forever
  dungeons. A supported LFG/challenge completion event also completes a run
  automatically. Successful ENCOUNTER_END signals are recorded as bosses;
  a boss death by itself is NOT proof of dungeon completion.
- Run History stores complete/incomplete attempts with a clickable report,
  timing comparison to the previous completed instance of the same name
  and difficulty, boss list, player metrics and estimated finance details.
- Player totals and Hall of Fame summarize retained observations, not
  all-time WoW statistics. The completion popup is local only.
- Forever restricts the unfiltered combat log. PartyAtlas never registers
  it or tries to access secrets. It reads public C_DamageMeter completed
  session totals after combat, excludes old sessions and never resets
  the built-in meter. Enable the native game damage meter if desired.
  Restricted or unsupported numbers are displayed as unavailable; runs
  may have partial sessions, deaths, killing blows and boss/kill coverage.
  DPS is observed damage divided by the observer's tracked combat time;
  it is not personal active-combat DPS. Some metrics may be absent.
- Low mana is sampled below 20%; low-mana pulls are group-level observed
  transitions, not attribution of an initiator. Time buckets are estimates.
  Wipes require all actual party members to be tracked and observed dead.
- The coin and self-loot log uses English self-only loot chat; unsupported
  messages may be missed. Cached Auctionator prices are estimates; unpriced
  loot is counted separately. Enter your estimated consumable spend (in
  gold) manually during a run or edit it in your saved report. No automatic
  bag-use/consumable accounting or guaranteed sale price. Estimated net
  and net/hour apply only to reporting characters with priced recorded
  loot and entered costs; these are not guaranteed realized profit.
- 40 local runs per character per private group are retained; up to 12
  recent reports per character sync with existing deferred private
  snapshots (up to 15 item rows per remote report). Actual group-member
  observations require full character identity. No outside-player stats
  are shared. Matching reports must have overlapping times, near-same
  starts and mutually observed participants. They share one timing
  observer and per-player metrics select one observer, not summed duplicates.
  Rarely a late join or unusual entry pattern may produce separate reports.
  Data recorded before installing 0.10.0 cannot be retroactively recovered.
- Finances has a Dungeon reports shortcut. The 0.9.2 window-focus fix and
  all previous features are preserved. Existing private groups remain.
- Validation: every Lua source parses; a mocked game environment exercised
  auto start, pause, resume, exit, reload, manual and native-event completion,
  restricted values, native meter isolation, deaths/wipes, loot/costs,
  merged reports, snapshot serialization and all four dungeon UI views.
  This is not a live Forever client test. Test one character before upgrading
  the rest of the group; all members need 0.10.0 for individual synced reports.

CHANGES INTRODUCED IN 0.9.2
- PartyAtlas is a normal non-modal window. Other game panels can open or
  receive focus above it; click the dashboard to bring it forward within
  its normal UI layer. All eight resize handles and saved size remain.
- Upgrade through CurseForge or WowUp; existing private groups are retained.

CHANGES INTRODUCED IN 0.9.1
- The secret button in Settings keeps its secret. The ON/OFF setting remains.
- Finances > Auction House Sales displays each character's recent confirmed
  AH seller invoices and exact payout (after AH fees, includes deposit).
  Open your mailbox with PartyAtlas running to log sales. Payouts may still
  be uncollected. They are not profit or all historical sales. Only the
  latest 100 per character per group are retained; indistinguishable invoices
  can be undercounted. Existing private sync applies.
- A newer version advertised by a current group member triggers an update
  warning in the addon and a minimap indicator. Your addon manager installs updates;
  the game must be restarted. A changelog appears once per version until OK.

CHANGES INTRODUCED IN 0.9.0
- Open Rares to see XP-confirmed rare and rare-elite kills, zone, date/time,
  and each character that independently received positive kill XP.
- Each character's client confirms the named kill-XP event against a rare
  observed by the game and a matching death. No credit for merely seeing a
  rare, looting it, being in the party, tagging without XP, or max-level kills.
- Shared kills are merged by creature instance GUID and death time. The latest
  100 records per character per private group are retained; the page displays
  the most recent 60 distinct kills. Records from other groups stay local.
- This intentionally favors confirmed credit over completeness. Restricted or
  unavailable identity data, unknown rare classification, or missing death/XP
  events can cause a real kill to be omitted. Existing private sync rules apply.

CHANGES INTRODUCED IN 0.8.9
- Settings (scroll to bottom): Zaks Secret Button is OFF by default.
- Toggle ON, then use your existing Ritual of Summoning spell normally.
  No macro or new action-bar button is necessary. Successful ritual casts
  trigger one joke in your actual party or raid chat. Interrupted or failed
  casts, unrelated spells and other players' casts are ignored.
- The 50-message deck is shuffled; messages do not repeat until the deck is
  exhausted in the current session. A brief chat guard suppresses duplicates.
  The announcement refers to starting the ritual, not confirmation that the
  recipient accepted the later summoning invitation.
- OFF restores normal silent spell use. This preference is local; no group
  sync, macro or action-bar changes. Only use among friends who enjoy it.

CHANGES INTRODUCED IN 0.8.8
- Resize from any of the four edges or four corners. Width and height
  change independently without scaling the game fonts and icons.
- Content reflows at narrow and wide sizes, including the roster, character
  details, professions, settings, market chart and ticker. Scroll to see
  content beyond the viewport; the sidebar roster scrolls independently.
- Dimensions are saved locally. Right-click any edge/corner to reset.
  Legacy scale preferences automatically convert to native dimensions.

CHANGES INTRODUCED IN 0.8.7
- Drag the bottom-right corner to resize proportionally. The size is saved
  locally and bounded to the screen. Right-click the grip to reset.
- Overview replaces the redundant Characters tab. Select an individual
  party member or their Details button to access the character page.

CHANGES INTRODUCED IN 0.8.6
- Ticker changes show green/up and red/down texture arrows even when the
  client font does not contain triangle glyphs.

CHANGES INTRODUCED IN 0.8.5
- The auction price tape scrolls continuously and loops; hover to pause.
- Wallet reads during logout/loading are ignored; a zero must persist for
  five seconds before recording. Character and session data use guarded reads.
- If your recorded local wallet had an exact false drop to zero and recovery,
  Finances > Market ledger > Correct false zero allows you to review and
  type FIX. An isolated older cached zero can be reviewed separately.
  Only confirm known errors: the original remains saved locally.
  Subsequent normal peer sync shares the corrected history.

CHANGES INTRODUCED IN 0.8.4
- Finances has a market-style dashboard, a crosshair chart, fit-to-data
  view, 24-hour range, watch panel, and ranked wallet ledger.
- A rotating local Auctionator material ticker shows cached per-item prices
  and change versus the prior recorded day low when compatible history
  is available. It never scans, posts auctions, or sends market data.
  Missing prices and comparisons are not invented; * marks older quotes.
- Existing financial history and private group data are unchanged.

CHANGES INTRODUCED IN 0.8.3
- The report editor focuses when opened or clicked, retains drafts through
  UI refreshes, and clears only after a successful submission.

CHANGES INTRODUCED IN 0.8.2
- Remove sleeping poses, floating Zs and dimming of offline character cards.
  The character status explicitly shows Offline and retains last-seen time.
- Replace the untextured race display IDs with native populated NPC templates
  for the classic races, then attempt the character's cached gear. Delay
  dressing until the model loads; always use the standing preview animation.
  If a textured template is unavailable, show a labeled emblem instead.
  Preview skin, face, and some armor slots may differ from the exact character.
- Live character rendering and all prior group/finance data remain unchanged.
  Verify textured rendering in game; the Lua test cannot inspect GPU textures.

CHANGES INTRODUCED IN 0.8.1
- Character models resolve verified player GUIDs and live party/raid, target,
  focus and other exposed player units. They refresh when units change.
- If a live model cannot be loaded, try a native race/gender mannequin
  wearing cached equipment. This is an approximate gear preview, not
  the exact character customization. Unsupported models show a labeled
  portrait or class emblem. Rotate by dragging; zoom via mouse wheel
  if supported by the client.
- Enchanting recipes use native spell icons and descriptions when available.
  Older cached recipes can refresh when the profession is opened.
- In-window notices expire and clear on navigation; no new chat messages.
- Finance graph uses time-aware date labels, and cached snapshots use
  hollow markers. Startup wallet recording waits for a valid game wallet
  to reduce false zero-gold samples. Existing records are preserved.
- Lua syntax and simulated multiplayer regression tests pass. Real WoW
  Forever model rendering and client-specific spell metadata need live tests.

CHANGES INTRODUCED IN 0.8.0
- Normal PartyAtlas chat prints are removed. Status, errors, slash command
  feedback and connection diagnostics are displayed inside PartyAtlas.
  Only the initial incoming invite is printed to chat.
- Existing friend and party/target presence is consulted; known offline peers
  are not contacted. Unknown peers receive bounded discovery at most once
  per 10 minutes (and when availability changes). Exact server delivery
  errors tied to recent PartyAtlas sends are handled privately; unrelated
  system errors are not hidden, and a recent manual whisper is respected
  where the client exposes a hook. If no chat filter API exists, background
  unknown-peer discovery pauses; use native friends/party visibility.
  No friends are added automatically, no ordinary chat whisper sync is used.
  Client-specific error wording may need a live adjustment.
- Native item tooltips are preferred (including item link suffixes/enchants).
  Fallback cached tooltip lines are sanitized, currency textures become g/s/c,
  and long lines wrap. Auctionator's own native tooltip hooks remain active.
- Finances sidebar: gold history per main character, 7/14/30 day or all-time
  graph, toggles, hover values, total gold, net change, richest member, and
  earned/spent breakdown. Copper-exact changes include trades, mail, fees,
  purchases, loot etc.; they are wallet movements, NOT realized profits.
  History begins at first 0.8.0 tracking; a known older snapshot may appear
  as an isolated baseline, never a reconstructed history. Earlier session
  totals remain on the character card. Partial periods are identified.
  Individual recent changes are coalesced to 5-minute, hourly, daily and
  eventually monthly observations; capped at 900 points/character. Earliest
  baseline and newest records are retained. Financial records save across
  logout and sync separately over approved private peers at bounded intervals.
  History transfer is deferred during combat/dungeons; live cached balances
  can be newer than the history. The graph only shows main characters.
- Settings > Submit bug / suggestion: choose report type, enter up to 850
  characters, submit. Reports are stored locally, privately queued to the
  current group owner and acknowledged after receipt. Owner can view/copy or
  delete local reports. Queue survives logout; no external website, GitHub
  issue, Discord post or email is generated. With no group, reports are local.
  Reports include sender, version and entered description, not saved variables.
- Professions: passive retries on client-exposed profession contexts;
  cooldowns listed after the client reports an actual active cooldown.
  Open the native profession window if the client has no background data.
  Where output count and complete Auctionator pricing are available,
  recipe details show estimated gross value and margin before AH fees.
- Quest details: native share action shown only when the current client
  verifies the quest is shareable; WoW party membership is required.
  Questie prerequisite IDs and missing-record indication are shown only when
  supported by the available database/history; no inferred prerequisites.
- /pa added alongside /pl. Automatic native /played requests are stopped to
  avoid system chat chatter: existing playtime is carried forward as an
  estimate of time online, and an intentional /played refreshes it from WoW.

SMOKE TEST CHECKLIST
- Open /pa. Verify your group and characters are still present.
- Open a character card and hover enchanted/random-suffix equipped items;
  check Auctionator and other addon pricing labels for correct formatting.
- Let an offline friend remain offline for at least 10 minutes. Verify chat
  is silent. Reconnect them and wait for background sync.
- Finances: confirm your current balance; spend or earn a little gold.
  Check range tabs, legend toggling, and hovering. Ask another updated group
  user to spend/earn and allow a few minutes for the history packet to arrive.
- Submit a test suggestion with the group owner offline, then have the owner
  return. Verify Delivered on submitter and Received in owner Settings.
- Open Alchemy or another native profession and check an observed cooldown.
  Quest share is an explicit player action through the normal game API.
- If a server-specific error still appears, capture the exact text to report.

VALIDATION
All Lua files parse in the available Lua 5.4 runtime (code uses legacy-compatible
syntax). A local mocked two-client game test passed: existing roster retained,
ordinary snapshot and finance sync, exact copper gain/spend/net, known offline
peer skipped, exact native error filtered while unrelated error remains,
feedback queued offline and acknowledged on reconnect, Finance range/navigation,
Feedback navigation, and tooltip text sanitization. This is a simulated client,
not a live WoW Forever test. The native graph rendering, chat filter behavior,
actual server routing, optional Questie/Auctionator APIs and game UI require
live verification. The original v0.7.0 ZIP is your rollback copy.

0.7.0 — Multiplayer reliability beta for WoW Forever (Interface 16001)
- Use both first and last names; no realmless/first-name matching. Full-name space and legacy hyphen spellings normalize to the same identity. Same first names with different surnames are separate members.
- Old cached character cards are consolidated using full names. Original cache and group saved internally; ambiguous old short-name memberships need re-inviting.
- Invite pop-up includes sharing disclosure and Accept / Decline / Later; group settings and invitation status at the top of Settings.
- Delivery ACK and bounded retries; no claim of delivery if recipient never replies. Settings > Connection displays registration, restrictions, last API result and last incoming message.
- Both clients must install this build (new protocol prefix). No ordinary chat or public channel used for private snapshots. Server restrictions cannot be overridden by an addon.
- Select a player target before clicking Invite member to prefill the full character name, or type the full name manually.
- Live server transport must be verified; local mock tests do not establish server delivery.

0.6.9 — WoW Forever first-name routing; never treat surnames as realms. Old group identity and credentials migrated; old pending invitations must be resent. UI invite results appear in chat. All participants must update because the sync prefix changed. Live delivery still needs testing.

0.6.8 — Invite hotfix: support spaces in character names. Same-realm spaced names use their real character name for addon whispers, with realm-qualified identities retained in the roster. Actual server routing remains to be verified.

0.6.7 — Cached approved roster enables peer sync while owner is offline; matching roster revisions required. Owner still handles membership changes. Revocations cannot reach offline clients until they reconnect to owner; stale peers may continue sharing until refreshed. Passive recipe discovery on login and recipe events, without opening windows; client may expose no recipes until normal crafting use.

0.6.6 — Compass frame layering, six verified custom buttons auto-detected, alphabetical menu; /pabuttons remove FRAME_NAME excludes a button.

0.6.1 — Maximum health and mana on roster cards

0.6.0 — Character stats panels
Stats are effective local attributes; remote snapshots follow existing sync rules (paused in dungeons/combat). Missing APIs display dashes.

0.5.9 — Native detail styling beta
Textured cards and summary panels, navigation icons, map emblem, equipment frames and purple XP bar. Live texture verification required.

0.5.8 — Native WoW frame styling beta
Native dialog borders, panel textures, close button and navigation artwork.

0.5.7 — PartyAtlas visual beta
Warm charcoal and antique gold, framed cards and navigation, brighter recipe labels, larger recipe icons, compact currency. Existing folder, saved variables and slash commands retained. Live client testing required.

0.5.6 — Recipe previews
- Collapsed recipe rows show crafted item icons, hover tooltips and estimated material costs per craft. Missing prices are marked unknown or partial.

0.5.5 — Professions cards beta
Main characters shown by default; Show Alts toggles alternate characters. Individual cards retain recipe search and materials. Live client testing pending.

PARTY LEDGER 0.5.4 — SYNC & COMPACT LAYOUT BETA
WoW Forever / Interface 16001

INSTALL
1. Back up Interface/AddOns/PartyLedger and your WTF SavedVariables.
2. Exit the game, remove the old PartyLedger ADDON folder only, and extract
   this archive into Interface/AddOns (one PartyLedger folder).
3. Do not delete WTF or SavedVariables. All group members need this version.
4. Log in and type /pl. Open Settings. Create a group, or accept an invite.
   The owner needs to be online on their main character for membership changes.
   Invitations disclose that the same character information is shared by members.
   The old auto-party sync channel and website export are no longer used.

0.5.4 CHANGES
- All own-account character destinations are excluded from addon whispers.
  Regular data and roster transfers require recent peer presence. Delivery
  failures and logout notices cancel queued packets for the affected target.
  Unknown/offline peers receive at most a single discovery probe per five
  minutes per target; their next login can announce presence sooner. A failed
  discovery may still produce one native offline message. The game chat is
  not filtered. Manual invites/management remain explicit player actions.
- Reagent names resolve from locally loaded item data; unresolved names
  request item data and update when it arrives, including cached recipes.
  Icons, required quantities, item tooltips, and material estimates remain.
- Compact recipe panels place the quantity and price next to the ingredient.
  Quest navigation uses a left-side list and a right-side details panel,
  with a single deduplicated result list during search. Main-roster progress
  excludes alts; individual alt quests remain under their own character
  details. Missing historical metadata isn't invented.
- Automatic forced opening of all professions at login is NOT enabled.
  Natural crafting-window scans and caches are retained. Opening professions
  programmatically needs live-client validation before enabling it.
- No custom artwork yet; this is the stability/layout beta before that pass.

0.5.3 FEATURES RETAINED
- Header: compact current/last session XP gained, gross money earned and money
  spent. Money means actual observed wallet increases/decreases (including
  trades, mail, and other transfers), not just monster loot or profit.
  XP accounts for a single level crossing; multiple missed levels are marked
  as a lower bound. Session statistics start after this update; older sessions
  cannot be reconstructed. A final small logout update is best-effort.
- Gold, silver and copper are displayed separately with native coin icons.
  Previously rounded cached balances recover their exact value on next sync.
- Quest history stays below the active alphabetical zones, with completed
  counts rather than ready-to-turn-in counts. Click a quest or suggestion for
  ID, known level/zone/objectives/giver and group status. Older quest metadata
  depends on the client or optional Questie database; missing data says unknown.
- Expand a recipe to see the materials and quantities. Open each native
  profession window again, clear filters and allow it to settle for a few
  seconds, then sync. Materials persist for offline viewing after receipt.
  Auctionator estimates use available prices, and missing prices produce a
  known subtotal rather than a claimed full cost. No automatic purchases/mail.
- No art or sword scrollbar changes yet. Existing group data is retained.

0.5.2 FEATURES RETAINED
- Private persistent roster, independent of the current WoW party/raid.
  The owner can assign invite/remove/group-edit permissions. Delegated changes
  are sent to the owner for approval/execution; the owner must be online.
- Explicit invite acceptance, named private group, remove, leave/disband.
  Data uses addon WHISPER only, for approved characters; no party broadcasts.
- Account SavedVariables link alts to their main's profile. Non-owner alts
  register automatically when the owner is available. The owner's own alts are
  registered locally and published with cached data when the owner main returns.
  The main roster shows only mains; Alts opens their alternate character cards.
- Background changed-field sync roughly every 30 seconds, throttled to ~5
  short packets/sec, with periodic full repair snapshots. Large initial syncs
  can take minutes. In instances/combat regular data sends are deferred;
  lightweight presence and local loot recording continue.
- Offline cards display Offline and Last Seen. Live unit models can be
  dragged to rotate; wheel zoom is attempted when supported.
- Recipe scanner waits for the native window to settle and rejects the previous
  profession's identical list. One-time migration resets recipe data ONLY.
  Open each native crafting window, clear filters/expand headers, wait about
  two seconds, then check the Professions tab. The scan replaces visible recipes.
- Recent notable drops plus expandable All Session Loot, including white/grey
  items and stacked quantities. Auctionator prices are estimates, not revenue.
- Search current quests and recorded completion titles across the group.
  Quest search suggests matching known titles and shows per-character progress.
  Old completion IDs are loaded where the client provides them.
- Website controls removed; existing website is not modified.

IMPORTANT BETA LIMITATIONS
- 0.5.4 has not yet been tested in the live WoW Forever client. Mocked private messaging,
  invite/permission/removal/alt flows, stale recipe switching, dashboard loading,
  and Lua parsing passed. Mocked session totals, level crossing, coin formatting,
  reagent quantities, price capture and final logout totals also passed. New
  simulated tests passed for own-alt exclusion, failed-packet cancellation,
  reconnect, item-name resolution and interactive quest/recipe panels. Real
  cross-party addon WHISPER, new features, layout and performance need testing.
- This is client-side privacy, not a central server or encryption. To reduce
  stale membership leaks, non-owner clients must receive a current roster
  from the owner at least every 3 minutes. When the owner is offline too long,
  remote data sync pauses and resumes on confirmation. Cached cards remain.
  Revocation reaches other clients when they receive the updated roster,
  not instantaneously; previously shared snapshots cannot be recalled.
- Live models require a client-visible unit. The offline fallback
  is an approximate native gear preview when the client supports it.
- Legacy completed-quest APIs may expose IDs without names; autocomplete
  contains known titles only. Unknown means no reliable evidence, not incomplete.
- Older clients may not distinguish a UI reload from logging out; session reset
  uses a short reconnect heuristic when the normal login flags are unavailable.
- Large snapshots can split by field; individual oversized fields may not transmit; no claim
  that all client-specific quests/recipes/items are supported.

COMMANDS
/pl or /partyledger  Open dashboard
/pl settings         Open group management
/pl sync             Request a refresh (deferred during dungeon/combat)
/pl add Name         Invite (authorized members)
/pl remove Name      Remove (authorized members)
