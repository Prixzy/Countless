# In-game checks

Copy-paste commands for the open checks in `docs/metrics-catalogue.md` ("Needs in-game
verification"). They answer roadmap "Next" step 1. Every `/run` line fits in the chat box (under
255 characters). The hooks and test frames they create only last until `/reload`.

Every function used below is ✅ or 🆕 in the ForeverAPI reference (`d7ba56e`). Write the
answers in the "Result" lines, or paste the chat output back to the agent. Confirmed facts then
go into `../wow-addon-kit/flavors/forever/findings.md` too.

Start with the build number, so the results can be dated:

```
/dump GetBuildInfo()
```

Result (2026-12-15): `1.60.1`, build `71427`, `Dec 10 2026`, interface `16001`.

## 1. Blizzard's statistics

Open the Achievements window (`Y`), Statistics tab. Are the numbers filled in (deaths, quests,
gold looted, ...), or all `--` / `0`?

```
/dump GetStatistic(60)
/run local c=GetStatisticsCategoryList() print(#c, GetCategoryInfo(c[1]))
```

Result (build 71427): the Statistics window exists. Some stats show numbers, many `--`,
including every money stat. `GetStatistic` reads **52 of 197** stats with a value on this
character, money included (the window just doesn't show those). The full list, with IDs and the
command that lists them: `docs/game-statistics.md`.

Still open: the exact money text (coin icons, or plain numbers?):

```
/dump GetStatistic(328)
```

Result (build 71427): coin icons. `/dump` showed `30| 86| 86|` and `#GetStatistic(328)` is 144,
exactly the length of `30|TInterface\MoneyFrame\UI-GoldIcon:0:0:2:0|t 86|T…SilverIcon…|t 86|T…CopperIcon…|t`
(the game's coin text), and the icons render in chat. Note: the chat box turns a typed `|` into
`||`, so a `/run` can't search for `|` by typing it; use `string.char(124)`.

Icon for values from the game: `Interface\Glues\Common\Glues-WoW-Logo` shows in chat
(build 71427), and is the one picked. Shown with:

```
/run for _,x in ipairs({"Glues\\Common\\Glues-WoW-Logo","Glues\\MainMenu\\Glues-BlizzardLogo"})do local t="\124TInterface\\"..x print(x:match("[^\\]+$"),t..":16\124t",t..":24:48\124t")end
```

## 2. Jumps

```
/run hooksecurefunc("JumpOrAscendStart",function() print("jump","falling",IsFalling(),"swim",IsSwimming(),"fly",IsFlying(),"mount",IsMounted()) end)
```

Then try each of these, and note what's printed:

- one normal jump on the ground,
- press jump again while in the air,
- hold the jump key down,
- jump while swimming,
- press jump on a flying mount (ascend), on the ground and in the air (dropped 2026-12-21: there are no flying mounts on Forever).

What we want to learn: does a real jump print `falling false`, and do the other cases print
something that tells them apart?

Result (2026-12-19, build 71542, KitProbe): yes. `IsFalling()` is false for a jump from the
ground (26 presses), true for a press in the air (11); `IsSwimming()` is true in water (9).
No flying mounts exist on Forever (owner, 2026-12-21), so that case is dropped. Holding the key is check 70.

## 3 and 4. Chat message formats, and when messages are secret

This prints every system, loot, money, skill, XP and reputation message, or `SECRET` when the
game hides the text from addons:

```
/run local f=CreateFrame("Frame") for _,e in ipairs({"SYSTEM","LOOT","MONEY","SKILL","COMBAT_XP_GAIN","COMBAT_FACTION_CHANGE"}) do f:RegisterEvent("CHAT_MSG_"..e) end f:SetScript("OnEvent",function(_,e,m) print(e,issecretvalue(m) and "SECRET" or m) end)
```

Then:

- `/roll` out of combat, `/roll` in combat, and `/roll` inside a dungeon,
- loot an item and some money, alone and in a group,
- kill something that gives XP, gain reputation, get a profession skill-up.

And the format strings the messages are built from:

```
/run for _,k in ipairs({"RANDOM_ROLL_RESULT","LOOT_ITEM_SELF","LOOT_ITEM_SELF_MULTIPLE","YOU_LOOT_MONEY","LOOT_MONEY_SPLIT"}) do print(k,_G[k]) end
/run for _,k in ipairs({"COMBATLOG_XPGAIN_FIRSTPERSON","FACTION_STANDING_INCREASED","SKILL_RANK_UP"}) do print(k,_G[k]) end
```

Result (2026-12-19, build 71542, KitProbe, English client): `/roll` is readable **in** combat, outdoors (a roll of 81 recorded with the combat flag); dungeon not tested yet. Format strings: `LOOT_ITEM_SELF` "You receive loot: %s", `LOOT_ITEM_SELF_MULTIPLE` "You receive loot: %sx%d", `SKILL_RANK_UP` "Your skill in %s has increased to %d.", `FACTION_STANDING_INCREASED` "Reputation with %s increased by %d.", `COMBATLOG_XPGAIN_FIRSTPERSON` "%s dies, you gain %d experience." No real message of these kinds had been recorded yet when this was written (the strings are as printed, so the final full stop of the loot strings may differ: Countless reads the strings themselves, never copies them). Check 96 records real ones.

## 5. Hearthstone spell ID

```
/dump C_Spell.GetSpellInfo(8690)
/run local f=CreateFrame("Frame") f:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED","player") f:SetScript("OnEvent",function(_,_,_,_,id) print("cast",issecretvalue(id) and "SECRET" or id) end)
```

Then use the hearthstone, and cast a spell in and out of combat. Which IDs print, and are any
`SECRET`?

Result (2026-12-19, build 71542, KitProbe): the hearthstone cast is spell `8690` in `UNIT_SPELLCAST_SUCCEEDED`, not secret.

## 6. Damage meter

```
/dump C_DamageMeter.IsDamageMeterAvailable()
/dump C_CVar.GetCVar("damageMeterEnabled")
/run local f=CreateFrame("Frame") f:RegisterEvent("PLAYER_REGEN_ENABLED") f:SetScript("OnEvent",function() local s=C_DamageMeter.GetCombatSessionFromType(1,0) local t=s and s.totalAmount print("fight",issecretvalue(t) and "SECRET" or t) end)
```

Then fight something, **with the game's damage meter window turned off** (the default). After
each fight a `fight` line prints the fight's total damage. A number is
what we want; `nil` means the game keeps no data while its meter is off; `SECRET` means the
numbers aren't readable yet at that moment. If you can, repeat with the damage meter turned on.

Result (2026-12-19, build 71542, KitProbe): with the damage meter window off, a fight's total is readable after `PLAYER_REGEN_ENABLED` (`138`, Wetlands, outdoors). Dungeon fights not tested yet.

## 7. Position and facing (distance travelled, Circles run)

```
/dump UnitPosition("player"), GetPlayerFacing()
```

Outdoors, then in a fight outdoors, then inside a dungeon. Five numbers outdoors means distance
and Circles run work there. The ForeverAPI probe got `nil` for both (with the game's "Map"
restriction on), so this decides whether they work at all.

Result (2026-12-19, build 71542, KitProbe): both work **outdoors**, also on a flight path; the
4th return of `UnitPosition` (map ID) was **0**, so it can't tell maps apart (kit `findings.md`).
Circles run counted in game (checks 53–56). Still open: in a fight, and inside a dungeon.

## 8. Flights

At a flight master:

```
/run hooksecurefunc("TakeTaxiNode",function(i) print("taxi",i) end)
/dump FlightMapFrame and FlightMapFrame:IsShown(), TaxiFrame and TaxiFrame:IsShown()
```

Run the `/dump` while the flight map is open: which of the two windows is it? Then take a
flight: does `taxi` print?

Result (2026-12-19, build 71542, KitProbe): the flight map is the classic `TaxiFrame` (`FlightMapFrame` is nil), and a `hooksecurefunc("TakeTaxiNode")` hook fires for every flight, also for an addon's own call (kit findings.md).

## 9. Emotes

```
/run hooksecurefunc(C_ChatInfo,"PerformEmote",function(e,t) print("emote",e,t) end)
```

Then `/dance`, `/hug` with a target, and an emote from the emote menu. Does `emote` print for
each?

Result (2026-12-19, build 71542, KitProbe): the hook fires for `/dance` (`DANCE`) and `/hug` (`HUG`).
`READ` was recorded too, twice, although nobody typed it: probably the game's own animation when
the map opens, so Countless skips `READ` when `suppressMoveError` is true (not yet seen in game;
check 98 shows it). The emote menu wasn't tested.

## Feature test

Numbered feature checks. 1–38 started on build 71427, later ones on 71542. Results go here,
also for checks first listed in a PR description (71–74 come from PR #30, 75–78 from PR #31; 62–68 come from PRs #15, #21, #22, #23,
merged 2026-12-21). `/probe` (kit KitProbe) lists the open ones.
Since 2026-12-22 most of them are recorded while playing instead of judged by hand, and some share
a `/probe` row: 72 is in 71, 84 and 92 are in 91, the mount part of 86 is in 62. The mount parts
of 62, 86 and 100 are the one row "Riding" (2027-01-01), 183 and 204 are "No number lost in a
/reload", and 190, 191 and 195 are "Duels with a friend". "Not needed in game" means an automated
test proves it.

| # | Check | Result |
|---|---|---|
| 1–3 | Ledger icon on the minimap, Titan Panel and the AddOns list | OK (2026-12-15) |
| 4–12 | Window: `/cl` and minimap toggle, X and Escape close, position kept over `/reload`, 9 categories, scrolling, "counted since" and zones tooltips | OK (2026-12-15) |
| 13–16 | Live session time, alt in the picker, "All characters" sum, two-click remove | OK (2026-12-15) |
| 17 | Logins: log out to character select and back in. `logins` +1 | OK (2026-12-16) |
| 18 | Reloads: `/reload`. `reloads` +1, `logins` unchanged | OK (2026-12-16) |
| 19 | Gold: sell something, buy something. Gold earned and Gold spent change by those amounts | OK (2026-12-16), to the copper |
| 20 | Zones: cross into another zone. Zone changes +1, the zone in the "Zones visited" tooltip | OK (2026-12-16) |
| 21 | Fights: one fight. Fights +1, Time in combat grows by about its length | OK (2026-12-16) |
| 22 | Quests: accept one (`questsAccepted` +1), turn one in (`questsCompleted` +1, also in the Quests completed tooltip) | OK (2026-12-16) |
| 23 | Instances: enter a dungeon. Instances entered +1, its name in the Instances tooltip | OK (2026-12-16), in The Hall of Thanes |
| 24 | `/reload` inside the dungeon: Instances entered unchanged | OK (2026-12-16) |
| 25 | Leave and enter again: Instances entered +1 | OK (2026-12-16) |
| 26 | Level-up: Level-ups +1, new level shown in the character picker | OK (2026-12-16) |
| 27 | XP across a level-up: `xp` grows by (old max − old XP) + new XP | OK (2026-12-16): 358/400 → 8/900, xp +50 |
| 28 | Deaths: die once (`deaths` +1), log out dead and back in (no change) | Failed on main (2026-12-16): a login as an unreleased corpse (which releases to a ghost) counted the death again; a `/reload` as a corpse, and a login or `/reload` as a ghost, didn't. OK with the fix (PR #14, 2026-12-16) |
| 29 | Combat → Kills matches the game's Statistics window | OK (2026-12-16) |
| 30 | Wealth → Income, Spending, Auction house match `GetStatistic` (the game window shows `--` for money) | OK (2026-12-19): matched the game; travel gold differed only by the 14 flights taken after the run (2,376c) |
| 31 | Travel → Getting around and Consumables match the game's Statistics window | OK (2026-12-19) |
| 32 | WoW logo after the names of game values and of stats only WoW counts (also while they show `--`), not after Countless's own (e.g. Logins) | OK (2026-12-19), before `--` rows got the logo (2026-12-28, that part not checked in game) |
| 33 | Deaths tooltip: lifetime from the game, plus Countless's own count and since when | OK (2026-12-19) |
| 34 | Dungeons and raids → "Different bosses killed": the tooltip lists the bosses | OK (2026-12-19) |
| 35 | Log in: one /played line in chat, no Lua error; `/reload` prints none So far (2026-12-25, build 71619, KitProbe): no Lua error; three `TIME_PLAYED_MSG` per load, the chat line not checked. | closed (2027-01-01): no line shows at login, and that is fine, the time is counted. Before: Owner 2026-12-27 00:36: failed, "No /played line at all". KitProbe (2026-12-28): no Lua error, and a login has one `TIME_PLAYED_MSG` more than a `/reload` (4 and 3), so Countless asks once per login; "Time logged in" matches the total. Why no line shows in chat isn't known. A typed `/played` prints once (owner, 2026-12-28) |
| 36 | Time → "Time logged in" matches `/played` total (with the WoW logo; tooltip "from /played" and Countless's own count), and ticks up while the window is open and after a `/reload` | OK (2026-12-19) |
| 37 | Type `/played` after login: it prints as usual | OK (2026-12-19) |
| 38 | Level-ups: every character shows level − 1 with the WoW logo (alts too, and the sum under All characters); tooltip "Lifetime, from the character's level" plus Countless's own count | OK (2026-12-16) |
| 39 | `/cl`: a search box above the categories (magnifier and "Search" hint), all categories fit below it, and "Hide stats with no value" at the bottom left is readable | OK (2026-12-19) |
| 40 | Click the box and type `gold`: no key bindings fire (no spellbook, no movement); the right side shows "Wealth: ..." banners with only gold stats, no category lit | OK (2026-12-19) |
| 41 | Type `combat`: the whole Combat category; `zzz`: "No stats match"; the clear button (x) brings back the category; clicking a category also clears the search | OK (2026-12-19) |
| 42 | In the box, Escape leaves it without closing the window; a second Escape closes the window | OK (2026-12-19) |
| 43 | Tick "Hide stats with no value": `--` rows disappear, 0 rows (e.g. Deaths 0, UI reloads 0) stay. `/reload`, reopen: still ticked | OK (2026-12-19) |
| 44 | Things opened (`/probe`, recorded): open a chest: +1. Open a lockbox or clam from your bags: +1. Mine a vein or pick a herb: no change. Failed 2026-12-25 (build 71619, KitProbe): a loot at 14:46 with an opening cast and chest-like items sent no `CHAT_MSG_OPENING`, the only thing counted then. Counts the loot source since (#83). 2026-12-25 23:21: the recording came from a build without the fix, but shows what the game gives: `GameObject` for the chest, `Item` for a clam; replayed through #83 in a test it counts both. On main 6285a25 a mined vein didn't change it (OK, 2026-12-25 23:32). 2026-12-25 23:38 (KitProbe): a chest took it 0 to 1 when its loot closed, and opening the same chest again changed nothing | OK (2026-12-25, build 71619): chest in game; the clam by its recorded source and an automated test |
| 45 | Gear slots changed (finding 5): log in and `/reload` without changing gear: no change. Swap one item: +1 | OK (2026-12-19) |
| 46 | Groups joined (finding 5): join a group: +1 (passed, `/probe` recording of 2026-12-27: nothing to 1, counted once). Then `/reload` while still in the group: no change | OK (2026-12-28, KitProbe): the join took it 1 to 2, and it was still 2 after 6 `/reload`s in the group (a later +1 at 22:54 was a new group joined after a reload) |
| 47 | Times crowd-controlled (finding 6): note what a stun plus a silence at the same time counts (1 or 2) | closed (2027-01-01): each effect counts once, so two at once count as 2 (roadmap). |
| 48 | Corpse runs: die in a dungeon, release, run back in. Corpse runs back in +1, Instances entered unchanged. Hearth out, come back: Instances entered +1 | OK (2026-12-26, build 71619, KitProbe: corpse run +1 and no new entry; hearthing out and coming back is covered by `tests/test_stats.lua`) |
| 49 | Deaths after a resurrection: die, take a resurrection before releasing, die again out of combat (e.g. a fall): `deaths` +2 in all | not needed in game (2027-01-01): `tests/test_stats.lua`, "a death counts once", covers a resurrection with and without an event. |
| 50 | `/reload` within a second of logging in (before the /played line): a second /played line prints, and Time logged in keeps ticking | not needed in game (2026-12-22): `tests/test_played.lua` covers a `/reload` before the answer |
| 51 | Login zone: in a zone never visited before, log out and in: it shows 1 in the Zones visited tooltip | not needed in game (2026-12-22): `tests/test_stats.lua` covers the login zone |
| 52 | Character menu with more than 16 rows (headers count): mouse wheel and the arrows scroll it; the scroll arrows show | OK (2026-12-19) |
| 53 | Circles run (check 7 first): outdoors, run 3 small circles (hold W, turn with A or the mouse) without stopping. Circles run +3, Most circles in a row 3 (Travel → Movement) | OK (2026-12-19) |
| 54 | Turn on the spot a few times, then strafe left and right (Q/E) for a while: no change | OK (2026-12-19) |
| 55 | Run one big circle (about 50 yards across) and a slow walk circle that takes over 30 seconds: no change | OK (2026-12-19) |
| 56 | Run 1 circle, stop for 3 seconds, run 1 more: Circles run +2, Most circles in a row stays 3 | OK (2026-12-19) |
| 57 | Mounted circles count too; a flight path and a dungeon count nothing and print no Lua error | not needed in game (2027-01-01): `tests/test_circles.lua`, "circles run on a mount count too" and "no position (an instance) and flight paths". |
| 58 | Whispers sent (PR #15 step 8): whisper a player, then a Battle.net friend: Social > Chat > Whispers sent +2 | OK (2026-12-19) |
| 59 | Guild messages sent (PR #15 step 9): write a line in guild chat in town and one in a dungeon; a guildmate writes one: only your own lines count. If the dungeon line is missing, the sender was secret there | not needed in game (2027-01-01): `tests/test_stats.lua`, "guild messages sent: own only". Before: KitProbe: your own lines counted outdoors and in a city (2026-12-26), and in Excavation Site: Wetlands (2026-12-28). |
| 60 | Trades (PR #15 step 10): finish one trade, cancel one: Trade windows opened +2, Trades completed +1, Trades cancelled +1 | OK (2026-12-19) |
| 61 | Items destroyed (PR #15 step 11): destroy one junk item, then start destroying another and cancel the dialog: Loot > Items destroyed +1 | OK (2026-12-19) |
| 62 | Mounts summoned (PR #15 step 2): mount up, dismount, take a flight: +1, not 2 | open |
| 63 | Loot rolls (PR #15 step 4): open a loot window, roll need, greed and pass in a group, take a screenshot: each goes up by 1 | OK (2026-12-28, KitProbe): need, greed and pass each counted in a group; the screenshot +1 is from an earlier session |
| 64 | Language note (PR #21 step 1): Dungeons and raids, hover Different bosses killed: "English game client only" | OK (2026-12-21, build 71542): the line is in the recorded tooltip |
| 65 | Language note (PR #21 step 2): Travel, hover Zones visited: the language line, wrapped inside the tooltip | OK (2026-12-21) |
| 66 | Contrast (PR #22 step 6): the empty tiles' "+" and hint, the "Countless in numbers" heading, and the "(Normal)", realm/level and "(Alt)" notes in expanded rows are readable | OK (2026-12-21) |
| 67 | Coverage (PR #23 step 2): `/reload` and hover Logins again: the percentage is the same or slightly higher, never a jump | OK (2026-12-21); the 2026-12-19 recording agrees: no jump over its `/reload`s |
| 68 | Coverage (PR #23 step 3): All characters view: a percentage between the characters' own | OK (2026-12-21) |
| 69 | Jumps (PR #28 steps 1 and 2): jump 10 times standing on the ground: Travel → Movement → Jumps +10. Press jump in the air, while swimming and during a flight path: no change So far (2026-12-25, build 71619, KitProbe): 38 ground jumps counted, 5 presses in the air not; swimming and flight untested. | OK (2026-12-26, build 71619, KitProbe: ground presses counted, none while only swimming or flying) |
| 70 | Jumps (PR #28 step 3): hold the jump key while running: note how many Jumps it adds | OK (2026-12-26, build 71619, KitProbe: one press per hold, so holding adds one jump at most) |
| 71 | Rolls (PR #30 step 1): `/cl`: Rolls is the last category, just above Hardcore and Coming next, and all buttons fit without scrolling. Type `/roll` 3 times out of combat: Rolls +3, All rolls +3. Click "Different numbers rolled": 100 rows, your numbers counted. If nothing counts, `/dump RANDOM_ROLL_RESULT` and send the line | OK (2026-12-26, build 71619, KitProbe: `/roll` counted out of combat) |
| 72 | Rolls (step 2): `/roll 1000` and `/roll 5-5`: Other ranges used +2, Rolls (1-100) unchanged. Click it: "/roll 1000" and "/roll 5-5" rows; hover one for average, highest, lowest | OK (2026-12-26, build 71619, KitProbe: `/roll 1000` and `/roll 5-5` counted as other ranges) |
| 73 | Rolls (step 3): `/roll` during a fight: Rolls +1? If not, the game hid the message in combat (note it) | OK (2026-12-26, build 71619, KitProbe: counted during a fight) |
| 74 | Rolls (step 4): `/roll` inside a dungeon: Rolls +1? If not, the message is hidden there (note it) | OK (2026-12-26, build 71619, KitProbe: counted in The Hall of Thanes) |
| 75 | Compare (PR #31 step 1): target another player, `/cl inspect`: the window opens on "Inspecting: <Name>"; Deaths, Quests completed, Total gold acquired and Total kills show their numbers, hover shows their name and number with "You" and yours under it. The Dashboard heading has their name and no Hardcore countdown | OK (2026-12-26, build 71619, KitProbe and owner: inspecting worked and the numbers showed; see check 122) |
| 76 | Compare (step 2): a creature, yourself, or in combat: a chat line says why, nothing changes. | OK (2026-12-25, build 71619, KitProbe: creature, yourself and in combat each said why) |
| 77 | Compare (step 3, `/probe`): target a player, `/cl inspect`, then `/run InspectAchievements("target")`: the game's Achievement window shows their name and values, with no Lua error | OK (2026-12-28, owner; no Lua error in KitProbe) |
| 78 | Compare (step 4): `/reload`: the compared entry is gone, and `Countless.lua` in SavedVariables has no trace of the other player | not needed in game (2026-12-22): `tests/test_compare.lua` covers that nothing is saved |
| 79 | Coming next (PR #38 step 1): `/cl`: all 16 buttons (with Skills) fit without scrolling and the window looks right at your UI scale. The Dashboard shows the Hardcore countdown under the tagline and nothing overlaps it | OK (2026-12-26, owner) |
| 80 | Coming next (step 2): hover Hardcore: tooltip with the date and the planned Hardcore stats. Click it: nothing happens and it never lights up | not needed in game (2026-12-22): `tests/test_window.lua` covers it; the tooltip is looked at in check 79 |
| 81 | Coming next (step 3): click Coming next: the page is readable on the parchment. Click the GitHub box, Ctrl+C, paste in a browser: the address is right. Same for the CurseForge box. Type in the box: the address stays. Escape leaves the box; after closing the window, movement keys work | OK (2026-12-26, owner) |
| 82 | Coming next (step 4): on the page, type in the search box, then clear it: back on the page | not needed in game (2026-12-22): `tests/test_window.lua` covers it |
| 83 | Time stats (PR #39 step 1): `/played`, then `/cl` > Time > click Time per level: it opens to one row per level, and your level's time matches "Time played this level". Hover a level: each character's time on it So far (2026-12-25, build 71619, KitProbe): the recorded level time matches /played; the window rows not checked. | OK (2026-12-26, build 71619, KitProbe: the level time matches /played) |
| 84 | Time stats (step 2): die, wait 30 s, resurrect: Time dead rises by about 30 s and stops rising | OK (2026-12-26, build 71619, KitProbe: dead 292 s, Time dead +288 s, then stopped) |
| 85 | Time stats (step 3): `/afk`, wait 30 s, `/afk` again: Time AFK +30 s (if it stays 0, the game hides the flag: note it). Stand in a city for 30 s: Time resting rises, and stops when you leave | OK (2026-12-26, build 71619, KitProbe: AFK and resting both counted) |
| 86 | Time stats (step 4): ride a mount 30 s: Time mounted +30 s. Take a flight: Time on flight paths rises, Time mounted doesn't. Spend 1 min in a dungeon: Time in instances +60 s | OK (2026-12-26, build 71619, KitProbe: flights and dungeon time counted; riding waits for a mount) |
| 87 | Gold stats (PR #40 step 1): Damage your gear, open a vendor, Repair All: Gold spent on repairs rises by the repair cost. Buy one item: Gold spent at vendors rises, repairs doesn't. Sell one: neither rises | OK (2026-12-26, build 71619, KitProbe: repair cost and purchase counted apart, selling counted neither) |
| 88 | Gold stats (step 2): train a spell: Gold spent on training. Post an auction (deposit) and place a bid: Gold spent at the auction house | OK (2026-12-26, build 71619, KitProbe: training and an auction deposit counted) |
| 89 | Gold stats (step 3): take the money from an auction-sale mail: Gold from auction sales; from a mail a player sent: Gold from mail. Then loot some gold: Gold from mail doesn't rise. If sales show under mail, `/dump GetInboxInvoiceInfo(1)` with a sale mail selected and send the output | OK (2026-12-26, build 71619, KitProbe: an auction sale and a player's mail counted apart) |
| 90 | Gold stats (step 4): trade 1 copper to a player (and receive 1 back): Gold given / received in trades +1. Cancel a trade: nothing | OK (2026-12-28, KitProbe): 1 copper given and 1 received, each +1; a cancelled trade with 1 copper offered added nothing |
| 91 | Death details (PR #41 step 1): die once: Deaths > Levels died at and Places died in each gain an entry (hover for "Level N" and "Subzone, Zone") | OK (2026-12-26, build 71619, KitProbe: level, subzone, zone and the death log saved) |
| 92 | Death details (step 2): click Last deaths: a row with your level, subzone and zone, and today's date. Die in a dungeon too: it shows there | OK (2026-12-26, build 71619, KitProbe: the dungeon death is in the death log) |
| 93 | Death details (step 3): with "All characters" selected, Last deaths shows the deaths of every character, newest first, with the character's name | not needed in game (2026-12-22): `tests/test_deaths.lua` covers the merged list |
| 94 | Damage meter (batch A/D, `/probe`): fight twice and `/reload` between; Damage done grows by each fight once, a fight in a dungeon too. Recorded: session IDs, amounts, the first `EnemyDamageTaken` and `Deaths` entries, and whether a spell is listed twice (with a pet out) So far (2026-12-25, build 71619, KitProbe): six fights outdoors each counted once, also across `/reload`; a dungeon fight untested. A relog counted them again: fixed, check 115. | OK (2026-12-26, build 71619, KitProbe: every fight counted once, in the dungeon too, and across logins and reloads) |
| 95 | Damage meter in a dungeon: after a dungeon fight the player's entry is readable (not secret) when `PLAYER_REGEN_ENABLED` fires | OK (2026-12-26, build 71619, KitProbe: readable in The Hall of Thanes) |
| 96 | Loot and skill messages (`/probe`, recorded): loot a single item, a stack, a skill-up, some reputation, craft an item, catch a fish. Records which messages arrive, whether they're secret, and what `C_Item.GetItemQualityByID` says for a looted link | OK (2026-12-26, build 71619, KitProbe: each loot line counted with its stack, plus crafting, skill-ups, reputation and a catch) |
| 97 | Duel messages (`/probe`, recorded): duel someone twice, win once and lose once. Expect Duels +2 and Duels won +1, which confirms that argument 1 of `DUEL_WINNER_KNOCKOUT` and `DUEL_WINNER_RETREAT` is the winner | OK for a knockout (2026-12-28, KitProbe): won one (Duels +1, won +1), lost one (Duels +1 only), no Lua error. Fleeing not tried (check 127) |
| 98 | Activity counters (`/probe`, recorded): say and yell something, cast a few spells, target a few things, walk through two areas of a zone, use an emote from the menu, hearth, abandon a quest, open the map. Expect: each counter +1 or more, and Different emotes used has no READ from opening the map | OK (2026-12-26, build 71619, KitProbe: each counter went up; the map didn't count as READ) |
| 99 | Movement cost (`/probe`, recorded: the recorder logs the game's profiler numbers for Countless once a minute while you play; by hand it is): run around for a minute, then `/run for _,m in ipairs({0,1,4}) do print(m,C_AddOnProfiler.GetAddOnMetric("Countless",m)) end` (session average, recent average and peak, in ms). Expect well under 1 ms average | OK (2026-12-25; files up to 2026-12-28: session average at most 0.020 ms, recent at most 0.078 ms, one peak of 34.9 ms, otherwise at most 12.6 ms) |
| 100 | Distance and time (`/probe`, recorded): run, ride a mount, swim, take a flight and walk in a dungeon. Expect each way's distance and time to grow, none from the flight except Distance on flight paths, Zone changes and Places visited to go up while flying over a border (their tooltips say so), and nothing from standing still on a boat or zeppelin ride | OK (2026-12-26, build 71619, KitProbe: foot, swimming and flight each counted apart; boats are covered by `tests/test_movement.lua`; riding waits for a mount) |
| 101 | Loot roll results (`/probe`, recorded): in a group, as you play and in any order, roll need on an item, greed on one, pass on one and win one. A Greed counts under Rolls only if nobody picks Need. Expect Need and Greed rolls +1 for each of your rolls (won +1 for each win) and nothing for a pass. `/probe` ticks Need and Greed from Countless's saved counts, pass and win from the loot history. That a `/reload` counts nothing twice: `tests/test_lootrolls.lua` | OK (2026-12-28, KitProbe and saved values): need rolls 1 to 3, greed choices 4 to 6, pass 1, won 0 to 2 (rolled 62 and 42), all the same after two `/reload`s. Three Greeds had no number, so they count under Loot only; in the one looked at, someone had picked Need |
| 102 | Mail sent (`/probe`, recorded): send a mail with gold and an item, one with only text, and one cash on delivery; fail one (a name that doesn't exist). Expect Mails sent +3 (never +6, whether or not `MAIL_SEND_SUCCESS` fires), Gold mailed + the gold, COD +1, Items mailed +2, and no gold at vendors | OK (2026-12-26, build 71619, KitProbe: two mails counted, a failed one not; cash on delivery is disabled in the game (owner), so COD rests on `tests/test_mail.lua`) |
| 103 | Durability (`/probe`, recorded): die once and fight a while, repair, swap an item. Expect Durability points lost to grow by the death loss, and nothing from the repair or the swap | OK (2026-12-26, build 71619, KitProbe: the death loss counted, nothing from the repair) |
| 104 | Loot with auto loot (`/probe`, recorded): loot a few mobs and catch two fish with auto loot on, then loot one mob with it off. Expect Loot windows opened +1 for each loot and Fishing catches +1 for each catch. Records the order of `LOOT_READY`, `LOOT_OPENED` and `LOOT_CLOSED` So far (2026-12-25, build 71619, KitProbe): Loot windows opened +12 for 12 loots, mostly auto loot; fishing untested. | OK (2026-12-26, build 71619, KitProbe: 56 loot windows each counted once, auto loot on and off, one of them fishing) |
| 105 | A mail with gold or an item to a character who isn't in your guild, a friend or your own (`/probe`, recorded): the game asks you to confirm; wait 10 seconds, then confirm. Expect Mails sent +1. Records whether `SECURE_TRANSFER_CONFIRM_SEND_MAIL` fires | OK (2026-12-26, build 71619, KitProbe: confirm event fired, the confirmed mail counted once, unconfirmed ones not; a long wait is covered by `tests/test_mail.lua`) |
| 106 | Inspect Dashboard: target a player, `/cl inspect`. Expect: 8 tiles with the game's stats, no "Countless in numbers"; Skills, Loot, Rolls, Social and Time are grey. Right-click a tile to remove it, then right-click a stat in a category to add it. Stop inspecting: your own Dashboard is unchanged. After a `/reload` and inspecting again, your inspect picks are still there | OK (2026-12-28, owner). KitProbe: a tile added while inspecting was saved and not reset by the `/reload`, and your own Dashboard didn't change |
| 107 | Dashboard money: `/cl`, choose "All characters", Dashboard. Expect: money in a smaller font than the other numbers, no character name and nothing cut off, clear of the game's logo. Hover "Most gold owned": the tooltip says "Character: " and the name | OK (2026-12-26, owner) |
| 110 | Inspect window button: inspect a player. Expect a "Stats" button with the Countless icon under the window, bottom left, not overlapping anything (with and without Forever IRS). It opens their statistics. Then inspect again, target someone else, and click it: it opens the player the inspect window shows, or says to target them again | OK (2026-12-28, owner; no Lua error in KitProbe) |
| 111 | "Inspect target": `/cl` with nothing targeted: the button, top right, is grey. Target a player: it lights up; click it: their statistics. It overlaps nothing, also next to "Stop inspecting" and "Remove character". The character menu has no inspect entry. While inspecting, close the window (Escape) and open it again: your own stats | OK (2026-12-28, owner; no Lua error in KitProbe) |
| 112 | Ore veins mined (`/probe`, recorded): mine two ore veins, one that takes several swings. Expect Ore veins mined +2, one for each vein. 2026-12-25 23:21, on a build without the stat: two swings on one vein had the same source GUID, so a vein counts once. 2026-12-25 23:32, main 6285a25, owner's screenshots: one vein mined once gave Ore veins mined 0 to 1, Things opened unchanged at 0, Loot windows opened +1, Items looted +3 (1 ore, 2 stone) | OK (2026-12-25, build 71619): one vein in game; several swings by the recorded GUID and an automated test |
| 113 | Creatures skinned (`/probe`, recorded): skin two corpses. Expect Creatures skinned +2 | OK (2026-12-26, build 71619, KitProbe: one corpse, counted once) |
| 114 | Herbs picked (`/probe`, recorded): on a character with Herbalism, pick two herbs. Expect Herbs picked +2, and Chests and boxes opened doesn't change | OK (2026-12-26, build 71619, KitProbe: one herb, counted once, Chests and boxes opened unchanged) |
| 115 | Damage after a new login (fix for a double count found in check 94's session, 2026-12-25, build 71619): note Damage done in `/cl`, log out to the character screen, log in, don't fight, wait 30 s, `/reload`. Expect: unchanged. Then fight once: it grows by that fight only | OK (2026-12-25, owner by eye: Damage done no longer doubled after a relog; no KitProbe file) |
| 116 | Steps: `/cl`, Travel: note Steps (estimated). Run in a straight line, count 50 footsteps, stop. Expect: about +50 (45 to 55) | OK (2026-12-25, owner, male human, build not noted): 25 steps of the right leg, so 50, gave +49 (2355 to 2404) with the step length at 2.4 yards. Before the fix, roughly 20 steps gave +57 (6386 to 6443) at 0.83 yards |
| 117 | Steps on another race (`/probe`): check 116 on a very small or very large character (gnome, tauren). Expect: about +50 (45 to 55). If it's off, the step length needs a value per race (and sex): 2.4 x steps shown / steps counted | **Failed** (2026-12-26, owner): 50 footsteps showed 65 on a male tauren and 45 on a female gnome, so steps need a length per race and sex. On the roadmap; a new check comes with the fix |
| 118 | Dashboard star (`/probe`): `/cl`, open a category. Expect: a small yellow star after the name of each stat that's on your Dashboard, and no other. Right-click a stat without one (with room on the Dashboard): the star appears; right-click again: it goes. The star doesn't cover the value or the game's logo | OK (2026-12-26, owner). Note: the star is hard to see on the bright background |
| 119 | Chests left with loot (`/probe`, recorded): open a chest with Shift held (so auto loot is off), take one thing, close it: +1. Open it again and empty it: back down by 1. Loot another chest with several things in it with auto loot: no change. If a chest has coins, leave only the coins once: +1 | OK (2026-12-26 and 28, KitProbe): +1 on closing with loot left, -1 on emptying it; an auto-looted chest with several things didn't change it |
| 120 | The same chest twice (`/probe`, recorded): open a chest, close it without taking anything, open it again. Expect Loot windows opened +2, Chests and boxes opened +1, Chests and boxes reopened +1, Unique chests and boxes opened +1 (+0 if that kind was opened before), and no name cut off. Hovering the unique stat lists the chest and clam names with counts. With two clams or lockboxes of one name: opened +2, unique +1 at most. Check 44 (passed) saw only that a reopened chest isn't opened again | OK (2026-12-26, build 71619, KitProbe: one chest opened five times gave opened +1, reopened +4, listed by name; no lockbox or clam tried) |
| 121 | Tooltips say what a stat counts (`/probe`): `/cl`, open Combat and hover Times crowd-controlled; hover Deaths under Deaths; hover Unique chests and boxes opened under Loot; hover a tile on the Dashboard, then click it. Expect: a gold sentence under each name, then numbers in two columns, then grey notes, then green clicks, with one empty line between them, and nothing cut off. The tile says "Click to open its category", and does | OK (2026-12-26, owner) |
| 122 | Tooltips on characters and other players (`/probe`): pick All characters, click Deaths open and hover one character; target a player, `/cl inspect` and hover Deaths. Expect: the character's tooltip has the name and numbers but no explanation; the other player's shows their number and yours, one above the other | OK (2026-12-26, owner) |
| 123 | Share of played time (`/probe`): `/cl`, Dashboard. Expect: under the three boxes, "Countless was there for N% of my played time", not cut off; hovering it shows the two times, and "Played" matches `/played`. Choose All characters: the line says "all my characters'". | passed 2026-12-26 (owner; build not recorded): numbers right, no Lua errors; the line was hard to read, then OK in a dark box |
| 124 | Most crafted item (`/probe`, recorded): craft two different things, more of one than the other. `/cl`, Skills. Expect: "Most crafted item" shows the one you made most of and how many; clicking it lists both with their counts, by name (not "Item 123"); Items crafted grows by the total. After a relog the names still show within a second or two | passed 2026-12-26 (owner, commit 5878c6d with kit 3781b08): "seems to work great"; item names not recorded, the relog part not mentioned |
| 125 | Coming next scrolls (PR #101): `/cl`, Coming next: the list scrolls with the wheel and the scrollbar, the two address boxes stay at the bottom, and Ctrl+C still copies an address | OK (2026-12-28, owner looked at it in game and said to merge; the steps weren't reported one by one) |
| 126 | Duels lost, in the window (`/probe`): `/cl` > Combat: Duels lost is Duels minus Duels won, also for duels from before the update | OK (2026-12-28, owner: 2 duels, 1 won, 1 lost) |
| 127 | Duels lost, later (`/probe`): lose a duel by running from it (`/cl`, PvP): Duels +1, Duels lost +1, Duels won unchanged | not needed in game (2027-01-01): `tests/test_messages.lua`, "duels lost: fleeing". That the game's text has that form is to be checked by `/probe test` (KitProbe). |
| 128 | Feedback page (`/probe`): `/cl`: all 17 buttons fit above the checkbox and the window fits your screen. Feedback: click an address, Ctrl+C. Coming next: only the list, using the whole height | OK (2026-12-28, owner looked at it in game and said to merge; the steps weren't reported one by one) |
| 129 | WoW's statistics in their categories (`/probe`): `/cl`, Skills. Expect: under Skill levels and Recipes known, the same numbers as the game's Statistics window (Achievements), `--` where the game has none, and no Lua error | not needed in game (2027-01-01): all 25 IDs in the Skills category match the names the game gave (`tests/test_statistic_ids.lua`). |
| 130 | Creature type killed the most (`/probe`): `/cl`, Combat, Kills. Expect: a number and a creature type, such as "1,400 (Humanoid)", matching the game's Statistics window | OK (2026-12-30, KitProbe; no Lua errors) |
| 136 | Feedback page and icons, the left list (`/probe`): `/cl`: the left list has only stats pages and grey Hardcore, nothing is cut off, and the envelope beside the X shows as an envelope, not a green square (a new texture needs a full game restart) | OK (2026-12-30, KitProbe; no Lua errors) |
| 137 | Feedback page and icons, hover (`/probe`): move the mouse over the envelope, the "!" and the gear: each stays its size and shows a tooltip with its name and what it is for. Also while inspecting someone | OK (2026-12-30, KitProbe, on 61bb56b; no Lua errors) |
| 138 | Feedback page and icons, Feedback (`/probe`): click the envelope: a page, not a popup, and the line about Ctrl+C is easy to read (so are the two help lines under Settings). Click an address, Ctrl+C, paste in a browser. Click the address again, close the window: the keyboard walks | OK (2026-12-30, KitProbe, on 61bb56b; no Lua errors) |
| 139 | Feedback page and icons, Coming next (`/probe`): click "!": the Coming next page, with four headings and striped rows, nothing cut off (scroll to the end). Click any category: you leave it | OK (2026-12-30, KitProbe, on 61bb56b; no Lua errors) |
| 140 | Profiles, updating keeps your setup (`/probe`): before updating, change a Dashboard tile and tick "Hide stats with no value". Restart the game fully, `/cl`: the same tiles. Click the gear beside the X (a gear, not a green square): "Default" is in use and the box is ticked, nothing overlaps | OK (2026-12-30, KitProbe; no Lua errors) |
| 141 | Profiles, two characters (`/probe`): Settings, Create (the character's name). Remove a tile, change "Hide stats with no value", `/reload`: both stay. Another character: the old tiles and box. There, click the first one's profile: tiles and box change at once. Delete it (two clicks): both are on Default. Type in the name box: you don't move; after closing the window you can walk. Tick "Hide the minimap icon", `/reload`: gone; `/cl minimap` brings it back and unticks the box | OK (2026-12-30, KitProbe; no Lua errors) |
| 142 | Falls (`/probe`): note Falls and Longest fall (`/cl`, Travel, Movement). Jump on flat ground many times in a row: nothing changes. Jump off something high (a few seconds in the air, without dying): Falls +1, Longest fall about the seconds you were in the air | OK (2026-12-30, KitProbe, on 61bb56b; no Lua errors) |
| 143 | Breath (`/probe`): dive and stay under until about 10 seconds of breath are left, then come up: Breath nearly gone (`/cl`, Deaths, Close calls) +1, not +2. A short dive: nothing | OK (2026-12-30, KitProbe, on 61bb56b; no Lua errors) |
| 144 | Cause of death (`/probe`): die from a fall. `/cl`, Deaths: Causes of death shows Falling, and the newest of Last deaths ends in "falling" | open |
| 145 | Elites (`/probe`): target and fight an elite, then note `/cl`, Combat, Risky fights: Fights against elites +1 for that fight (not more). A mob 3+ levels above you: that row +1, and Highest level mob fought is its level | OK (2026-12-30, KitProbe, on 61bb56b; no Lua errors) |
| 146 | More damage than your health (`/probe`): while not in a group, fight long enough to take more than your full health while healing or eating through it, then live. `/cl`, Combat, Close calls: +1, and Biggest beating survived shows over 100%. An easy fight: nothing | OK (2026-12-30, KitProbe, on 61bb56b; no Lua errors) |
| 147 | Emergency buttons (`/probe`): in combat, use one (Evasion, Vanish, Feign Death, Divine Shield, Shield Wall or the like). `/cl`, Combat, Close calls: the number +1 and the row opens to the ability's name. Out of combat: nothing | OK (2026-12-30, KitProbe, on 61bb56b; no Lua errors) |
| 148 | PvP time (`/probe`): flag yourself with `/pvp`, wait a minute: `/cl`, Time, Other: Time flagged for PvP grows. It stops after the flag runs out | OK (2026-12-30, KitProbe, on 61bb56b; no Lua errors) |
| 149 | Time without dying (`/probe`): `/cl`, Deaths, Lives: Time without dying is about your time since your last death (a character that never died: its /played). Die, open it again: it starts near 0, and Longest time without dying is the earlier one or more. All characters: Time without dying says "per character", and the two records name a character | open |
| 150 | Hardcore page (`/probe`): on a normal character, `/cl`: Hardcore is grey, and hovering it says to play a Hardcore character. On a Hardcore character (PTR, or from February 4) it opens; after a death the Hall of the fallen opens to a row with name, level, place and cause | failed 2026-12-30: "Hardcore will not be out for a while. Can we bypass this somehow to test the page?" Needs a Hardcore character; not for 1.1.0 |
| 151 | Countless itself (`/probe`): `/cl`, click the FPS button at the bottom left, "Countless itself". Expect five rows, no "--" and no error. Then `/run local P=C_AddOnProfiler print(P.GetApplicationMetric(1), 1000/GetFramerate())`: two numbers about the same (the profiler's "tick" is a frame). If they differ, "per frame" is unproven and the label and tooltips must change (a frame rate cap may also cause it, not verified: note whether one is on) | OK (2026-12-30, KitProbe, on 61bb56b; no Lua errors) |
| 152 | Countless itself, saved (`/probe`): with the window closed, `/run print(C_AddOnProfiler.GetAddOnMetric("Countless",4))`, then `/reload` and `/cl`. Expect: "Highest CPU spike" at least that number, and "Most memory in use" no lower than before | OK (2026-12-30, KitProbe, on 61bb56b; no Lua errors) |
| 153 | Countless itself, memory unit (`/probe`): with the window open, `/run print(GetAddOnMemoryUsage("Countless"))`: the same number as "Memory in use", in KB (the window says MB from 1,024) | OK (2026-12-30, KitProbe, on 61bb56b; no Lua errors) |
| 154 | Countless itself, cost (`/probe`): `/run local t=debugprofilestop() UpdateAddOnMemoryUsage() print(debugprofilestop()-t)`. Under about 5 ms is fine. A high cost also ends up in the saved "Highest CPU spike", since our own read is timed | OK (2026-12-30, KitProbe, on 61bb56b; no Lua errors) |
| 155 | Groups joined with a declined invite (`/probe`; changed since check 46, which only tried a real join): invite someone who declines: Groups joined unchanged. Invite someone who accepts: +1. Run `/dump GetNumGroupMembers()` before the answer (1 or 0 expected) and after it. Leave, then accept someone else's invite: +1 | open |
| 156 | Dead (`/probe`): die, `/reload` before releasing, then press jump while lying dead (Jumps unchanged), then release (Spirit releases +1) | not needed in game (2027-01-01): `tests/test_miscounts.lua`, "a release after a /reload as a corpse counts" and "jump presses while lying dead or without control don't count". |
| 157 | Stunned (`/probe`): while a mob stuns you, press jump once, then wait a second: Jumps unchanged. Normal jumps: `tests/test_miscounts.lua`, "a press with no effect counts at once" | open. Failed 2027-01-01 (build not recorded): presses in a stun still counted and `HasFullControl()` said `true`. Fixed since: while an effect is active, a press counts only if the character leaves the ground |
| 158 | PvP category (`/probe`): `/reload`, `/cl`: no More from WoW, PvP is right after Combat, all buttons fit, no Lua error | OK (2026-12-30, KitProbe; no Lua errors) |
| 159 | The moved stats (`/probe`): PvP has Honor and duels, Battlegrounds and the four battlegrounds; no section header twice in PvP, Deaths, Skills or Character | OK (2026-12-30, KitProbe; no Lua errors) |
| 160 | Moved stats, all characters (`/probe`): choose All characters, open Character, then Social, Emotes. Expect: the totals look right, and "Most Alliance factions at Exalted" names a character | OK (2026-12-30, KitProbe; no Lua errors) |
| 161 | Moved stat on the Dashboard (`/probe`): right-click a PvP stat, `/reload`, `/cl`. Expect: it's still on the Dashboard | OK (2026-12-30, KitProbe; no Lua errors) |
| 162 | Hide stats from WoW (`/probe`): tick it under Settings (the gear). Expect: no row has the WoW logo, Consumables is grey, no Lua error | OK (2026-12-30, KitProbe; no Lua errors) |
| 163 | Hide stats from Countless (`/probe`): tick it too. Expect: the WoW box unticks itself and only rows with the WoW logo are left, plus "Gold from auction sales" without one while the game has no value for it | OK (2026-12-30, KitProbe; no Lua errors) |
| 164 | Inspecting with a box ticked (`/probe`): `/cl inspect` a player, open Character, then Social, Emotes. Expect: their stats show | OK (2026-12-30, KitProbe, on 61bb56b; no Lua errors) |
| 165 | Settings page fits (`/probe`): `/cl`, the gear: all boxes are inside the window, nothing overlaps | OK (2026-12-30, KitProbe; no Lua errors) |
| 166 | Performance button (`/probe`): open Countless. A red button at the bottom left with FPS, ping and MB, inside its edges, no category button behind it. Hover: labels for each | OK (2026-12-30, KitProbe, on 61bb56b; no Lua errors) |
| 167 | Performance page (`/probe`): `/cl`, click the FPS button: fourteen rows, no Lowest FPS rows, no gap. (Passed 2026-12-30 on the sixteen-row page: every "now" within its records, picking another character changes nothing, a second click opens the Dashboard. Only this new look is left) | OK (2026-12-30, KitProbe, on 61bb56b; no Lua errors) |
| 168 | Which ping is which (`/probe`): hover the game's own menu button (it may list home and world latency) and compare with the page, or `/run print(GetNetStats())`: third = home, fourth = world. Compare FPS with Ctrl+R. If the game shows neither, say so and the labels stay neutral | OK (2026-12-30, KitProbe, on 61bb56b; no Lua errors) |
| 169 | Hide performance (`/probe`): under Settings tick it: the button goes, and searching "memory" finds nothing of Countless's own. Untick: it's back | OK (2026-12-30, KitProbe, on 61bb56b; no Lua errors) |
| 170 | Performance on the Dashboard (`/probe`): right-click "Memory in use" on the page, open the Dashboard: a tile. Left-click it: the page opens | OK (2026-12-30, KitProbe, on 61bb56b; no Lua errors) |
| 171 | Performance while inspecting (`/probe`): `/cl inspect` a player: the button still shows, and the page shows your numbers | OK (2026-12-30, KitProbe, on 61bb56b; no Lua errors) |
| 172 | FPS lows in the background: note both lowest FPS, tab out for a minute, come back: neither has changed. Failed 2026-12-30: his background limit is 20 and the game settles at 21.1-21.5, and `GetFramerate` falls gradually after tabbing out, so a low can't be trusted. Replaced: lowest FPS is left out (check 167) | failed, replaced |
| 173 | Records kept (`/probe`): `/reload`: the session ones stay. Log out and in: they start over, the all-time ones stay | OK (2026-12-30, KitProbe, on 61bb56b; no Lua errors) |
| 174 | Hide stats that are 0 (`/probe`): tick it under Settings (the gear): all boxes stay inside the window, no stat row shows 0 (an opened Results row still lists numbers rolled 0 times), rows with "--" stay, the Dashboard is unchanged. Untick: the 0s are back | OK (2026-12-30, KitProbe, on 61bb56b; no Lua errors) |
| 175 | Countless in numbers (`/probe`): four boxes on the Dashboard with readable labels, "From World of Warcraft" much higher than before. Hover "With a value": "Showing 0" and "Showing --", and the three add up to "Unique stats counted" | OK (2026-12-30, KitProbe, on 61bb56b; no Lua errors) |
| 176 | Memory among all addons (`/probe`): `/cl`, click the FPS button, "Countless itself". "Memory among all addons" reads like "2.0 MB of 454 MB": the first number matches "Memory in use", the second is about "AddOn Memory" when you hover the game's menu button. Right-click the row and open the Dashboard: the tile shows the text whole | OK (2026-12-30, KitProbe, on 61bb56b; no Lua errors) |
| 177 | Low health warnings (`/probe`): fight until the screen edges flash red, then win or run. `/cl`, Combat, Close calls: Low health warnings +1. Recorded by KitProbe when the number grows | open |
| 178 | Low health warnings, hidden interface and world map | dropped 2026-12-30, never run: the Alt+Z half couldn't fail (back within 10 s is one warning anyway) and the map half missed a map already open. KitProbe now logs each time the warning shows and hides (`lowhealth` rows) |
| 179 | A lost roll (`/probe`): in a group, lose a roll to someone who made the same choice. `/cl`, Rolls, Lost rolls: "Loot rolls lost" +1, opening it shows the item, and "Beats you most" names them. No Lua error | open |
| 180 | A won roll (`/probe`): win a roll that someone else made the same choice on. "Loot rolls lost" doesn't change; if you'd lost that item before, its row now reads one more roll | open |
| 181 | Greed beaten by Need (`/probe`): pick Greed when someone picks Need. "Loot rolls lost" stays the same | open |
| 182 | Cursed or Blessed (`/probe`): after a roll someone else also made, `/cl`, Rolls, Luck: it says Cursed or Blessed with a number. Open it: "5 rolling" is how many of you made that choice | open |
| 183 | Lost rolls after `/reload` (`/probe`): note the numbers and rows under Lost rolls, `/reload`: all the same | open |
| 190 | Duel won untouched (`/probe`): over 30 s after a fight, low-health flash on: duel a friend who doesn't hit back, win, wait for combat to end. `/cl`, PvP: Duels won untouched +1, 1v1 wins and its damage rows +1, Players killed unchanged | open |
| 191 | Duel after taking hits (`/probe`), over 30 s after any fight: let them hit you once, then win. Untouched unchanged, Longest duel win streak grows, the 1v1 damage rows fit what you took | open |
| 192 | Killing an enemy player outdoors, not in a group (`/probe`), **before a release**: Players killed and Solo kills +1, class and level right, 1v1 wins +1 if they were the only player you killed, Untouched kills +1 only if nothing hit you. Die: Kills since your last death is 0, the longest stays | open |
| 193 | Killing a mob (`/probe`): Players killed and Solo kills don't change | open |
| 194 | Duel behind an absorb shield (`/probe`), over 30 s after a fight: take hits only on the shield, then win. Shows whether the damage meter counts absorbed damage as taken; the tooltip follows | not a check (2027-01-01): either answer is fine. An open question in the roadmap |
| 195 | Duel won after dropping low (`/probe`), over 30 s after a fight, low-health flash on: drop until the edges flash red, then win. 1v1 wins +1, 1v1 wins without low health unchanged | open |
| 200 | Gargul roll lost (`/probe`): in a party with a friend, Gargul on your side, start a roll for any item, both `/roll`, you lower, award it to them. `/cl`, Rolls, "Lost rolls: /roll" shows the item and their name | open |
| 201 | Gargul roll won (`/probe`): the same, you higher, award it to yourself. "Rolls you won against others" +1 | open |
| 202 | Gargul main and off spec (`/probe`): one of you `/roll`, the other `/roll 99`. Nothing is counted as lost | not needed in game (2027-01-01): `tests/test_gargul.lua`, "off spec beaten by main spec isn't lost; ranges stay apart" |
| 203 | Gargul reroll (`/probe`): after "Stop your rolls!" on a tie, both `/roll` again, then award. The reroll decides. A tie can't be forced, so it may stay open | not needed in game (2027-01-01): `tests/test_gargul.lua`, "a tie: the reroll decides" and the reroll tests after it |
| 204 | Gargul numbers after `/reload` (`/probe`): all the same | open |
| 205 | A cast counts for its spell (`/probe`, recorded): cast any spell. That spell's count under Combat, "Most cast spell" grows by 1 | open |
| 206 | A proc isn't a cast (`/probe`, recorded; paladin): fight with Seal of Command until its extra hit goes off. Only casting the seal counts; the extra hit sends no `UNIT_SPELLCAST_SENT`. The Countless feature isn't merged until this (or its `/run` test line) confirms it | open |
| 207 | The new Dashboard and search (`/probe`): the square with a star left of a picked stat, the trash can on hover, the list from an empty box, and a clickable section title in search results opening its page at that section | open |
| 208 | Drag a Dashboard box (`/probe`): onto another they swap, onto an empty one it goes last, outside nothing changes; a drag never clicks the box or moves the window | open |

Own counts for checks 17–28 (the window shows the game's lifetime number for deaths and quests
completed, so read Countless's own count here). The longer `/run` lines didn't fit in the chat
box, so: run the first line once after each login or `/reload`, then `/dump C` before and after
each step. For check 27, also `/dump` the XP.

```
/run C=CountlessDB.chars[UnitGUID("player")].stats
/dump C
/dump UnitXP("player"),UnitXPMax("player")
```

For checks 53–57, watch the two numbers with:

```
/dump C.circlesRun, C.circlesInARow
```

For checks 71–74, watch the saved 1-100 rolls with (after the `C=` line):

```
/dump C.rolls
```

For checks 69 and 70, watch the number with:

```
/dump C.jumps
```

The game's money statistics for check 30 (copper values in coin icons):

```
/run for _,i in ipairs({328,333,326,921,1146,1148,330,331}) do print(i,GetStatistic(i)) end
```

Compare, step 0 (2026-12-21, owner, another player targeted): `SetAchievementComparisonUnit("target")`
fires `INSPECT_ACHIEVEMENT_READY` with the target's GUID; `GetComparisonStatistic(60)` and `(328)` print
"8" and "6 13 78" with coin icons, the same format as `GetStatistic`. No range limit seen. Not
tested: the other faction, and without `NotifyInspect` (the plan doesn't call it).
