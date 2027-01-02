# Countless roadmap

Decisions, open questions and next work. Update this file when a decision is made or a
question is answered.

## Goal

Track as many stats as possible without affecting performance. In the owner's words: "its about
as many stats as we can possibly cover without affecting performance. Im a huge data nerd and
would like to track things such as how many times ive jumped, to things such as how many times
ive rolled 77. The more metrics, the better."

## Decisions

| Date | Decision |
|---|---|
| 2026-12-15 | **Name: Countless.** Free on CurseForge and GitHub. Slash commands `/countless` and `/cl`. |
| 2026-12-17 | **Tagline: "How many times did I...?"** Countless is the fun counter of everything your characters do, not a "lifetime stats" analytics tool (that's Forever Stats on CurseForge). README and `.toc` notes: "How many times did I...? Counts everything your characters do, from jumps to rolls of 1 and 100." Name stays Countless for now; StatNerd is the fallback. So `/roll` results (batch A) count every roll and how many times you rolled 1 and 100 (of 1-100), not only 77s. |
| 2026-12-17 | **`/roll` stats** (batch A; owner's request, plan approved): **nothing is ignored.** Saved per range: how many times each number came up (`rolls["1-100"][77] = 5`); ranges wider than 1,000 keep count, total, highest, lowest, top and bottom hits instead. Every other number is worked out when the window opens. New **Rolls** category: *Rolls (1-100)*: rolls, average, 1s, 100s, 77s, and a Results row that opens to all 100 numbers. *Other ranges*: one row per range used (`/roll 1000`, `/roll 100-100`, ...), opening to top/bottom hits, highest, lowest, average. Luck stats only count 1-100; one-number ranges never count as luck. *Loot rolls*, apart from manual rolls: need, greed and disenchant counts, their 1s and 100s, rolls won; per roll type and number, rolled and won (`loot.need[87] = {rolled, won}`), shown in groups of ten ("Need rolls won when rolled 1-10: 1 of 4"). *All rolls*: grand total. Manual rolls from the system roll message, loot rolls and winners from `C_LootHistory` (`GetSortedInfoForDrop`, `LOOT_HISTORY_UPDATE_DROP`; behaviour 🎮). |
| 2026-12-17 | **Loot roll choices under Loot as well as Rolls** (owner): the Loot category counts need, greed and disenchant choices (`RollOnLoot`, batch B) even though the Rolls category (batch A) also counts loot rolls with their numbers and wins. **Passes only under Loot**, never in Rolls. |
| 2026-12-18 | **Say what works in which client language**, in the addon description (README, CurseForge) and in game (the stat's tooltip), owner's request. Stats that match English names (boss kills, transport docks) say "English client only"; stats that store names (zones, instances) say the names are in the client's language. Stats read from the game's own strings (`GlobalStrings`) work in every language and need no note. |
| 2026-12-18 | **A Dashboard (welcome) page in the window** (owner): the first thing the window shows. Step 1: highlights, the player picks up to 8 of the existing stats to show there, and how many metrics Countless has (total, counted by Countless, from WoW's own statistics). Step 2, a later release: the player's own metrics made from available stats, e.g. "Stat A divided by Stat B" (jumps per yard travelled). See "Dashboard page" under Next. |
| 2026-12-19 | **Save raw facts when they happen** (owner): anything not saved at the time can't be rebuilt later, so Countless saves the inputs, not only what today's features need (cheaply, bounded). First: a per-character **login history** and **when you play** (PR #23). New stats should save the details they can cheaply catch (e.g. level and subzone with each death). |
| 2026-12-19 | **Coverage in every stat's tooltip** (owner): the share of the character's /played time a stat has been counted for, "counted since 2026-12-16 (50% of played time)". A stat starts counting at the character's first login with a version that has it (`since`); `sinceTime` saves Countless's own time logged in at that moment. Stats added before `sinceTime` existed show none (fine: not released yet). PR #23. |
| 2026-12-19 | **Dashboard page look** (owner): unlike the other pages: tagline, 8 large tiles, three count boxes under "Countless in numbers"; the total is "Unique stats counted" (fits the name). Built as PR #22. |
| 2026-12-26 | **Share of played time on the Dashboard** (owner): one line under the counts, "Countless was there for 62% of my played time": Countless's own time logged in over /played. On the Dashboard only for now. All characters: the sums. Not while inspecting (no /played for others). |
| 2026-12-15 | **Performance comes first.** A metric is only added if it can be tracked cheaply: events over polling, little work in frequent events, aggregated counts instead of logs, bounded SavedVariables. |
| 2026-12-15 | **Minimap button and Titan Panel support** from the start (kit `--minimap` extra). |
| 2026-12-15 | **Stats per character and in total.** Every character's stats are stored in the account-wide `CountlessDB` (per-character SavedVariables only load for the logged-in character). The window shows this character, any other character, or all characters: counters summed, records the highest with the character's name, sets merged. A character can be removed from the list. |
| 2026-12-15 | **First batch: the ★ metrics** in `docs/metrics-catalogue.md`. Built in two steps: first the ones that need no in-game check (done), then the rest once `docs/in-game-checks.md` has answers. |
| 2026-12-15 | **Every stat has a start date** per character (`since`), so a metric added later doesn't look like a lifetime number. The window shows it in the row's tooltip ("Counted since ..."); for all characters, the earliest. |
| 2026-12-15 | **UI like Retail's Statistics view:** a category list on the left; on the right, sections with one stat per row and the value right-aligned (money as gold/silver/copper). Categorized and clear. |
| 2026-12-15 | **Use the game's own statistics** (which ones: see 2026-12-28): metrics only the game can count (kills, killing blows, bosses, consumables, gold looted, flights, hearthstones) and lifetime numbers for ones Countless also counts (the game's shown, Countless's in the tooltip). Read at login, logout and window open, saved per character. |
| 2026-12-16 | **Before the first release: the window looks like the game's Achievements > Statistics window** (owner's screenshot): ornate wood and metal frame, bronze category buttons on parchment, banner section headers, light/dark striped rows. Uses the game's own art by path. |
| 2026-12-16 | **Every stat row expands to each character's value, in every view**, highest first, the viewed character highlighted. For comparing characters without switching to "All characters". |
| 2026-12-16 | **Characters are saved by GUID, and shown by first name + surname and realm**: characters with the same first name overwrote each other. GUID so a recreated character with a deleted one's name starts fresh. Old entries go to the first character with that first name to log in; already mixed stats can't be split. |
| 2026-12-16 | **Time logged in comes from /played** where the character has logged in since: asked once per login (the /played line shows in chat; muting it broke a typed /played in game), shown like a game statistic with Countless's own count in the tooltip. |
| 2026-12-16 | **Track everything Countless can track cheaply, even when other addons already track it** (owner: "we should track everything, even if other addons also track it"). Every metric in `docs/metrics-catalogue.md` is planned, not just the ★ batch, in batches A–F (order approved by the owner the same day); distance travelled included (Azeroth Odometer is no reason to skip it). Performance still comes first: a metric that can only be counted on very frequent events or by polling waits until a cheap way is found. |
| 2026-12-17 | **Search and "Hide stats with no value" in the window, before the first release.** Search matches stat, section and category names across all categories. The toggle hides only `--` (no value yet), never 0: "Deaths: 0 is still interesting" (owner). A stat Countless hasn't started counting on a character shows `--`, not 0. Toggle off by default, saved. |
| 2026-12-17 | **Review fixes** (owner, after a two-pass review): corpse runs back into an instance are their own stat ("Corpse runs back in"), not an instance entered; the zone you log in to starts at 1 visit; the character menu has a maximum height and scrolls; the category list scrolls instead of reaching the checkbox. To test in game first: whether gear changes and groups joined go up on login or `/reload`, and how a stun plus a silence count. |
| 2026-12-25 | **Ore veins mined and herbs picked are in 1.0.0** (owner), with creatures skinned ("track everything"). One count per vein, herb or corpse, by the loot's source after a gathering cast. |
| 2026-12-25 | **Things opened counts what you loot from objects and items** (chests, quest objects, lockboxes, clams), not ore, herbs or fishing. The game sends no `CHAT_MSG_OPENING` for the player's own chests, so other players' openings can't count either. The stat starts over (schema 3), because chests were missed before. |
| 2026-12-26 | **Every stat's tooltip says what it counts** (owner), and the tooltip gets one layout: groups with an empty line between them, no lines (his pick), for 1.0.0. A stat's text (`About.lua`) ships in the same pull request as the stat. Texts for the game's own statistics say no more than the statistic's name, since how Forever counts them isn't documented. Built; in-game checks 121 and 122 open. |
| 2026-12-29 | **Countless shows its own CPU and memory** (owner, after a player asked): "Countless itself" under Character: CPU per frame, highest spike, memory in use and most memory in use. The memory record is the most seen, since reading memory goes through all addons and is kept rare. Built; checks 151-154 open. |
| 2026-12-30 | **Performance has its own button and page** (owner): always visible under the categories with FPS, ping and Countless's memory; details on a page; "Hide performance" in Settings. With highest FPS and highest and lowest ping, per session and of all time (this computer). The four "Countless itself" stats moved there from Character. Every FPS and ping reading shown counts for the records. Lowest FPS was left out of 1.1.0 (owner, 2026-12-30): the game limits FPS while tabbed out, `GetFramerate` falls gradually and no API tells focus, so even a short tab-out saved a false low (check 172). Saved lows are kept, unused. Later idea, not verified: measure frame times only while a mouse button is held in the game (`PLAYER_STARTED_LOOKING`/`TURNING` to `STOPPED`), under a new saved key. Built; checks 166-173 in `in-game-checks.md`. |
| 2026-12-30 | **Countless's memory among all addons** (owner, for 1.1.0): one line on the Performance page, "2.0 MB of 454 MB". The rest of the game's own performance box (protocol, bandwidth, download, other addons' names) isn't copied. Built; check 176 open. |
| 2026-12-30 | **"Hide stats that are 0"** (owner), beside "Hide stats with no value": each works on its own, saved per profile, everything still counted. The Dashboard and the Performance page show 0s all the same. Built; check 174 open. |
| 2026-12-30 | **"Countless in numbers"** (owner): counts every stat the window can show, with or without a value (WoW's own too), and a fourth box, "With a value", where 0 and "--" both mean no value; hovering it shows how many are each. Built; check 175 open. |
| 2027-01-01 | **Lost rolls, then a Cursed or Blessed luck meter** (owner, after a player asked): the epics you lost a roll for, who beats you, and a stat under Rolls saying your character is cursed or blessed from how often you win rolls compared with a fair share (not on the Dashboard by default: owner, 2027-01-01). Only the game's Need and Greed rolls counted at first (`/roll` with Gargul: next row). The odds of winning while a roll is open wait until a group run shows that other players' choices can be read then. Counts from the version that adds it: older rolls were saved without the item, winner or number of rollers. |
| 2027-01-01 | **`/roll` with Gargul counts too** (owner): guild raids with master loot use Gargul. Its English chat messages name the item and who gets it. Lost rolls get their own list; Cursed or Blessed is one verdict for both. Cursed or Blessed goes by whether you rolled highest; a roll is lost only if whoever got the item rolled higher (owner: a troll who rolls highest didn't beat you). Ties: the reroll decides, with no time limit short of the award, the next item or 10 minutes (owner asked about slow rerolls). Without Gargul nothing is counted. Merged 2027-01-01 (PR #142), not released; needs an in-game test before a release (checks 200-204). |
| 2026-12-29 | **The left list is only for stats** (owner): "Coming next" and "Feedback" are buttons in the top frame beside the X, with a tooltip on hover. "Coming next" and Feedback are pages (Feedback was a popup until 2026-12-30: owner, to be consistent). The Settings page (with "Profiles") gets a third button there. Changed 2026-12-30 (owner): no widening; a tooltip says what each is for. |
| 2026-12-26 | **Profiles** (owner): named sets of settings, not only a Dashboard per character. A profile holds the Dashboard picks, "Hide stats with no value" and the settings that come later. Every character uses one, and the logged-in character's always applies, also while viewing another character. After 1.0.0; built 2026-12-29, not tested in game. Plan: "Profiles" under Next. |
| 2026-12-26 | **Opened once, reopened apart** (owner: "unique" sounds like one per kind of clam). "Loot windows opened": every loot window. "Chests and boxes opened" (was "Things opened"): each chest, lockbox, clam or quest object once, also with nothing taken. "Chests and boxes reopened": every later opening of the same one. Three clams, one opened twice: 3 opened, 1 reopened. The first "unique" stat, one per chest, is now "opened" (schema 5). "Unique chests and boxes opened" (owner: "for the actual uniqueness") counts different names instead, and its tooltip lists them with how often each was opened (owner: yes). Things are saved by object and item ID; a chest's name comes from the "Opening" cast and needs an in-game check. |
| 2026-12-28 | **Mobs left with loot** (owner): like "Chests left with loot", for the mobs you loot. After 1.0.0, not built. Plan under Next. |
| 2026-12-28 | **Duels lost** (owner): in 1.0.0. Every counted duel is won or lost, so it's duels minus duels won, also for duels from before. |
| 2026-12-30 | **All of WoW's own statistics are shown, in the normal categories** (owner; replaces the "More from WoW" category of 2026-12-28): battleground stats, honorable kills and duels are a new PvP category after Combat. A statistic a patch adds goes beside its neighbours in the game's list, or in "More from WoW" if it has none. |
| 2026-12-28 | **WoW logo on `--` too** (owner): a stat only WoW counts shows the logo without a value, so it's clear it fills in by itself. |
| 2027-01-01 | **Fewer in-game checks** (owner, "whole plan"): checks that an automated test or an earlier recording already settles are closed. Defaults: a stun and a silence at once count as 2 times crowd-controlled (47), and no /played line at login is fine (35). |
| 2026-12-28 | **1.0.0 is released with check 35 open** (owner): the `/played` line at login wasn't seen, but the time is counted. |
| 2026-12-25 | **Chests left with loot** (owner: "kind of a douche move"): +1 when a chest is closed with something in it, taken away again if the player comes back and empties it (owner chose "forgive if emptied later"). A full bag counts too. Locked slots (being rolled for) don't. |
| 2026-12-18 | **Circles run** (owner's request, plan approved): counts running in circles, and the most circles in a row (a record). One circle = a net 360° turn of the facing, on samples where the character moved, within 30 yards of where the circle started, back within 10 yards of that spot, in 30 seconds or less. Turning on the spot and strafing don't count. Samples `UnitPosition` and `GetPlayerFacing` 4 times a second, only between `PLAYER_STARTED_MOVING` and `_STOPPED_MOVING`, not on a flight path. Built ahead of batch F; batch F's distance and steps reuse the same samples. Travel → Movement. Works outdoors (checks 53–56 OK, 2026-12-19); in dungeons still open (check 7). |
| 2026-12-15 | **Icon: an open ledger with a bar chart and a quill**, painted like the game's icons (`tools/icon/draw_icon.py`). Needs in game: the TGA loads, and the AddOns list shows `## IconTexture`. CurseForge image to upload: `docs/images/icon-curseforge.png`. |
| 2026-12-21 | **Jumps and `/roll` results are in the first release** (owner), because the tagline and the AddOns description promise "from jumps to rolls of 1 and 100". Jumps built (PR #28). `/roll` built before checks 3 and 4 (owner, 2026-12-21: build now, check in game after; PR #30): manual rolls only, loot rolls (need/greed numbers and wins via `C_LootHistory`) in a later PR. |
| 2026-12-21 | **Other players' statistics** (owner): the first release shows the game's statistics of an inspected player next to yours. Sharing Countless's own counters between Countless users comes in a later release. Plan: "Other players' statistics" under Next. |
| 2026-12-21 | **Hardcore category** (owner): stats for Forever's Hardcore ruleset (live 2027-02-04), shown only on Hardcore characters. Health percentages are secret on Forever, so the owner's "below 5/10/20 % health" stats need an in-game workaround. Plan: "Hardcore" under Next. |
| 2026-12-21 | **Hardcore teaser** (owner): before Hardcore goes live, the window shows the Hardcore category greyed out and a countdown teaser. Plan: "Hardcore" under Next. |
| 2026-12-25 | **The Summary page is called Dashboard** (owner). Code and saved settings keep `summary`. |
| 2026-12-25 | **Guild page** (owner): compare stats with any guild member, and a guild summary (start) page with a leaderboard. Guildmates' stats are saved as copies, so it works while they're offline; a setting turns sharing off. Planned for after 1.0.0, not built. Plan: "Guild page" under Next. |
| 2026-12-25 | **Fair comparing** (owner): the share of played time a stat was counted for, and a "per hour played" switch, on the guild page and between your own characters. Inspect compare only has the game's lifetime numbers and no /played, so neither applies there. After 1.0.0, not built. Plan: "Fair comparing" under Next. |
| 2027-01-01 | **Player kill stats** (owner): kills by level (replaces "Levels of killed players" of 2026-12-25), untouched kills, streaks, and 1v1 wins by how much damage they cost. |
| 2027-01-02 | **Most cast spell** (owner): casts per spell in Combat, ranks added up, only what the player cast. Effects that go off by themselves (procs) are saved from the start but not shown, so they can become a stat later. Merged only once the game shows that procs send no `UNIT_SPELLCAST_SENT`. |
| 2026-12-22 | **"Coming next" page** (owner): the window shows what's planned and how players can request stats or leave feedback (CurseForge comments, GitHub issues). First release. Plan: "Coming next" under Next. |
| 2026-12-22 | **The remaining batches are built before the release if they fit** (owner: "We might be able to fit in more than intended before releasing"). Six stacked PRs, each shippable without the ones after it: damage stats, loot and skills, activity counters, movement and distance, loot roll results, mail and durability. The release (about 2027-01-04) doesn't wait for them. **All six merged 2026-12-23 (PRs #45–#50).** |
| 2026-12-23 | **After the review of the whole repo** (PR #55): "Emotes used" is the total and "Different emotes used" how many kinds; Jumps replaces Mounts summoned in the Dashboard's default pick; zones and places flown over keep counting, and the tooltip says so; `/cl debug` is gone (nothing used it). |
| 2026-12-24 | **Stats sit where players look for them** (owner, after a check of every stat): a new **Skills** category (skill-ups, spells learned, items crafted, fishing catches), Hearthstone bound under Travel, durability and broken items under Character > Gear, gold mailed under Wealth with the other gold, Rolls right after Loot. **Stay where they are** (owner): Logins under Character, Corpse runs back in under Dungeons and raids. **Names stay** (owner): "Need rolls", "Greed rolls" and "Disenchant rolls" under Loot (the click), although Rolls has need and greed rows too (finished rolls). |
| 2026-12-23 | **The first release is 1.0.0, not 0.1.0** (owner), if the owner's `/probe` checks (from 2026-12-25) pass. If some fail and time gets short, it's released as 0.9.0, and 1.0.0 comes when they're fixed. |
| 2026-12-23 | **1.0.0 may be released while checks 57 and 62 are open** (owner): they need a mount and are done after the release. ~~All other checks still have to pass.~~ Replaced 2026-12-24, see below. |
| 2026-12-24 | **A beta first, before the checks** (owner): `1.0.0-beta.1` goes to CurseForge as a beta file, with release notes saying the newest stats are untested. It also tries out the webhook. 1.0.0 still waits for the `/probe` checks, about a week later. |
| 2026-12-24 | **Only the checks under "Needed for 1.0.0" have to pass before 1.0.0** (owner, short on time to test): a failure there would mean wrong counts or errors in something players use often. "Good to have" (rare events, small things, looks) and "Later" (needs a mount) may stay open. The list is KitProbe's `/probe` window (`Checklist.lua` in the kit). |
| 2026-12-25 | **Damage meter totals start over once** (owner): 1.0.0-beta.1 could count them again after a new login, and nothing records how often, so they can't be corrected. Schema 2 clears them (not "Most damage in one fight") for every character in the next version. |
| 2026-12-25 | **A star on Dashboard stats** (owner): while going through the stats, a small star shows which are already on the Dashboard. |
| 2026-12-29 | **Beatings survived only alone** (owner): "Took more damage than your health, and lived" and the biggest beating count only fights outside a group, so they mean your own potions, spells and regeneration got you through. |

## Open questions

1. ~~Which metrics first?~~ The ★ batch, see decisions (2026-12-15).
2. ~~Account-wide or per character?~~ Both, see decisions (2026-12-15).
3. **How are stats shown?** The window is built. Also the minimap/Titan tooltip or chat?
4. ~~Distance travelled: track it too, or leave it to Azeroth Odometer?~~ Track it, see decisions
   (2026-12-16). `UnitPosition` works outdoors (check 7, 2026-12-19) and gives nothing in a
   dungeon (2026-12-26).
5. **Blizzard's own statistics:** answered in game (build 71427): 52 of 197 have values on one
   character, including kills and killing blows that addons can't count, and lifetime numbers
   from before Countless was installed (`docs/game-statistics.md`). Decided: shown in the
   window, see decisions (2026-12-15).
6. **Own counts for ★ Gold looted and Flight paths taken?** Both show only the game's lifetime
   statistic now (`GameStats.lua`, IDs 333 and 349); no batch counts them in Countless itself.
   Flights could be counted now (check 8 answered 2026-12-19); gold looted waits on check 3.
   Enough as they are, or add to batch A?
7. **Does damage a shield absorbs count as damage taken** in the damage meter? It decides what the
   tooltip of Duels won untouched says (was check 194). The duel proof in KitProbe will log what
   is needed.

## Next

0. Steps need a step length per race and sex (check 117 failed, 2026-12-26): 50 footsteps showed
   65 on a male tauren and 45 on a female gnome. Not fixed yet. The owner also found the Dashboard
   star hard to see on the bright background (check 118, passed).
1. In game: the open checks in `docs/in-game-checks.md`, run with the kit's dev-only KitProbe
   addon (`/probe`). Answered 2026-12-19: 2 (jumps), 5 (hearthstone),
   6 (damage meter, outdoors), 7 (position, outdoors), 8 (flights). Still open: 3 and 4 (which
   messages arrive; the stats that read them are built, check 96 passed) and 9 (the emote menu,
   check 98 passed).
2. The rest of the catalogue, in the batches below, in this order (approved by the owner,
   2026-12-16). 🎮 = needs an in-game check before it's built.

### Batch A: rest of the ★ batch

Built: manual `/roll` results (PR #30, checks 71–74 passed). Built: jumps (check 2: skip presses while falling or swimming; holding the key adds one jump, check 70). Built: damage done, healing and absorbs, damage taken and avoidable damage taken, plus batch D's
interrupts, dispels, overkill and damage by spell (PR #45, `Damage.lua`; check 6 outdoors
answered, dungeons too, check 95).

Built (PR #46, `Messages.lua`, check 3 format strings answered; real messages are
check 96 passed): items looted and by quality, fishing catches, skill-ups, items crafted, reputation
gained and lost, duels fought, won and lost (check 97).

Built (PR #49, `LootRolls.lua`): loot roll numbers and wins (`C_LootHistory`, the rest of the
2026-12-17 `/roll` decision; check 101). Disenchant has no state of its own in the loot history, so
only the choice is counted (under Loot); transmog counts in the 1s, 100s and the average.

Still waiting: nothing in this batch.

### Batch B: rare-event counters (done, merged 2026-12-21)

One event each, rare, plain counters (PR #15), except currency gained (counted as currency
reward messages) and groups left (not counted: leaving isn't interesting on its own). Need,
greed and disenchant are also counted in batch A's Rolls category (decisions, 2026-12-17);
passes are only counted here. In game, OK: the 11 categories fit, gear changes not counted at
login (check 45), spirit releases, honorable kills, whispers, trades, items destroyed. Since then
also groups joined on `/reload` (46) and loot rolls (63), 2026-12-28. Crowd control (47) is decided (2027-01-01). Open then: a
guildmate's guild line (59, covered by a test since 2027-01-01) and mounts vs flight paths (62). "Times camped" is
only the game's number: it counts gathering around a campfire, not `/camp` logouts.

- Character: loading screens, gear changes, spells learned, barber shop visits, hearthstone
  bound, screenshots.
- Loot: loot windows opened, need/greed/pass rolls, containers opened, currency gained.
- Travel: mounts summoned.
- Combat: boss encounters and kills, honorable kills, times crowd-controlled, longest fight.
- Deaths: deaths per zone and in instances, spirit releases and resurrections.
- Dungeons: dungeon finder groups, ready checks.
- Social: groups joined/left, party invites received, trades (opened, completed, cancelled), whispers received, whispers sent
  and guild messages sent (added 2026-12-19 at the owner's request; counted only, never stored).
  Trades completed and cancelled too (owner, 2026-12-19): completed = the game's "Trade
  complete." info message, cancelled = the window closed without it (check 60 OK, 2026-12-19).
  Items destroyed too (owner, 2026-12-19; hook on `DeleteCursorItem`, check 61 OK).
  🎮 guild messages: own messages must carry the player's GUID (arg 12); when it's secret the
  message isn't counted. Fallback if that undercounts: hook the send-chat function.
- Time: logouts via `/camp`.

### Batch C: timers and where the gold goes (no checks needed)

Start/stop timers and money diffs around rare events.

- Time (**built, PR #39 (C1) merged 2026-12-22; checks 83-86 passed, riding waits for a mount**): per level, on flights, dead, AFK, resting, in instances, mounted (from
  `PLAYER_MOUNT_DISPLAY_CHANGED`, not movement events: all time on a mount, standing or moving;
  batch E's "moving while mounted" is the moving part only).
- Wealth (**built, PR #40 (C2) merged 2026-12-22; checks 87-90 passed**): gold spent on repairs, at
  vendors, on training and at the auction house, gold from auction sales and from mail, gold
  given and received in trades. Not built: gold on flights (the game counts "Gold spent on
  travel"), from quests (the game counts it), average gold per day (derived).
- Deaths: durability points lost and items broken (**built, PR #50, `Durability.lua`; check 103 passed**).
  `UPDATE_INVENTORY_DURABILITY` schedules one look a second later; an item counts only while the
  same item is in the slot, repairs and swaps only remember.
- Postage (**built, PR #50, `Mail.lua`; check 102 passed, COD is disabled in the game.** `MAIL_SEND_SUCCESS` was never seen firing, so a
  mail counts once on the success event or on the loss of postage + gold, whichever comes first;
  that loss is the mail's, never "Gold spent at vendors"; postage paid stays the game's statistic)
  (owner, 2026-12-18; the game only keeps "Gold spent on postage"): mails sent, per
  recipient as "Character A > Character B" (own characters marked), gold sent, COD mails, items
  attached, postage paid. `hooksecurefunc("SendMail")` (🆕) remembers the recipient and
  `GetSendMailMoney`/`GetSendMailCOD`/`GetSendMailPrice` before sending; counted on
  `MAIL_SEND_SUCCESS` (✅), dropped on `MAIL_FAILED`. 🎮 how the recipient name looks with
  Forever surnames, and that the hook sees every send. Recipients: a keyed table, capped.
- Death details (owner, 2026-12-18), after batch B (**level, subzone and the last-20 log built
  in PR #41 (C3), merged 2026-12-22; checks 91 and 92 passed; the cause is not built**): level, zone and subzone at each death
  (deaths by level, by subzone), and the cause: counts by what killed you. 🎮 cause: try
  `C_DeathRecap.GetRecapEvents` (✅, fields undocumented) and the damage meter's `Deaths`
  type; values may be secret. Plus **the last 20 deaths** (when, level, zone/subzone, cause):
  the only list of events Countless keeps, capped so SavedVariables stay bounded.

### Batch D: damage meter extras (after batch A's damage meter stats)

Built with batch A's damage stats (`Damage.lua`): interrupts, dispels, overkill, and damage by
spell (the 100 biggest). Not built: enemies damaged by name and group members' deaths seen (the
meaning of those entries isn't known; the kit's `/probe` records them, check 94).

### Batch E: busier events and message parsing

Frequent events (return early, allocate nothing) or chat messages that need a global-string
check.

- Built (PR #48, `Movement.lua`; checks 99, 100): movement time (on foot, riding,
  swimming) and time standing still, see batch F. Original plan: time moving, split into on foot (running), mounted,
  and swimming (`IsSwimming`), from `PLAYER_STARTED_MOVING` /
  `PLAYER_STOPPED_MOVING` (106,085 each in the probe). Each handler reads the clock once and
  checks a few flags: within the "very frequent" limit. The state is read at start and stop, so
  diving mid-run is approximate. Time standing still = time logged in − time
  moving (derived, no events). Time on flight paths is its own stat, in batch C (owner, 2026-12-21: time and distance on
  flight paths are wanted; Forever has no flying mounts). 🎮 whether the events fire on
  flight paths and transports (they must not count as moving).
- Built (PR #47, `Activity.lua`; check 98): places visited (subzones), messages
  said/yelled (count only), spells cast, targets selected, emotes (total and per emote), and own counts of quests
  abandoned and hearthstone uses next to the game's numbers. Items crafted: built with the
  loot and skills PR (#46). Not built: items used (the bag hook also fires for selling and misses the
  action bar) and times sat down (the key toggles; no way to tell sitting from standing).
- 🎮 checks needed: reputation changes (faction message format), kills that gave XP (XP
  message format), duels won (winner text), quests abandoned, times sat down,
  fish caught; ore veins, herbs and skinning (built, 2026-12-25). Hearthstone uses need no check any more (spell 8690, check 5,
  2026-12-19). Quests abandoned and hearthstone uses already show the game's lifetime number;
  Countless's own count goes in the tooltip.
- 🎮 **T-bags** (owner, 2026-12-23): sitting and standing rapidly, anywhere; no corpse or
  target needed. Hook `SitStandOrDescendStart` (the sit key, same hook as times sat down), not
  while swimming, mounted or on a flight path. Two presses (down and up) = one t-bag, and every
  one counts: 10 quick ones = 10. Presses belong together when each is within 2 seconds of the
  last. Counting starts at the second t-bag in a row (four presses) and then includes the
  first, so sitting down once and getting up isn't one. Rows: t-bags, most t-bags in a row.
  Runs only on a key press, so it costs nothing otherwise. The hook can't see `/sit`. To check
  in game: the hook fires for every quick press, and whether 2 seconds is the right limit.
- 🎮 Boat, zeppelin and tram trips (owner, 2026-12-18), one row each, plus the routes taken
  most. Between continents: a loading screen (`PLAYER_ENTERING_WORLD`, neither flag) that starts
  in a known dock or zeppelin tower subzone (`GetSubZoneText`, e.g. Menethil Harbor, Grom'gol)
  and ends at that route's other end, so hearthstones and portals don't count. Tram: arriving
  in the Deeprun Tram zone. Boats within a continent (Auberdine–Darnassus) have no loading
  screen: they come from batch F's "moving while standing still" guess. Check the dock and
  tower names in game. English client only (names), see the language decision.

### Batch F: distance travelled, by how, and steps

Built (PR #48; check 99 is the cost measure, 100 the numbers): distance on foot,
mounted, swimming, in vehicles and on flight paths, the total, estimated steps (2.4 yards a step, measured in game
on a male human, 2026-12-25, check 116; other races may differ, check 117),
time on foot, riding and swimming, and time standing still. Boats, zeppelins and the tram are
not built (no way to tell a transport from walking; the kit's `/probe` records the dock subzones).
A step faster than the way allows is dropped (that also drops walking on a boat).

`UnitPosition` sampled with `C_Timer` only while moving: the samples Circles run already takes
(`SampleMovement` in `Tracker.lua`, added 2026-12-18), so distance adds to them, not a second
timer. Each sample's distance goes to the total and to one way of travelling (owner, 2026-12-18), checked in this order:

- **Flight paths:** `UnitOnTaxi("player")`.
- **Boats, zeppelins and the tram:** no API says "on a transport"; best guess is the position
  changing while the player isn't moving (no `PLAYER_STARTED_MOVING` since the last stop). 🎮
  Possibly one row per kind later, if they can be told apart (zone or route).
- **Vehicles:** `UnitInVehicle("player")`.
- **Mounted:** `IsMounted()` (ground mounts only: Forever has no flying mounts, owner
  2026-12-21).
- **Swimming:** `IsSwimming()`.
- **On foot:** everything else. Steps (estimated): this distance divided by a stride length
  (there's no step event).

A jump between maps (another continent, a loading screen, a portal) is never distance. The
map ID from `UnitPosition` is always 0 on Forever (check 7, 2026-12-19), so a loading screen
(`PLAYER_ENTERING_WORLD`) or a zone change resets the last sample instead, and a sample that moves
further than the fastest speed allows is dropped. Position works outdoors and on flight paths
(check 7); in dungeons still to check. Last, because it's the only metric that polls: measure
the cost in game before release.

### Dashboard page (owner, 2026-12-18)

A "Dashboard" entry at the top of the category list, selected when the window opens.

- **Step 1:** up to 8 stats the player picks from the existing ones (saved in the profile,
  with a default pick), shown as large tiles for the selected
  character or all characters. How to pick: e.g. a right-click on a stat row ("Show on
  Dashboard"), or an edit mode on the page. Also the number of metrics: total, counted by
  Countless (`not gameOnly`), and from WoW's statistics (`game` or `gameOnly`); a metric with
  both counts in both, so say that in the tooltip.
- **Step 2 (later release):** the player's own metrics from two available stats, e.g. "Stat A
  divided by Stat B" ("Jumps per yard travelled"), computed when shown, never stored as
  counts. Saved as definitions in `CountlessDB.settings`.

Step 1 is done (PR #22, merged 2026-12-21): tiles, right-click a stat to add it, right-click a
tile to remove it, click a tile to open its category. In game OK.

### Profiles (owner, 2026-12-26; built 2026-12-29, not tested in game)

Named sets of settings. Each character uses one, and several characters can use the same one.

- **In the profile:** the Dashboard picks, the picks for inspected players, "Hide stats with no value",
  and every later setting unless there's a reason not to. **Account-wide:** the window position and
  the minimap button. Counted stats never depend on a profile.
- **The Settings page also holds** "Hide stats with no value" (moved from the bottom left of the
  window) and "Hide the minimap icon", the same as `/cl minimap` (owner, 2026-12-29).
- **A Settings page**, opened by a third button beside the X (the left list is only for stats,
  owner, 2026-12-29): the profiles and who uses each, click one to
  use it, create one (a copy of the current one, named after the character unless changed), delete the
  current one with a second click. No renaming, export or import.
- **Everyone starts on "Default"** with the setup they have. It can't be deleted, new characters
  start on it, and characters on a deleted profile go back to it.
- **The logged-in character's profile always applies** (owner). Choosing another character, "All
  characters" or an inspected player only changes the numbers.
- **Saved data:** `CountlessDB.profiles[name] = { hideEmpty, summary, inspectSummary }` and
  `chars[GUID].profile` (missing: Default). Schema 6 moves the three from `settings` to Default, after the
  older steps. A later step that renames or removes a stat goes through every profile's picks.
- **How:** a new `Profiles.lua` (`ns.Profile()` returns the settings in use) that `Window.lua` reads
  and writes through. No new events, hooks or timers that keep running.
- Two pull requests: the saved data first, then the page. Two `/probe` checks: an update keeps the
  setup, and two characters on two profiles.

### Drag Dashboard tiles to reorder (owner, 2026-12-25; built 2027-01-02, not released)

Drag a tile onto another on the Dashboard page to move it (before, tiles only followed the order
stats were added).

Built with it (owner, 2027-01-02): a click on an empty tile opens a list with a search box to pick
the stat, a Dashboard stat's star sits in a square left of its row and turns into a trash can on
hover (a click takes it off), and a section title in the search results opens its page.

- **Drop on another tile:** the two swap places. Drop on an empty tile: the stat moves last. Drop
  anywhere else: nothing changes. Left-click and right-click keep working as now.
- **Inspecting too:** the same drag reorders the inspected players' set
  (the profile's `inspectSummary`); your own order stays as it is.
- **Saved data:** no change. The order is already the order of the list in
  the profile's `summary` / `inspectSummary`. The first drag saves the default list.
- **How:** `RegisterForDrag`, `OnDragStart`, `OnDragStop` and `IsMouseOver` on the tiles (all in
  the Forever reference), in `Window.lua`, with tests and one `/probe` check. 🎮 that a drag
  doesn't also count as a click, and that dragging a tile doesn't move the window.
- "Countless in numbers" boxes stay where they are.

### What an expanded row shows (owner, 2027-01-01; idea for later, not built)

A setting for what opens under a stat's row: the other characters' values, as today, or the
stat's breakdown that is now only in its tooltip (e.g. "Items looted by quality").

- A setting, so it's saved in the profile (see "Profiles").
- Open: what a stat without a breakdown shows when "breakdown" is picked (suggested: the
  characters, as today).

### Coverage, login history and when you play (owner, 2026-12-19)

Done (PR #23, merged 2026-12-21). In game OK:

- **Coverage** in every stat's tooltip (see decisions).
- **When you play** (Time → When you play): seconds played per day, hour of the day and
  weekday, per character (local time, split at full hours). Rows show how many; the tooltip the
  most played; expanding a row compares characters.
- **Login history** (`char.history`): one entry per character per day at the first login: time,
  Countless's own time logged in, /played, level, addon version. Not shown yet.

Next, using that data:

- **A view of when you play:** a calendar of days played (which characters on which day) and
  an hours × weekday heatmap. Its own page, like the Dashboard.
- **Time per level for levels before the stat existed**, from the history and level-up dates.
  (Time per level itself is built, PR #39: batch C.)
- **Which version added a stat** and how much each update has counted.
- **Before install:** the game's achievement dates could give a rough timeline of when each
  level was reached (🎮 `GetAchievementInfo` completion dates on Forever).

### Other players' statistics (owner, 2026-12-21; first part built in PR #31)

The owner wants this in the first release: look at another player's stats. Two kinds, two ways:

- **The game's statistics of any player** (first release, decided 2026-12-21; **built, PR #31
  merged 2026-12-21; checks 75–77 passed**): target a player, then `SetAchievementComparisonUnit(unit)`, wait for `INSPECT_ACHIEVEMENT_READY`
  (✅ in the Forever reference) and read `GetComparisonStatistic(id)` for the same statistics
  `GameStats.lua` reads. Works on anyone, with or without Countless. Shown side by side with
  yours on hover (`/cl inspect`). Both functions are undocumented but return readable
  values, with no range limit seen (in game, 2026-12-21). Forever IRS already shows this, so on its own it doesn't set
  Countless apart.
- **Countless's own counters of another Countless player** (later release, decided 2026-12-21): both players need
  Countless; ask and answer over addon messages (`C_ChatInfo.SendAddonMessage`,
  `CHAT_MSG_ADDON`, both ✅), whisper channel, a small summary on request only, never
  broadcast. Needs a setting to refuse sharing. Guildmates are the exception: they share
  automatically ("Guild page", below).

It's an **inspect** view, not a comparison (owner, 2026-12-25): looking at their stats is the point
and comparing is a bonus. Everything players see about another player says "inspect";
"compare" stays for your own characters and the guild page.

A "Stats" button under the game's inspect window opens it too (owner, 2026-12-25; check 110).
In the Countless window it's an "Inspect target" button, not an entry in the character menu
(owner, 2026-12-25; check 111).
Merged 2026-12-25 (#72, #74, #75) after the owner tried it in game.

**The right-click menu entry is on hold, not in 1.0.0** (PR #73, 2026-12-25). Other addons report
that entries added to the game's unit menus can break the game's own entries, and the button
gives the same result. The owner asked for the entry and can overrule this.

### Inspecting: its own Dashboard, only WoW's stats (owner, 2026-12-25; built for 1.0.0, check 106 passed)

Inspecting a player only gives the game's statistics (30 of the 165 stats). Decided by
the owner, before 1.0.0:

- **A second set of Dashboard picks** for inspected players, saved in the profile
  (`inspectSummary`, up to 8). Right-click while inspecting changes this set;
  your own set stays as it is. Default: total kills, deaths, quests completed, most gold owned,
  killing blows, different bosses killed, flight paths taken, times hearthed.
- **Countless-only stats are hidden while inspecting**, in the pages and in search, whatever
  "Hide stats with no value" says. Game statistics without a value for that player still follow
  that setting.
- **Categories with no game statistic** (Skills, Loot, Rolls, Social, Time) are greyed out like
  Hardcore. Being on one when you switch to the player shows the Dashboard.
- **"Countless in numbers" is hidden** on the inspect Dashboard.

Honorable kills is left out: it isn't in the achievement comparison Countless reads. The inspect
window's honor data (`GetInspectHonorData`, `INSPECT_HONOR_UPDATE`) might have it, untested; not
built.

### Fair comparing (owner, 2026-12-25, after 1.0.0)

A character counted for 20% of its played time looks worse than it is next to one counted from
the start. Two things fix that wherever Countless compares characters:

- **Share of played time** next to stats only Countless counts: "500 (20% of played time)".
  Totals are never scaled up to a guessed 100%.
- **A "per hour played" switch**; totals are the default. It divides the total by the hours the
  stat was counted, or by the full /played for the game's lifetime numbers, and sorts by that.
  Ranking per hour needs a minimum of counted hours (10 to start with). Records (kind `max`)
  only show the plain number; so do stats without a `sinceTime`, which have no share either.

| Where | Share of played time | Per hour |
|---|---|---|
| Your own characters (the rows under an expanded stat) | Yes; today only in each row's tooltip (`ns.GetCoverage`) | Yes; everything needed is already saved |
| Inspect (`/cl inspect`) | Not needed: only the game's lifetime numbers | No: we know no way to read another player's /played. Possible for a guildmate whose saved copy has it |
| Guild page: one against one and the leaderboard | Yes | Yes |

Your own characters can come first: that part doesn't need the guild page.

### Guild page (owner, 2026-12-25, after 1.0.0)

- **A guild summary (start) page** with a leaderboard: a ranking per stat of the guildmates who
  have Countless, and a guild total.
- **Compare with any guild member**, without targeting them, stat by stat, in the same way as
  the inspect comparison: the window shows their value in each stat's row, and the row's tooltip
  adds yours ("You: ...").

**How it works** (owner, 2026-12-25): every guildmate with Countless keeps a saved copy of the
others' stats, so ranking and comparing also work while they're offline, with the numbers from
the last update (show its date).

- Sent as hidden addon messages on the guild channel (`C_ChatInfo.SendAddonMessage` with
  `GUILD`, `CHAT_MSG_ADDON`; ✅ in the Forever reference, 🎮 not tried).
- The full set is sent once, slowly; after that only what changed.
- When someone logs in, guildmates who are online send what they missed, also for members who
  are offline. The newest copy of a character wins.
- A setting turns sharing off.
- Where the game has a lifetime number, that's the one shared, ranked and compared.
- Sends can be refused while chat is locked down (`C_ChatInfo.InChatMessagingLockdown`): wait
  and retry.
- Guildmates without Countless aren't listed. The game's comparison can't fill the gap: it reads
  one player at a time, by unit.
- Copies live apart from the player's own characters in `CountlessDB` and never count in "All
  characters". Players compared by inspecting are still not saved.

**Fair comparing:** as in "Fair comparing" above, both one against one and on the leaderboard. So
each stat's `since` and `sinceTime`, and /played, are shared too.

**Against faked numbers** (owner, 2026-12-25). Full protection isn't possible: players can edit
their own saved file and the addon's code. These make faking harder and easier to spot:

- **Flag impossible numbers:** more than the played time allows, or a huge leap between updates.
- **The player's own addon wins over passed-on copies.** A copy passed on by someone else never
  replaces numbers received from the player directly, unless it's newer, and is replaced the
  next time they're online. 🎮 Check that `CHAT_MSG_ADDON` gives a sender we can trust.
- **Hide a player** from your own leaderboard.

No checksum or signature on the saved file: the code is public, so it's easy to get around.
No check of shared numbers against the game's statistics either (owner, 2026-12-25: little value,
since those stats already show the game's lifetime number).

Guild Ledger, Guild Ladder and Death Records (Forever) describe the same approach on CurseForge.
What sets Countless apart is the number of stats.

**New version message** (owner, 2026-12-29; built together with the guild page, not built): a
chat line at login when a newer Countless is out. Addons can't go online, so Countless learns it
from other players: it sends its version number in a hidden addon message to the guild and group,
and prints the line when someone answers with a newer one (🎮 not tried). It shows up only after
meeting a player who has already updated, and can't install anything. Countless only, not
SmartFlight.

To find out in game first: how much and how fast Forever lets an addon send to the guild.

To decide before building:

- Is sharing on by default, or only after the player turns it on?
- Which stats are never shared (names of mail recipients and the like)?
- When are copies deleted (sharing turned off, left the guild, not updated for a long time)?

### Hardcore (owner, 2026-12-21)

**Build plan approved by the owner 2026-12-29** (it replaces the table below where they differ):
health percentages are dropped (always secret), the survival stats count on every character, and
a Hardcore page lists them again with a Hall of the fallen. Five stacked pull requests; aim:
released before 2027-02-04.

Built so far: falls, breath, fatigue and causes of death; risky fights, emergency buttons and PvP
time; time without dying; the Hardcore page with the Hall of the fallen. Merged 2026-12-29
(#113-#116), in 1.1.0. Left out: Duels to the Death (the result message is unknown until seen on
the PTR or live).

The fifth, "Low health warnings" (2026-12-30, after the owner's test showed that a hook on the
game's red warning runs): for the version after 1.1.0. It counts in and out of combat; the health
it starts at is unknown.

Known risk: if moving a dead character to another ruleset gives it a new GUID, its old and new
entry both hold the game's lifetime numbers, and "All characters" counts them twice.

Forever's Hardcore ruleset (permadeath, own realms, optional Self-Found, Duels to the Death)
goes live on **2027-02-04** (Blizzard, WoW Weekly, Dec 2026). The owner wants a **Hardcore**
category with stats that matter when one death ends the character. Aim: ready for launch.
Shown for Hardcore characters (`C_GameRules.IsHardcoreActive()`, ✅; false on all four
normal rulesets).

**Before launch: a teaser and a disabled category** (owner, 2026-12-21; built in PR #38). Ships before
2027-02-04 so players see it coming:

- The **Hardcore** category is in the category list but greyed out and can't be opened. Its
  tooltip: "Coming with Hardcore on February 4" and a few of the planned stats.
- A **teaser** in the window (a line on the Dashboard page, under the title) counting down:
  "Hardcore arrives in N days. Countless will be counting your close calls." (N counts UTC dates) Shown from the
  first release on (planned by about 2027-01-04). Uses `GetServerTime()` against the launch time, 2027-02-04
  23:00 UTC; Hardcore rolls out region by region, so after that time the line says "Hardcore
  is here" until the player has a Hardcore character or a week has passed, then goes away.
- After launch the category opens on Hardcore characters. On other characters it stays greyed
  with "Play a Hardcore character to fill this in", unless an account-wide view has Hardcore
  characters to show. Counting starts in the release that builds the stats; until then the
  category stays disabled even after launch. Self-Found shown with `C_PlayerInfo.IsSelfFoundActive()` (✅).

**The catch: health is secret.** `UnitHealth` and `UnitHealthPercent` return secret values for
the player even out of combat (✅ in the Forever reference), so an addon can't compare them
with 5, 10 or 20 %. The owner's health ideas need a way around that, all 🎮:

- Hook Blizzard's low-health screen warning (`LowHealthFrame`, in Forever's UI code): when it
  shows = "low health". Only Blizzard's own threshold(s), not 5/10/20 %.
- A curve with `UnitHealthPercent(unit, true, curve)` whose result we can read, if any isn't
  secret.
- If neither works: drop the percentages and keep "close calls" from the other stats below.

| Stat | How | API |
|---|---|---|
| Times below 20 / 10 / 5 % health (owner) | see above | 🎮 likely not possible |
| …the same after a fall (owner) | above + a fall just before | 🎮 |
| Falls (in the air over ~1 s), longest fall (seconds) | `IsFalling` on the movement samples (Circles run, batch F) | ✅ |
| Deaths from falling (owner) | `PLAYER_DEAD` within ~1 s of landing, out of combat; cause from death recap if readable | ✅ / 🎮 |
| Times breath ran low (under 10 s), deaths by drowning | `MIRROR_TIMER_START` (`BREATH`) + `GetMirrorTimerProgress`; death while the bar is empty | ✅ 🎮 |
| Times in fatigue, deaths by fatigue | same, `EXHAUSTION` timer | ✅ 🎮 |
| Fights against elites / mobs 3+ levels above you, highest-level mob fought | target's `UnitClassification` and `UnitLevel` at `PLAYER_REGEN_DISABLED` | ✅ (target only) |
| Emergency buttons: Vanish, Feign Death, Ice Block, Divine Shield and the like, health potions and bandages used in combat | own `UNIT_SPELLCAST_SUCCEEDED` by spell ID; potions also the game's statistic 345 | ✅ (spell list per rank) |
| Times crowd-controlled | already counted (batch B); also shown here | ✅ |
| Hardcore deaths announced (others), by level | `HARDCORE_DEATHS` (✅, name only) + the message text | ✅ 🎮 text |
| Duels to the Death fought / won | `DUEL_REQUESTED` + the result message | 🎮 new feature, text unknown until live |
| Time PvP-flagged | `UnitIsPVP("player")` on `UNIT_FACTION` | ✅ |
| Time alive (this life), levels gained without dying | /played and levels of the character; on Hardcore a death is the end | ✅ |
| **Hall of the fallen**: every dead Hardcore character, with level, zone, cause, time played, date | the death details and last-20 deaths (batch C, built except the cause); Countless keeps dead characters' records | ✅ / 🎮 cause |

Checks once Hardcore is live (or on its PTR): the health workarounds, death recap fields after
a fall, drowning and fatigue, the Hardcore death and Duel to the Death messages, and whether
Countless sees `IsHardcoreActive()` true on a Hardcore realm.

### "Coming next" page and feedback (owner, 2026-12-22; built in PR #38)

A page in the window, like the Dashboard (opened by the "!" button beside the X), that shows players what's planned and how to ask for more. First release.

- **Planned stats:** a short, player-facing list in plain words, grouped like the roadmap's
  batches ("Coming soon: gold spent on repairs, time per level, distance by mount, flight path
  and swimming...", "With Hardcore: close calls, deaths from falling, Hall of the fallen").
  Kept in one small Lua table (`Coming.lua`), never dates or promises. This roadmap stays the
  home of the plan; the release checklist (`docs/release-workflow.md`) gets a step to refresh
  the table and drop what the release built.
- **Feedback text:** "Missing a stat? Found a bug? Tell us." with the CurseForge project page
  (comments) and the GitHub issues page. WoW can't open links, so each address sits in a
  read-only box that selects its text on click, ready to copy (Ctrl+C).
- The greyed-out Hardcore category's tooltip points here too.
- **Feedback page** (owner, 2026-12-30, to be consistent; a popup from 2026-12-29): the feedback
  text and addresses are a page in the window, opened by the envelope button beside the X. The left
  list holds only stats, so neither has a button there.
- Ideas for later (not planned): a GitHub issue template "Stat request", and a line in
  `/countless help` pointing to the page.

### 1.1.0

**Released 2026-12-30** (`v1.1.0` on 61bb56b, on CurseForge as a release file): everything merged since
1.0.0 (#108 to #135). The release checks passed on that version; 150 (the Hardcore page) needs a
Hardcore character and stays open.

### Before the first release (1.0.0)

Status: `1.0.0-beta.1` released as a beta on 2026-12-24, before the checks, `1.0.0-beta.2` (the
damage meter double count fixed) on 2026-12-25, and `1.0.0-beta.3` (the features merged since) on
2026-12-28, which also showed that CurseForge still builds after the GitHub account was renamed.
**1.0.0 released 2026-12-28** (`v1.0.0` on 043459c, live on CurseForge),
with new CurseForge screenshots (Dashboard,
kills per character, inspecting a player).

The owner's must-haves, collected from the decisions above:

- ~~Search box and "Hide stats with no value" (2026-12-17)~~: done (checks 39–43 OK).
- ~~The Achievements > Statistics look (2026-12-16)~~: done, looks right in game.
- Client-language notes in the README, CurseForge description and stat tooltips (2026-12-18):
  merged (PR #21), checked in game (64, 65). The CurseForge description has them too
  (written 2026-12-22).
- Dashboard page step 1 (2026-12-18; step 2 is a later release): done, checked in game.
- Jumps and `/roll` results (2026-12-21): both merged (PRs #28, #30); `/roll` checks 71–74 passed.
- The checks under "Needed for 1.0.0" in KitProbe's `/probe` window passed. The others, mount
  checks included, may stay open (owner, 2026-12-24). Done 2026-12-28, except 35 (the `/played` line at
  login; the time itself is counted), which the owner releases with. Closed 2027-01-01: no line is fine.
- Anything that polls (Circles run and the distance stats): measure the cost in game (check 99, passed).
- The remaining batches (2026-12-22): merged 2026-12-23 (PRs #45–#50); checks 94–105 are answered
  (duels, 97, on 2026-12-28).
- Other players' statistics, the game's statistics part (2026-12-21): merged (PR
  #31), checks 75–77 passed. In game: the event fires with the target's GUID and
  `GetComparisonStatistic` returns the game's text (8 deaths, 6g 13s 78c on another player), with
  no range limit (owner, 2026-12-21). Not saved across `/reload` (privacy; the owner can say if
  he wants a short capped list of past comparisons).
- Hardcore teaser and disabled Hardcore category (2026-12-21): built with the "Coming next"
  page (PR #38, merged 2026-12-22); checks 79 and 81 passed. The owner plans the first release
  within two weeks (by about 2027-01-04), so before Hardcore.
- "Coming next" page with planned stats and where to send feedback (2026-12-22): merged (same PR).
  It links to GitHub issues and the CurseForge page.
- ~~Create the CurseForge project~~: created 2026-12-22,
  https://www.curseforge.com/wow/addons/countless. The webhook is connected (2026-12-24).
- ~~Upload the CurseForge icon~~: done (2026-12-24).

### Flight routes and flight masters (owner, 2026-12-24; after 1.0.0)

Two more stats about flight paths. Not built.

- **Most flown routes:** flights per route, "Stormwind > Ironforge"; each direction is its own route.
- **Most visited flight masters:** landings per flight master.
- Two keyed stats under Travel > Getting around, per character and capped. Counting starts with
  the version that adds them: the game keeps no such numbers.
- How: `hooksecurefunc("TakeTaxiNode")` reads the destination with `TaxiNodeName(index)` (works
  inside the hook, check 8) and the start from the node whose `TaxiNodeGetType` is `CURRENT`. The
  route counts once `UnitOnTaxi` turns true, since buying can fail; the landing counts when the
  flight timer stops. Runs only per flight. 🎮 a `/reload` or logout in the air, and a failed purchase.
- Works in every client language, but names are saved in the client's language, so switching
  language starts new rows. Say so in the tooltip and README.

### Player kills and PvP stats (owner, 2027-01-01)

Built: player kills by class and level, solo kills and streaks (`Pvp.lua`); untouched kills and
duels, and 1v1 wins (solo kills and duels won) by how much damage they cost. Replaces the
"Levels of killed players" idea of 2026-12-25. 🎮 checks 190-195, above all 192: a real enemy
player kill.

Not built, not approved: names and rivals, deaths to players, battleground bests, highest PvP
rank, stealth stats.

### Time per dungeon (owner, 2026-12-26; after 1.0.0, not built)

How long you've spent in each dungeon. Today only the total (`timeInInstances`) and the visits per
instance (`instances`) are stored, so time from before the stat exists can't be split.

- **Stored:** seconds per instance name, per character: a keyed time stat under Dungeons and raids
  > Instances. Raids and other instances get rows too, as in `instances`.
- **How:** the timer behind `timeInInstances` also remembers the name (`GetInstanceInfo`) when it
  starts, and adds its seconds to that name whenever it stops or is flushed. No new events and no
  polling.
- Names are saved in the client's language, as for `instances`: switching language starts new rows.
  Say so in the tooltip and README.

### Distance travelled while dead (owner, 2026-12-26; after 1.0.0, not built)

How far you've travelled as a ghost, for example on the run back to your corpse.

- **How:** the movement samples already taken while moving (Batch F). A sample taken while the
  `timeDead` timer runs also adds to the new stat. No new events or polling.
- **The jump to the graveyard doesn't count:** a step faster than the way of travelling allows,
  and a loading screen, are already dropped.
- **Dungeons:** the game hides the position there, so distance inside isn't counted.
- **Today** a ghost's run counts under "Distance on foot" (or swimming), so also in
  "Distance travelled" and in "Steps (estimated)".
- **Open (suggested):** from then on, count a ghost's run only here and in "Distance travelled",
  not on foot, swimming or steps: a ghost takes no steps, and the ways still add up to the total.
  Distance already counted can't be split.

### Mobs left with loot (owner, 2026-12-28; after 1.0.0, not built)

"Chests left with loot" for mobs. It counts chests and quest objects only.

- **Counts (suggested):** +1 when a mob's loot is closed with something still in it, taken away
  again if you come back and empty it. A full bag counts too.
- **Not counted:** mobs you never open, and slots still being rolled for in a group.
- **Cost first:** the chest stat was limited to chests and objects because checking every slot of
  every corpse cost too much per loot. Look for a cheaper way before building.
- 🎮 Before building: what a corpse's loot gives with auto loot, when taking several corpses at
  once, and after skinning.

### PvP by area (owner, 2027-01-01; idea for later, not built)

Count PvP fights and player kills per area, Gadgetzan being one example.

- Deaths already save zone and subzone (`ns.PlaceName`); kills and duels would save the same
  when they happen, since a place can't be rebuilt later.
- Area names come in the client's language, so tell players: after changing language, the same
  area is listed twice.
- Open: what counts as a "fight" (duels, fights with enemy players, or both).
- Open: whether kills can be counted outdoors at all (check 192).

### Rolled highest, but didn't get it (owner, 2027-01-01; idea for later, not built)

How often you had the highest roll and the item still went to someone else, as with a +1 rule or a
tank taking it first. Lost rolls don't list these, since nobody beat you.

- Only for `/roll` with a loot master using Gargul (PR #142). The game's own group
  rolls normally give the item to the highest roll.
- `chatRollLog` (PR #142) keeps the last 100 items with every roll and the name awarded, so recent
  ones could be worked out afterwards. Roughly: it doesn't keep soft reserves or tie rerolls.
  Check what it keeps before building.
- Gargul's messages are read in English only. Say so in the tooltip and README.

### Not planned yet

- Showing the effects that go off by themselves (`stats.spellEffects`, saved since Most cast
  spell). Look at real data first: the list also holds hidden game spells.
- Jumps at the water's surface (owner, 2026-12-21: later). Jump presses while swimming aren't
  counted, since in water the key swims up. Revisit: find a way to tell a press at the surface
  from swimming up (`IsSubmerged()`, ✅ in the Forever reference, may be false at the surface; 🎮).
- Time swimming moved to batch E's movement time (2026-12-18: a clock read per movement event
  is cheap enough).

## Built and tested

Everything above that is marked done is merged to `main`. What was checked in game, and what is
still open, is only in `docs/in-game-checks.md` (one home, kit rule).
