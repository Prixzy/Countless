# Countless architecture

Counts everything your character does, from jumps to /roll results.

## Files (load order, from `Countless.toc`)

| File | Role |
|---|---|
| `Database.lua` | SavedVariables defaults and migration (`ns.InitDB`), this character's entry (`ns.InitCharacter`, `ns.RemoveCharacter`). No UI. |
| `Metrics.lua` | The list of metrics (`ns.METRICS`; a `language` field marks English-only or name-storing metrics, `ns.IsEnglishClient`), changing stats (`ns.Add`, `ns.SetMax`, `ns.AddKeyed`) and reading them for one or all characters (`ns.GetStat`, `ns.GetOwnStat`, `ns.GetSince`). A metric with a `game` field also has the game's own statistic; `gameOnly` ones come only from there. No events, no UI. |
| `About.lua` | The tooltip texts of every metric (`ns.ABOUT`: `{ about, note }` by id), copied onto the metrics at load as `metric.about` (what it counts, shown under the title) and `metric.note` (an optional caveat). Loaded right after `Metrics.lua`. `tests/test_about.lua` fails for a metric without a text. |
| `GameStats.lua` | The game's own statistics (`ns.ReadGameStats`, `ns.ParseStatistic`): reads `GetStatistic` for every metric with a `game` ID, plus every "<Boss> kills (<Instance>)" statistic, into the character's `game` table; for a `named` metric also the name in the value (`ns.ParseStatisticName`) into `game.names` (one reader, `ReadStatsInto`, shared with inspecting). Also inspecting another player (`ns.CompareWith`, `ns.ClearCompared`, `ns.compared`, below). |
| `MoreStats.lua` | WoW's own statistics without a stat of their own, placed in the categories (`ns.SyncWowStats`, `ns.MarkWowMoney`), see "WoW's own statistics". |
| `InspectButton.lua` | The "Stats" button under the game's inspect window, see "Inspecting another player". |
| `Profiles.lua` | Named sets of settings (`CountlessDB.profiles`): `ns.Profile()` returns the settings in use, `ns.ProfileName`, `ns.ProfileList`, `ns.UseProfile`, `ns.CreateProfile` (a copy of the one in use) and `ns.DeleteProfile`. The logged-in character's profile always applies, whoever the window shows. |
| `UI.lua` | Formatting (`ns.FormatCoins`, `ns.FormatNumber`, `ns.FormatDuration`, `ns.FormatDate`, `ns.ClassColored`) and frame helpers (`ns.CreateButton`, ...). |
| `Core.lua` | Event frame, `ADDON_LOADED`, `/countless` command. |
| `Circles.lua` | Circles run (`ns.CircleSample`, `ns.ResetCircle`, thresholds in `ns.CIRCLE`): spots a full circle from position and facing samples. Pure logic, no WoW API; fed by `Tracker.lua`. |
| `LootRolls.lua` | Group loot rolls from the loot history: `ns.OnLootHistoryDrop` counts a finished drop (winner known or everyone passed) once, remembering `encounterID-lootListKey-startTime` of the last 50 in `CountlessCharDB.lootDrops` (so a `/reload` doesn't count it again). Saved as `stats.lootRolls = { need/greed/other = { [roll] = { rolled, won } } }`; passes and "no roll" are never counted (passes are under Loot). Reading: `ns.GetLootRolls`, `LootRollTotals`, `LootRollsOf`, `LootRollAverage`, `LootRollRows` (groups of ten). A finished drop also saves who you rolled against, when two or more players made the winner's choice: `stats.lootContests = { need/greed/other = { [rollers] = { rolled, won } }, lastWon, lastTime }`, `stats.lootItems = { [itemID] = { name, quality, lost, won, outranked, last, recent } }` (`recent`: the last 5 losses) and `stats.lootRivals = { [GUID] = { name, class, met, higher, lostTo, wonFrom, last } }`, each at most 500. A choice beaten by a higher kind counts as `outranked`, not lost. Every field read from the game is checked: an unreadable name or GUID skips that player, an unreadable link the item. Reading: `ns.GetLostRolls` (cached until something is saved or a character removed; call `ns.ForgetLostRolls` after changing the data), `LostRollCount` (all losses from the contests, epics from the items), `LostItemRows`, `BeatenBy`, `RivalRows`, `RivalName`. Luck: `ns.Luck(charKey)` works out how many of 100 players with the same contests you'd be luckier than (exact up to 300 contests, a normal curve above), cached with the lost rolls; `ns.LuckRows`. |
| `GargulRolls.lua` | `/roll` for a loot master using Gargul: its English chat messages (our own patterns; Gargul is All Rights Reserved) open an item (`ns.OnGargulMessage`), each group member's first `/roll` is taken (`ns.OnGargulRoll`; strangers are ignored, but not a member whose name or surname isn't loaded), "Stop your rolls!" or the announced time closes it, and the award message saves it (else after 10 minutes or at logout, `ns.SaveGargulRolls`). In a raid only the leader, an assistant or the loot master is believed (sender GUID). A tie you're in waits for every tied player to reroll (plain `/roll`, even before the round closes, or the item rolled out again) until the award, another item or 10 minutes. A new round nobody rolls in leaves the old one standing. A loss saved at an award is undone (`ns.UndoLoss`) if the same item is then awarded to you (a second copy). Hidden chat or a messaging lockdown drops the open item. Saved with `ns.RecordContest` (`LootRolls.lua`) in `stats.chatContests`, `chatItems`, `chatRivals`, plus `chatRollLog` (last 100 items). A roll is lost only if the player who got the item beat you (without an award message: if anyone did). A `chatContests` count can have a third number: not the highest roll, but not lost. |
| `Rolls.lua` | `/roll` results: the roll message's pattern built from the client's `RANDOM_ROLL_RESULT` (`ns.RollPattern`, every language, positional `%1$s` forms too), the player's own rolls saved per range (`ns.AddRoll`, `ns.OnSystemMessage`), and reading them for the window (`ns.GetRolls` merges all characters, `ns.RangeSummary`, `ns.OtherRanges`). Limits in `ns.ROLLS`. |
| `Dangers.lua` | Time without dying (`char.life`, `ns.CurrentLife`, `ns.LifeEnds` at each counted death), falls, breath and fatigue, what killed the character, low health warnings (`ns.LowHealthShown`, `ns.LowHealthHidden`), risky fights (`ns.RiskyTarget`) and fights survived after taking more damage than the max health (`ns.BeatingStart`, `ns.BeatingDamage` from `Damage.lua`, `ns.BeatingClose`). Pure logic, times passed in: `ns.FallLook` (a fall is `IsFalling()` for over `ns.DANGER.FALL_MIN`), `ns.BarStart`/`ns.BarStop` (the breath and fatigue bars), `ns.DeathCause` (`fall`, `drown`, `fatigue` or `unknown`; `ns.CauseName` gives the word). |
| `Deaths.lua` | Death details: the place name (`ns.PlaceName`: "Subzone, Zone", or the zone alone), the saved log of the last 20 deaths (`ns.RecordDeath`, `char.deathLog`, oldest dropped) and reading it for the window (`ns.GetDeathLog`: one character, or all merged by time with the name; `ns.DescribeDeath`). The "Last deaths" metric uses `compute`/`details` with the character key as their second argument. |
| `Money.lua` | Where gold goes and comes from: `ns.MoneyChanged(diff, now)` gives a change of money to one cause or none (contexts `ns.MoneyContext`, marks `ns.MarkRepair`, `ns.MarkMail`, `ns.MarkQuestMoney`, `ns.ClearMoneyContexts`), and `ns.TradeAmounts`. Pure logic. What matches nothing stays only in Gold earned and spent, so causes never add up to more than those. |
| `Timers.lua` | Time in a state (`ns.SetTimer(id, on, now)`, `ns.FlushTimers(now)`; state in locals, so a `/reload` or login reads every state again and offline time is never counted), `ns.RaiseLevelTime` for the game's own "time played this level", and reading the time per level for the window: `ns.AverageLevelTime` (finished levels; the current one while none is finished) and `ns.LevelTimeRows` (the row opens to one row per level instead of one per character; with all characters each level is their average, and each level's tooltip lists every character's time). |
| `Damage.lua` | The game's damage meter (`C_DamageMeter`): `ns.ReadDamageMeter` adds each session's *growth* (new amount minus what was counted for that session ID; a lower amount means a reset and counts all of it) for damage done, healing, absorbs, damage taken, avoidable damage, interrupts, dispels, overkill and per-spell damage (the 100 biggest, `char.stats.spellDamage`, keyed by spell ID). A session's spell list can hold one spell ID more than once (yours and your pet's), so `SumSpells` adds it up per ID before comparing; a list with anything hidden waits for the next read. Remembers every session the meter still lists in `CountlessCharDB.meter = { top, sessions = { [id] = counted } }` so neither a `/reload` nor a new login counts one again (the meter keeps sessions across logins; an empty list is ignored, as it may not be loaded yet, and an amount that reads 0 where one was counted is left as it was); a session that couldn't be read completely (secret values) is read again next time (no lost fights), a completely read one that is no longer the newest is `done` and never read again; right after a login the meter may be unavailable, or list nothing, only some sessions or sessions with no amounts yet, so from a fresh login (`ns.MeterFreshLogin`, also the schema 2 step on the character data) until the first fight (`ns.MeterFought`; saved as `CountlessCharDB.meterOld`, so a `/reload` doesn't end it) sessions not seen before are marked `baseline` (kept until read with an amount), sessions counted earlier aren't read and nothing is forgotten; reads at the login and 5 and 30 s later catch a list that arrives late. If it was never read before the first fight (`meterUnread`) and nothing is remembered, only the newest session counts. Only `ns.ForgetMeter` (`DAMAGE_METER_RESET`) or IDs starting over forget what was counted. Skips while `InCombatLockdown()`, when the meter is unavailable and for secret values. `ns.SpellName`, `ns.SpellDamageRows` for the window. |
| `Pvp.lua` | Player kills, duels and 1v1 wins, pure logic. **Fight record:** `ns.PvpFightStart(now, maxHealth, warningSeen, warningUp)` at `PLAYER_REGEN_DISABLED` (before the meter is read), `ns.PvpDamage` (meter growth, from `Damage.lua`), `ns.PvpLowHealth`, `ns.PvpUnseen` (interface hidden, world map over the screen, flash turned off), `ns.PlayerKilled`, `ns.PvpDuel(won)` (from `ns.OnDuelMessage`), `ns.PvpFightEnd`, and `ns.PvpJudge(complete)` after the meter's second read, with `ns.ReadDamageMeter`'s return value. A new fight before that drops the record. A fight also answers for the damage, warnings and unreadable numbers of the fights that ended less than `ns.PVP.CARRY` (30 s) before it began (a short list, each fight keeping only its own). A meter reset (`ns.PvpMeterReset`) makes the fight unknown; a killing blow up to `ns.PVP.EARLY` (1 s) before a fight counts for it; a fight you died in is no win. Untouched and the damage shares need a complete read and damage done above 0; a 1v1 win is a duel won, or a fight with exactly one player kill, made ungrouped. Saved: `untouchedKills`, `duelsWonUntouched`, `duelStreak`, `bestDuelStreak`, and keyed `{ duel, kill }` tables `wins1v1`, `wins1v1Healthy`, `wins1v1Quarter`, `wins1v1Half`, `wins1v1Most`. **Kills:** `ns.PlayerKilled(class, victimLevel, ownLevel, solo)` (from `PARTY_KILL`), `ns.PvpDeath` (ends the streak), and reading for the window (`ns.KillsByLevel`, `ns.KillLevelRows`, `ns.BiggestLevelGap`, `ns.KillStreak`, `ns.ClassName`). Saved per character in `stats`: `playerKills`, `soloKills`, `killStreak`, `bestKillStreak`, `mostKillsFight`, `playerKillClasses` (`{ [class token] = n }`) and `playerKillLevels` (`{ ["<victim level>:<own level>"] = n }`, `?` if unknown). The `PARTY_KILL` handler in `Tracker.lua` returns before doing anything unless both GUIDs are readable, the target is a player and the attacker is you or your pet. |
| `Patterns.lua` | Turns the client's own format strings into Lua patterns: `ns.MessagePattern(format, nArgs, openEnd)` (any number of `%s`/`%d`, positional `%1$s`), `ns.MatchMessage` (allocates only on a match), and `ns.GlobalPattern(name, nArgs, openEnd)`, built once per global string; a missing string gives no pattern, so that stat stays 0. `ns.RollPattern` goes through it. |
| `Messages.lua` | Counting from chat messages: own loot (`ns.OnLootMessage`: stack form first, count added, quality from `C_Item.GetItemQualityByID`, never names or links), skill-ups, reputation gained/lost (open end: only when the last argument is a number), duels (own only). Breakdowns by skill and faction are saved in `stats.skillNames`, `repGainedBy`, `repLostBy` and read by `ns.BreakdownRows`. Secret messages are skipped. |
| `Mail.lua` | Mails sent: `ns.OnSendMail` (from the `SendMail` hook: recipient, `GetSendMailMoney/COD/Price`, `HasSendMailItem`; falls back to the form remembered on `MAIL_SEND_INFO_UPDATE`), `ns.OnMailSent` (`MAIL_SEND_SUCCESS`), `ns.OnMailFailed`, `ns.MailMoneyLoss` (Money.lua asks it first: the loss of postage + gold is the mail's). `ns.OnMailConfirm` (`SECURE_TRANSFER_CONFIRM_SEND_MAIL`, gold or items to a stranger) makes that mail wait 120 s instead of 5 for the player's confirmation; sending another mail or opening a merchant, trainer or auction window ends that wait (`ns.DropUnconfirmedMails`), so a purchase of the same amount isn't taken for a cancelled mail's postage. A success event goes to the mail whose money already left, else to the newest. A mail counts once, on whichever comes first within 5 s; a loss of money goes to the newest mail with that amount. Postage alone doesn't make the remembered form useful (only gold, COD and items do); `MAIL_SHOW` forgets it. Recipients typed in another case share one row. Recipients "Name > Name" capped at 200 (`ns.AddCapped`), saved only in SavedVariables. |
| `Durability.lua` | `ns.DurabilityLook`: equipped slots 1-19, an item counts only while the same item ID is in the slot; going up (repair) and a swap only remember; a hidden value keeps what was remembered; a look is also scheduled at login/reload and on `PLAYER_EQUIPMENT_CHANGED`; reaching 0 is "broken". |
| `Performance.lua` | The Performance page's numbers. `ns.FPS` (`GetFramerate`) and `ns.Ping` (`GetNetStats`: world, home; 0 is not measured yet). Records (FPS highest; ping highest and lowest): every reading `ns.FPS` or `ns.Ping` (world) returns is also counted, so "now" is never above the highest, or ping below its lowest; one `C_Timer.After` chain reads both every 5 s with the window closed (`ns.StartPerformanceSampling`). Nothing counts from `PLAYER_LEAVING_WORLD`; FPS counts again 10 s after `PLAYER_ENTERING_WORLD` and ping 40 s after, because the game works ping out only now and then. There is no lowest FPS: the game limits FPS while tabbed out, `GetFramerate` falls gradually, and no API says whether the game has focus. Ping records saved with a high below its low trade places at the next loading screen. Dashboard tiles use all characters' values, like the page. `ns.PerformanceRecord(key, allTime)`. Countless's own CPU and memory: `ns.CPUAverage` (profiler session average, live), `ns.ReadCPU` (saves the profiler's session peak as `cpuPeak`), `ns.ReadMemory(force)` / `ns.MemoryInUse` (`GetAddOnMemoryUsage`, saves `memoryPeak`). The same read adds up every addon (`C_AddOns.GetNumAddOns`) for `ns.MemoryOfAllAddons`, shown as "2.0 MB of 454 MB" (`memoryShare`, format `memoryOfAll`). `UpdateAddOnMemoryUsage` goes through every addon, so it runs at most every 30 s (`force` skips that), never in combat: the window calls it, and `PLAYER_LOGOUT`. So the memory record is the most *seen*. The profiler most likely charges that read to Countless, so it can raise `cpuPeak`. A missing API or a secret value gives nil ("--"). While the profile's `hidePerformance` is set, nothing here is read and the timer stops. |
| `PerformanceButton.lua` | The button under the categories ("144 FPS · 32 ms · 5.9 MB", a value that can't be read left out), its tooltip, and `ns.RefreshPerformanceButton` (every window refresh). A click calls `ns.TogglePerformance` (`Window.lua`). |
| `Activity.lua` | Emotes (`ns.CountEmote(token, suppressMoveError)`, saved in upper case, `READ` from the map's animation skipped, at most 300 tokens; `emotesUsed` counts every one, also past that cap; for a character saved before it existed, `ns.InitCharacter` starts it at the saved emotes added up) and places visited (`ns.CountPlace(place, first)`, at most 1,500; the first place after a login or /reload counts only if new), both keyed; a new key over the cap isn't saved. `ns.EmoteName` shows "/dance". |
| `Coming.lua` | Data and pure logic for the Hardcore teaser and the "Coming next" page and the "Feedback" page, no frames: the launch time (`ns.HARDCORE_LAUNCH`, 2027-02-04 23:00 UTC), the Dashboard's teaser line (`ns.HardcoreTeaser(now, hasHardcore)`: "Hardcore arrives in N days" until launch, "Hardcore is here" for 7 days after unless a saved character is Hardcore, then nothing), the planned-stats list (`ns.COMING`), the feedback addresses (`ns.FEEDBACK`, shown only when they have a `url`; `ns.FeedbackLinks`) the Hardcore button's tooltip (`ns.HardcoreTooltipLines`) and whether the page opens (`ns.HardcoreAvailable`). `ns.ServerNow` reads `GetServerTime`. |
| `Movement.lua` | Distance by the way of travelling, time moving and standing, steps: `ns.MovementSample(x, y, way, now)` (adds the step to the way's distance unless it was too fast), `ns.MovementWay` / `ns.MovementStop` (the three moving timers), `ns.MovementForget`, and the readings `ns.TotalDistance`, `ns.EstimatedSteps`, `ns.StandingTime`. Pure logic; see "Movement samples". |
| `Tracker.lua` | Counting: one event frame, one handler per game event. Also the movement samples (`SampleMovement`). |
| `Dashboard.lua` | The Dashboard's own widgets: the square beside a picked stat row (`ns.CreatePin`) and the popup that picks a stat for an empty tile (`ns.CreatePicker`). `Window.lua` says what to list and what a click does. |
| `Window.lua` | The stats window (`ns.ToggleWindow`), styled like the game's Achievements > Statistics window: character picker and Remove button on top, a Dashboard page first (called Summary until 2026-12-25; code and saved settings still say `summary`), laid out unlike the other pages (the tagline, 8 large tiles in two columns for the stats the player picks by right-clicking a stat row, saved in the profile's `summary`, and, under the heading "Countless in numbers", four boxes counting the stats: unique stats counted, counted by Countless, from the game, and with a value (`ns.ValueCounts`, which reads every stat: only when the Dashboard opens and then at most every 10 s; its tooltip counts those showing 0 and "--"); under them the share of played time Countless was there for, `ns.GetCoverage(key, "sessionTime")`, with the two times in its tooltip, hidden while inspecting and until /played is known; `ns.SummaryIDs`, `ns.ToggleSummary`, `ns.MetricCounts`; a tile opens its stat's category on click, right-click removes it; money is in a smaller font, and a record's holder is in the tile's tooltip, not on the tile; searching shows the usual rows; a stat row, not a character's or a detail row, whose stat is picked for the Dashboard in view has a square left of it with a star, which turns into a trash can while hovered and takes the stat off on click (`ns.CreatePin`, in `Dashboard.lua`); rows start 20 px in to make room, so the rows' area begins 10 px left of the other pages; dragging a tile onto another swaps them and onto an empty one moves it last (`ns.MoveSummary`, which saves the list; the tiles register the drag, so the window doesn't move); clicking an empty tile opens a popup (`ns.CreatePicker`) with a search box and the search's sections less the picked stats, and a click adds the stat; it closes on the X, Escape in its search box, another tile, page or character), categories on the left, scrolling rows of stats on the right, one tooltip layout for every stat (see "Stat tooltips"). A search box above the categories (see "Search and empty stats"). In search results each section title is a link (an arrow after it, lit while hovered): a click clears the search and opens that section's page scrolled to it. A row's name is cut off before it reaches the value, and a record's holder moves to the tooltip first (`FitLabel`). Clicking a stat row expands it into one row per character (in every view, the viewed character highlighted); a metric with `details` (the /roll Results and Other ranges rows) opens to its own rows instead (numbers 1-100, one row per range with a tooltip), for the character in view or all characters merged. After the real categories comes one more button: **Hardcore** (greyed with the tooltip from `ns.HardcoreTooltipLines` until there is a Hardcore character or a fallen one to show, then it opens the Hardcore page; not a category of `ns.METRICS`, so category indices don't change). So the list holds only stats pages. In the top frame, left of the X, are three small buttons (`CreateFrameButton`): an envelope (`Media/feedback.tga`) for **Feedback**, a "!" for **Coming next** and a gear for **Settings** (see "Settings page"). Hovering one shows a tooltip with its name and what it is for. **Coming next** opens a page like the Dashboard's (`selectedCategory == COMING`, no category lit): the planned stats from `ns.COMING`, in a list that scrolls, each group under a banner with striped rows, like a stat page. **Feedback** is a page like it (`ns.FEEDBACK_PAGE`): one read-only address box per feedback link (click selects all; typed or pasted text is undone; Escape, Enter, leaving the page, opening the character menu and closing the window release the keyboard). `ns.RefreshWindow` shows exactly one of the Dashboard, "Coming next", Feedback, Settings and stats, and a search always shows stats. The Dashboard shows the Hardcore teaser line under the tagline when `ns.HardcoreTeaser` returns text, moving the tiles and counts down while it shows. 720 × 614, so all 16 buttons (Dashboard, 14 categories, Hardcore) fit above the performance button, with room for one more. Built on first open. |
| `Broker.lua` | Minimap button and LibDataBroker data source (Titan Panel). Needs `libs/`. |

All addon state lives in the shared namespace `ns` (the second value of `...`).

## Icon

`Media/settings.tga` and `Media/feedback.tga` (32x32) are the icons of the buttons beside the X,
drawn by `tools/icon/draw_settings.py` and `draw_feedback.py`.

`Media/icon.tga` (64x64, 32-bit uncompressed TGA): the minimap button and Titan Panel icon
(`Broker.lua`) and the AddOns list icon (`## IconTexture` in the `.toc`). An open ledger with a
bar chart and a quill. Drawn by `tools/icon/draw_icon.py` (Pillow), which also writes
`docs/images/icon-curseforge.png` (400x400) for the CurseForge project page; that one is
uploaded by hand. Change the icon by editing the script and rerunning it, not by hand.
`tests/test_icon.lua` checks both paths point at a valid texture.

## SavedVariables

- `CountlessDB` (account): `schemaVersion`, `settings.minimap` (LibDBIcon),
  `settings.window` (window position: `point`, `relativePoint`, `x`, `y`): both the same for every
  character; `profiles[name] = { hideEmpty, hideZero, hideWow, hideOwn, hidePerformance, summary, inspectSummary }` (the window
  hides stats with no value, and by where the number comes from; the Dashboard page's stat IDs; the same for inspected players; the picks are absent
  until changed), where "Default" always exists; `chars[GUID].profile` (missing or unknown:
  Default). A step that renames or removes a stat must go through every profile's picks.
  `performance = { fpsHigh, pingHigh, pingLow }`: this computer's all-time records (raw numbers,
  created when first measured; an `fpsLow` saved by a test build is kept and never read or written; removing a character leaves it).
  `chars[player GUID] = { guid, name, realm, ruleset, class, level, stats, game, since,
  sinceTime, history, deathLog, life }` (`selfFound` for a Self-Found Hardcore character; `life`: when the current life began, `Dangers.lua`; `history`: the login history, one entry per day, see "Events and hooks"; `deathLog`: the last 20 deaths, `Deaths.lua`). `name` is the
  first name and surname ("First Last": on Forever, `UnitName("player")` returns the surname
  where Retail returns a realm), `realm` is `GetRealmName()`. Keyed by `UnitGUID("player")`,
  not by name: older versions used `"First-Realm"`, so characters with the same first name
  shared an entry, and a deleted character's stats would go to a new one with the same name.
  The first character with that first name and realm to log in moves an old entry to its GUID
  (`ns.InitCharacter`); others start fresh. Characters with the same name and realm are told
  apart in the window by their level. `ruleset` ("Normal", "PvP", "Roleplay", "Roleplay PvP")
  comes from `C_GameRules` (`ns.Ruleset`: `IsHardcoreActive`, `IsGameRuleActive` with
  `Enum.GameRule.PvPRuleset` / `RPRuleset`) and is shown in parentheses after every character
  name: realms don't separate rulesets on Forever. Every character's stats
  live here so the window can show any character or all of them. `stats[id]` is a number, or
  `{ [name] = count }` for "keyed" metrics (zones, instances). `stats.rolls` holds the /roll
  results, one table per range keyed `"min-max"`: up to 1,000 numbers wide, `{ n, last, [number] =
  count }`; wider, `{ n, last, sum, high, low, top, bottom }`. At most 50 ranges per character: a
  new one drops the least-used other range (fewest rolls, then oldest); `"1-100"` is never dropped.
  The Rolls metrics (`compute` in `Metrics.lua`) are worked out from it when shown, never stored. So is `duelsLost` (`duels` − `duelsWon`), which shares `duels`' `since` (`countedAs`). `game[id]`: the game's own statistic for the metric (same shapes), read by `GameStats.lua`; `game.names[id]`: the name that came with it ("1400 (Humanoid)"), for `named` metrics; `game.sessionTime` is the /played total (`Tracker.lua`); `game.levelUps` is level − 1 (`ns.SetLevel` in `Database.lua`: every Forever character starts at level 1, no boosts), set at login for every saved character with a level and on level-up. `since[id]` is when the
  character started counting that metric (`time()`), set at login for every metric without one,
  so a metric added in a later version shows how far back its count goes (`ns.GetSince`). `sinceTime[id]` is Countless's own time logged in (`stats.sessionTime`) at that moment; the tooltip shows the stat's **coverage**, the time counted since then over the /played total ("50% of played time", `ns.GetCoverage`; all characters: summed over those with both). Stats that started with time logged in get 0; ones added later, before `sinceTime` existed, show no coverage.
- `CountlessCharDB` (character): `schemaVersion`, and tracking state that is never shown:
  `session = { start, counted, performance }` (session time across `/reload`; `performance` holds this
  session's highs and lows like the account's, cleared at login), `instanceID` (the instance
  the character is in, so a `/reload` or login inside it isn't a new entry), `leftDeadFrom` (the
  instance the character left dead, released to a graveyard outside: going back in is a corpse
  run, not an entry; forgotten at a loading screen outside while alive), `playedAt` (when
  `game.sessionTime` was last brought up to date, so a `/reload` carries it on), `dead` (this death
  is counted and the character hasn't been seen alive since; the game sends `PLAYER_DEAD` again
  when a character logs in as an unreleased corpse, in game check 28), `meter` (what was counted
  per damage meter session, `Damage.lua`), `meterOld`/`meterUnread` (no fight yet since the login, and the meter not yet read), `lootDrops` (the last 50 loot roll drops counted,
  `LootRolls.lua`) and `gathered` (the last 20 each of veins, herbs, corpses and chests counted, as "stat GUID"). `joiningGroup` (a `GROUP_JOINED` waiting for someone else to be in the group) and `skillRanks` (the last rank seen of each skill, forgotten at each login).

Bump `ns.SCHEMA_VERSION` and add a migration step in `Database.lua` when the layout changes.
Schema 2 (account data): the damage meter totals and their `since`/`sinceTime` are cleared once (beta.1
could count them again after a login). Schema 6: `hideEmpty`, `summary` and `inspectSummary` move from
`settings` to the "Default" profile, after the older steps. Schema 3: the same for `containersOpened`, which missed chests before. Schema 5: saved data from schema 4 (never released), which counted every opening in `containersOpened` and each chest once in `uniqueContainers`, is split: the latter becomes `containersOpened`, the difference `containersReopened`, and Dashboard picks of the removed stat move to `containersOpened`. `containerKinds` (the unique stat) is worked out from each character's `openedKinds` (`o<object ID>` from the GUID, `i<item ID>` from `C_Item.GetItemIDByGUID` at loot time, each `{ count, name }`; a chest's name is the target of an "Opening" cast, `UNIT_SPELLCAST_SENT`) as `{ [name] = count }`, merged by name across characters.

## Events and hooks

| Event / hook | Where | Why |
|---|---|---|
| `ADDON_LOADED` | `Core.lua` | Load SavedVariables. |
| `PLAYER_LOGIN` | `Tracker.lua` | Set up this character's entry, then register the events below. |
| `PLAYER_ENTERING_WORLD` | `Tracker.lua` | Logins, reloads, session start, money and zone after a loading screen, instances entered and corpse runs back in. The first zone after a login or `/reload` counts as a visit if it has none yet. |
| `PLAYER_LOGOUT` | `Tracker.lua` | Add the session time (also fires on `/reload`), read the game's statistics, save the session's CPU spike and memory (unless performance is hidden) (`Performance.lua`; the profiler starts over at the next login). |
| `PLAYER_DEAD`, `PLAYER_ALIVE`, `PLAYER_UNGHOST`, `PLAYER_FLAGS_CHANGED` (player), `PLAYER_UPDATE_RESTING`, `PLAYER_MOUNT_DISPLAY_CHANGED`, `PLAYER_CONTROL_LOST/GAINED` (re-checked 0.5 s and 2 s later, and every second while the flight timer runs), `PLAYER_STARTED_MOVING` (only while the flight timer runs, in case the check after landing came too early), `PLAYER_ENTERING_WORLD` | `Tracker.lua` | Start and stop the timed states (`timeDead`, `timeAFK`, `timeResting`, `timeInInstances`, `timeMounted`, `timeOnFlights`), each reading the game's own answer (`UnitIsDeadOrGhost`, `UnitIsAFK`, `IsResting`, `IsInInstance`, `IsMounted` and not `UnitOnTaxi`, `UnitOnTaxi`). `ns.FlushSession` adds running states' time. A secret answer stops that timer. |
| `ns.FlushSession` (logout, `/reload`, every window refresh) | `Tracker.lua` | Running timed states (`ns.FlushTimers`), the same seconds as `sessionTime` under the current level (`stats.levelTimes`, keyed by level; `PLAYER_LEVEL_UP` flushes before the level changes; `TIME_PLAYED_MSG`'s second value raises the current level), time played per day, hour of the day and weekday (local time, split at full hours: `playDays`, `playHours`, `playWeekdays`). |
| First `PLAYER_ENTERING_WORLD` of a day, `TIME_PLAYED_MSG` | `Tracker.lua` | The login history (`char.history`, one entry per day: own time logged in, /played, level, version), for later features that need any date placed in played time. |
| `RequestTimePlayed` at login, `TIME_PLAYED_MSG` | `Tracker.lua` | The character's /played total, for "Time logged in" (below). |
| 5 s after login / `/reload` | `Tracker.lua` | Read the game's statistics (the server may send them a little after login). |
| `PLAYER_LEVEL_UP` | `Tracker.lua` | Level-ups, and the saved level (lifetime level-ups). |
| `PLAYER_XP_UPDATE` | `Tracker.lua` | XP gained (`UnitXP` difference; a drop, or a rise under a new `UnitXPMax`, means a level-up). |
| `MAIL_SEND_SUCCESS`, `MAIL_FAILED`, `MAIL_SHOW`, `MAIL_SEND_INFO_UPDATE`, `SECURE_TRANSFER_CONFIRM_SEND_MAIL`, hook `SendMail` | `Tracker.lua` → `Mail.lua` | Mails sent. The first two were never seen firing on Forever, so the loss of money counts a mail as well. `MAIL_SHOW` and `MAIL_SEND_INFO_UPDATE` forget and remember what the send form holds; the last event keeps a mail waiting for the player's confirmation. |
| `UPDATE_INVENTORY_DURABILITY` | `Tracker.lua` → `Durability.lua` | 1,288 seen; only schedules one look after 1 s (timer set once until it runs). |
| `PLAYER_MONEY` | `Tracker.lua` | Gold earned, spent, most owned (`GetMoney` difference). Each difference also goes once to `ns.MoneyChanged` (`Money.lua`), which gives it to one cause or none: repairs, vendors, training, the auction house (spending), auction sales, mail (income). Contexts come from `MERCHANT_`, `TRAINER_` and `AUCTION_HOUSE_` `SHOW`/`CLOSED` (kept for 1 s after closing; mail has none, because `MAIL_CLOSED` was never seen firing); marks from `hooksecurefunc` on `RepairAllItems` (with `GetRepairAllCost`), `TakeInboxMoney`, `AutoLootMailItem` (matched by the mail's own amount, `GetInboxHeaderInfo`) and from `QUEST_TURNED_IN`'s money. The catch-up in `PLAYER_ENTERING_WORLD` clears them first, so it has no cause. |
| `TRADE_MONEY_CHANGED`, `TRADE_ACCEPT_UPDATE` | `Tracker.lua` | The money both sides put in the trade (`ns.TradeAmounts`), kept in the trade's own table; what was there when either side last accepted is added to "Gold given/received in trades" when the trade completes (the last acceptance may have no event of its own, or one that comes when the window is already empty). |
| `ZONE_CHANGED_NEW_AREA` | `Tracker.lua` | Zone changes, zones visited (`GetZoneText`). The first zone after a login or `/reload` is read only by the 1 s check in the places row below, because the text is often still another zone's. |
| `UNIT_SPELLCAST_SUCCEEDED`, `UNIT_SPELLCAST_SENT` (player only, `RegisterUnitEvent` on a frame of their own; SENT for the target name of an "Opening" cast and to tell casts from effects) | `Tracker.lua` | Spells cast; hearthstone uses when the spell ID is readable and 8690. Casts per spell: SENT's `castGUID` is kept in a ring of 20; a SUCCEEDED with one of them counts in `stats.spellCasts["<spell ID>"]`, any other in `stats.spellEffects` (saved, not shown; procs are taken to send no SENT, being tested in game). At most 500 IDs per character in each. "Most cast spell" adds ranks up by `C_Spell.GetSpellName` when shown. |
| `PLAYER_TARGET_CHANGED`, `CHAT_MSG_SAY`, `CHAT_MSG_YELL` | `Tracker.lua` | Targets selected; messages said and yelled (own GUID, count only). |
| `ZONE_CHANGED`, `ZONE_CHANGED_INDOORS`, `ZONE_CHANGED_NEW_AREA` | `Tracker.lua` | Places visited: the event only starts a 1 s wait (a newer event restarts it, the zone and subzone texts can each lag), then `GetZoneText` and `GetSubZoneText` are read and the zone visit is checked again; also at `PLAYER_ENTERING_WORLD`. The last event also counts zone changes at once. |
| `hooksecurefunc(C_ChatInfo, "PerformEmote")`, `hooksecurefunc(C_QuestLog, "AbandonQuest")` | `Tracker.lua` | Emotes used; quests abandoned (beside the game's statistic). |
| `PLAYER_REGEN_DISABLED` / `_ENABLED` | `Tracker.lua` | Fights, time in combat; both end the login's "old sessions" phase of the damage meter; `_ENABLED` also reads the damage meter (`Damage.lua`), again after 1 s. |
| `DAMAGE_METER_RESET` | `Tracker.lua` | Forgets what was counted from the meter. `DAMAGE_METER_COMBAT_SESSION_UPDATED` is never registered (273,246 in the probe). |
| `PLAYER_DEAD` | `Tracker.lua` | Deaths. Only the first `PLAYER_DEAD` after a login or `/reload` with `CountlessCharDB.dead` saved is skipped (the game resending that death); every other one counts, so a death right after a resurrection is counted even without an "alive" event. |
| `PLAYER_ALIVE`, `PLAYER_UNGHOST` | `Tracker.lua` | Alive again: clears `CountlessCharDB.dead`, and the skip above. Looked at again 1 s later (`AliveLater`: Time dead, spirit releases), in case the game's answer lags. |
| `QUEST_ACCEPTED`, `QUEST_TURNED_IN` | `Tracker.lua` | Quests accepted and completed. |
| `PLAYER_STARTED_MOVING` / `_STOPPED_MOVING`, `PLAYER_LEAVING_WORLD` | `Tracker.lua` | Movement samples and the moving timers, below. |
| `INSPECT_ACHIEVEMENT_READY` (registered only while waiting) | `GameStats.lua` | The other player's statistics are ready, see "Inspecting another player". Ignored unless the GUID is the one asked for. |
| `PLAYER_ENTERING_WORLD` (neither flag) | `Tracker.lua` | Loading screens. |
| `PLAYER_EQUIPMENT_CHANGED`, `LEARNED_SPELL_IN_SKILL_LINE`, `BARBER_SHOP_OPEN`, `HEARTHSTONE_BOUND`, `SCREENSHOT_SUCCEEDED` | `Tracker.lua` | Character counters, one per event. |
| `CHAT_MSG_LOOT`, `CHAT_MSG_SKILL`, `CHAT_MSG_COMBAT_FACTION_CHANGE`, `TRADE_SKILL_ITEM_CRAFTED_RESULT`, `CHAT_MSG_SYSTEM` (duel texts) | `Tracker.lua` → `Messages.lua` | Items looted (by quality), skill-ups, reputation, items crafted (`data.quantity`, and per item by `data.itemID`, `stats.craftedItems`), duels. |
| `LOOT_READY`, `LOOT_OPENED`, `LOOT_SLOT_CLEARED`, `LOOT_CLOSED`, `CHAT_MSG_CURRENCY` | `Tracker.lua` | Loot windows and fishing catches (`IsFishingLoot`): the first of ready and opened counts, once until the loot closes (with auto loot `LOOT_OPENED` may not fire). Currency rewards (messages counted, not read). Chests and boxes opened (each GUID once) and reopened (every later opening of a remembered GUID; `gathered` keeps the last 20 objects under `containersOpened` and the last 20 items under `uniqueContainers`): a loot whose source is a `GameObject` (chests, quest objects) or an `Item` (lockboxes, clams) that no gathering or disenchanting cast took and that isn't fishing. The source is remembered when it can first be read (auto loot may empty the slots before the cast arrives); decided at `LOOT_CLOSED`, because the cast can come after the loot. `CHAT_MSG_OPENING` isn't used: the game doesn't send it for the player's own chests. Chests left with loot: for a `GameObject` source that counts as opened, the slots that still hold something (`LootSlotHasItem`, without the locked ones from `GetLootSlotInfo`; a slot `LOOT_SLOT_CLEARED` named is empty) are counted while the loot is open. Closed with any left: +1, and its GUID goes in `CountlessCharDB.chestsLeft` (last 20); closed empty while on that list: -1. Gathering: a mining, herb gathering or skinning cast (`UNIT_SPELLCAST_SUCCEEDED`, by rank spell ID or name) followed within 3 s by its loot counts the loot's source (`GetLootSourceInfo`: a `GameObject` for veins and herbs, a `Creature` for skinning) once, whether the cast or the loot comes first; `LOOT_CLOSED` drops an unused cast; the last 20 of each kind are kept in `CountlessCharDB.gathered`. A secret spell ID or GUID (restricted fights) counts nothing. |
| `hooksecurefunc("RollOnLoot")`, `START_LOOT_ROLL` | `Tracker.lua` | Need, greed, disenchant and pass (rollType 1, 2, 3, 0). One count per roll ID: choosing again (after cancelling the bind-on-pickup dialog) replaces the first choice; `START_LOOT_ROLL` forgets an ID that is used again. |
| `hooksecurefunc("JumpOrAscendStart")` + `HasFullControl`, `UnitIsDead`, `IsFalling`, `IsSwimming`, `IsFlying`, `UnitOnTaxi`, `UnitInVehicle`, `C_LossOfControl.GetActiveLossOfControlDataCountByUnit` | `Tracker.lua` | Jumps: a key press counts only from the ground (not lying dead or without control, not in the air, in water, on a flight path or in a vehicle; `IsFlying` is a guard only, Forever has no flying mounts). While a loss of control effect is active (a stun leaves `HasFullControl` true), it counts only if `IsFalling` is true 0.2 s later. Holding the key counts what the game reports per press (check 70). |
| `LOOT_HISTORY_UPDATE_DROP`, `C_LootHistory.GetSortedInfoForDrop` | `Tracker.lua` → `LootRolls.lua` | Fires many times per drop; counted once when finished. Secret fields: tried again on the next event. A drop is one table read, nothing else. |
| `CHAT_MSG_PARTY(_LEADER)`, `CHAT_MSG_RAID(_LEADER)`, `CHAT_MSG_RAID_WARNING`, `C_ChatInfo.InChatMessagingLockdown`, `GetRaidRosterInfo` | `Tracker.lua` → `GargulRolls.lua` | Gargul's roll messages; one plain search for "Gargul : " and nothing else for other messages. |
| `CHAT_MSG_SYSTEM` + `RANDOM_ROLL_RESULT`, `UnitName` | `Tracker.lua` → `Rolls.lua` | The player's own `/roll` results ("First Surname", or the first name for a character without a surname); secret messages skipped. One pattern match per system message, no allocation unless it's a roll. |
| `hooksecurefunc("DeleteCursorItem")` | `Tracker.lua` | Items destroyed (the delete itself, not the confirm dialog). |
| `PLAYER_MOUNT_DISPLAY_CHANGED` + `IsMounted`, `UnitOnTaxi` | `Tracker.lua` | Mounts summoned (not mounted → mounted, not on a flight path). |
| `LOSS_OF_CONTROL_ADDED` (unit `"player"`) | `Tracker.lua` | Times crowd-controlled. |
| `PLAYER_DEAD`, `PLAYER_ALIVE` + `UnitIsGhost`, `RESURRECT_REQUEST` | `Tracker.lua` | Deaths in instances and per zone, per level (`deathLevels`) and per subzone (`deathSubzones`, "Subzone, Zone", names in the client's language), the log of the last 20 deaths (after the resent-death check), spirit releases (only after a death seen this login, or a `/reload` as a corpse with that death saved), resurrections offered. |
| `ENCOUNTER_END` | `Tracker.lua` | Boss fights, won (`success == 1`) or lost. |
| `LFG_PROPOSAL_SUCCEEDED`, `LFG_COMPLETION_REWARD`, `READY_CHECK` | `Tracker.lua` | Dungeon finder groups and completions, ready checks. |
| `GROUP_JOINED`, `GROUP_ROSTER_UPDATE`, `GROUP_LEFT`, `PARTY_INVITE_REQUEST`, `TRADE_SHOW`, `CHAT_MSG_WHISPER`, `CHAT_MSG_BN_WHISPER`, `CHAT_MSG_WHISPER_INFORM`, `CHAT_MSG_BN_WHISPER_INFORM`, `CHAT_MSG_GUILD`, `TRADE_CLOSED`, `UI_INFO_MESSAGE` | `Tracker.lua` | Groups (counted once `GetNumGroupMembers` is above 1: the inviter gets `GROUP_JOINED` before an answer; `GROUP_LEFT`, or not being in a group at a loading screen, drops it), invites, trade windows (completed when `UI_INFO_MESSAGE` is `ERR_TRADE_COMPLETE`, otherwise cancelled one second after `TRADE_CLOSED`; one table per trade guards against `TRADE_CLOSED` firing twice), whispers received and sent, own guild messages (sender GUID, arg 12, must be readable and the player's). Messages are counted, never read or stored. |
| `GetPVPLifetimeStats` | `GameStats.lua` | Honorable kills (the game's lifetime number), read with the statistics. |

**Falls, breath and death causes** (`Tracker.lua`, `Dangers.lua`): while in the air, `IsFalling()`
is read ten times a second by one `C_Timer.After` chain, never more. It starts from a movement
sample, `PLAYER_STARTED_MOVING`, `PLAYER_STOPPED_MOVING` or 0.2 s after a jump press, not on a
flight path or in a vehicle, and a loading screen forgets the fall. `MIRROR_TIMER_START` and
`_STOP` follow the bars: one timer for the moment 10 s of breath are left, then
`GetMirrorTimerProgress` confirms it. At `PLAYER_DEAD` the cause is saved in `deathCauses` and in the
death log's `cause`; the death the game resends at login isn't counted.

**Low health warnings** (`Tracker.lua`, `Dangers.lua`): at `PLAYER_LOGIN`, `OnShow` and `OnHide` of
the game's `LowHealthFrame` are hooked. A warning back within `ns.DANGER.LOW_HEALTH_AGAIN` (10 s)
is the same one. An `OnHide` with the frame still shown means only the interface was hidden (Alt+Z,
a cinematic); `UIParent`'s `OnShow` catches a warning that ended meanwhile. The game also flashes
the frame for combat under the full-screen world map, so nothing is counted while `WorldMapFrame`
is shown and maximized (a real warning starting then is missed), nor while dead or a ghost.
The same hooks tell `Pvp.lua` about a warning during a fight; `OnHide` of `UIParent` and `OnShow`
of the map mark the fight as one where a warning could have been missed.

**Risky fights** (`Tracker.lua`): at `PLAYER_REGEN_DISABLED`, a second later and at
`PLAYER_TARGET_CHANGED` in combat, the target counts if it isn't a player and
`UnitThreatSituation("player", "target")` isn't nil (`UnitClassification`, `UnitLevel`; once per fight
per stat). Max health (`UnitHealthMax`) is read when the fight starts; the growth of the meter's
damage taken in the two reads after the fight is added to it. The meter is also read at
`PLAYER_REGEN_DISABLED`, before the new fight counts, so that damage from before it (late data, a
fall) isn't its own; not while `CountlessCharDB.meterOld` is set (no fight yet since login), when
that read could mark the fight's own session as old. Meter data that only arrives after the next
fight has started still counts for that fight (known, accepted). A fight during which
`DUEL_FINISHED` fires isn't judged. Only fights alone are judged: not if `IsInGroup()` when the
fight starts, when it's judged, or at a `GROUP_ROSTER_UPDATE` or `GROUP_JOINED` in between. Emergency buttons are counted from
`UNIT_SPELLCAST_SUCCEEDED` in combat (and 1 s after), by ID or the base spell's name. `UNIT_FACTION`
for the player runs the `timePvP` timer.

**Hardcore page** (`Window.lua`, `ns.HardcorePage` in `Metrics.lua`): the sections of
`ns.HARDCORE_SECTIONS`, mostly stats that have their own category too, so `ns.METRICS` still holds
each stat once (the search shows it once). It opens when `ns.HardcoreAvailable`: the character shown
is Hardcore or in the Hall of the fallen (all characters: any of either, and then only the page's own
stats). A counted death on Hardcore adds `CountlessDB.fallen[guid]` (`ns.RecordFallen`, `Deaths.lua`),
once; `HARDCORE_DEATHS` is counted without names. A dead Hardcore character (in the Hall and
still Hardcore) has no running life: `char.life.last = { seconds, levels }` holds the one that ended,
so time as a ghost doesn't count. At the first login on another ruleset a new life starts.

**Performance page** (`Window.lua`, `ns.PerformancePage` in `Metrics.lua`, category "Performance"):
not in the category list; the button under it opens it, and a second click goes back to the Dashboard.
It is about this computer, so it shows what "All characters" shows whoever is picked, also while
inspecting. Only the two Countless records open per character (the others are `live`). Its stats can
be searched and picked for the Dashboard, are left out of "Countless in numbers", and ignore "Hide
stats with no value", "from WoW" and "from Countless". `hidePerformance` hides the button, page and
search matches (`ns.SourceHidden`).

## WoW's own statistics

Every statistic the game lists that isn't a metric's `game` ID, a boss kill or in `ns.WOW_NEVER`
(95, 588) becomes a metric `"wow" .. id` at run time: the game's name, `gameOnly`, never in
`ns.ABOUT` and never given a `since`. `ReadStatsInto` collects every listed statistic (those with
their own metric too, marked `own`) on each read; `ns.SyncWowStats` remakes these metrics only when
the list has grown (it can be empty at login), then calls `ns.OnWowStatsChanged`, which rebuilds the
window's categories.

Where one goes:

- Known ones: the `PLACES` table in `MoreStats.lua` (ID to category and section), the same in every
  client language. Rows follow the table's order, after the section's own stats.
- A new one (a game patch): where most of the known statistics in the same game category are (the
  table and the `game` IDs of `Metrics.lua`; on a tie, the place first in the game's list).
- No known neighbours: category "More from WoW", last before Hardcore, with the game's category name
  as section (`GetCategoryInfo`, undocumented: guarded, else "Other"). The category exists only then.

The window joins sections by name, because these metrics come after all the others in `ns.METRICS`.
"More from WoW" is the only category that can appear or go, and it's last, so the selected category
(an index) stays.

- Saved: `game.wow[id]` (number), `game.wowMoney[id]` (the value had coins: shown as money),
  `game.names["wow" .. id]`. A statistic the game no longer lists stays saved and isn't shown.
- All characters: known IDs are added up, or the highest is taken (`HIGHEST`). An ID Forever
  didn't have in December 2026 is kind `"none"`: no total, "per character", the row opens to the
  characters.
- `onlyWithValue` (statistics the game never fills in, or that Countless counts itself): hidden
  until some character has a value. "Countless in numbers" counts one of these statistics
  only once one has a value; every other stat counts with or without one.
- A Dashboard pick `"wow<id>"` is kept while the list isn't there yet,
  and dropped with the next change when the list no longer has it.

## Inspecting another player

`InspectButton.lua` puts a "Stats" button under the bottom left of `InspectFrame` once
`Blizzard_InspectUI` has loaded (`ADDON_LOADED`). It remembers the GUID the window shows (on its
`OnShow`, and on `INSPECT_READY` for the window's own unit), so a later target change can't swap
the player: it then looks for another unit token (`UnitTokenFromGUID`) or says to target them
again.

`/cl inspect` or `/cl compare` (target a player) or the window's "Inspect target"
button (top right, enabled with another player targeted, updated on `PLAYER_TARGET_CHANGED`) calls `ns.CompareWith("target")`. It refuses (with a chat line) a
non-player, yourself, combat, a unit
`CanInspect` refuses, and while Blizzard's own achievement comparison is shown
(`AchievementFrameComparison:IsShown()`; the game has one comparison at a time). Otherwise it
calls `SetAchievementComparisonUnit`, registers `INSPECT_ACHIEVEMENT_READY` and waits up to 5 s.
When the event arrives with the asked-for GUID (Blizzard's window fires it too, for its own
comparisons), it reads every statistic with `GetComparisonStatistic` into `ns.compared = { guid,
name, class, time, game, char }`, clears the game's comparison and opens the window on it. No
range limit was seen (step 0, 2026-12-21). Never saved: `ns.compared` lives until the window closes (Escape too, not Alt+Z, which hides
the whole interface; a request still waiting is dropped, `ns.CancelInspect`) or `/reload`, so
`CountlessDB` never holds another player's data. `ns.LookupChar(ns.COMPARED_KEY)` returns
`ns.compared.char`, a character with only a `game` table, so the window's usual reading
(`ns.GetStat`, `ns.HasValue`) shows `--` for everything the game has no statistic for. It isn't
part of "All characters". The picker lists it under "Inspected (this session)"; its Remove button
becomes "Stop inspecting"; the picker button reads "Inspecting: <name>", the Dashboard heading asks
"How many times did <name>...?" without the Hardcore teaser; rows don't expand; a row's tooltip shows their value above yours.

While the inspected player is shown, only `ns.IsInspectable` metrics (a statistic ID, or the boss
kills) are listed and searched. A category without any is greyed and ignores clicks, and if it
was open the Dashboard is shown instead. The Dashboard has its own picks,
the profile's `inspectSummary`, and hides "Countless in numbers".

## Movement samples (Circles run, distance, time moving)

From `PLAYER_STARTED_MOVING` until the first sample after `PLAYER_STOPPED_MOVING`, a
`C_Timer.After` chain reads `UnitPosition("player")` and `GetPlayerFacing()` every 0.25 s (one
chain at a time; none on a flight path) and passes them to `ns.CircleSample`. Nothing runs while
standing still, and a sample creates no tables. Unreadable values (nil inside instances, or
secret) forget the circle being run and end the chain until the next `PLAYER_STARTED_MOVING`,
so inside an instance it costs one read per start. A circle: the facing has turned a net 360° on samples
where the character moved at least 0.5 yards, it stayed within 30 yards of where the circle
started, is back within 10 yards of that spot, and took at most 30 seconds. A gap of over 2 s
between samples or a new map ID starts over and ends the streak (on Forever the map ID is always
0, check 7, so in practice the gap does it: a loading screen takes longer than 2 s). Stats: `circlesRun` (sum) and
`circlesInARow` (max).

The same samples feed `Movement.lua` (PR #48): the way of travelling is read
per sample (`TravelWay`: flight path, vehicle, mounted, swimming, on foot, in that order), the
step since the last sample is added to `distanceOnFoot` / `distanceMounted` / `distanceSwimming` /
`distanceInVehicles` / `distanceFlown` unless it was faster than the way allows (15 yd/s on foot or
swimming, 40 mounted or in a vehicle, 150 on a flight path: teleports and walking on a moving
boat or zeppelin are dropped), and the way's timer runs (`timeOnFoot`, `timeRiding`,
`timeSwimming` through `ns.SetTimer`; none for flight paths and vehicles). `PLAYER_STARTED_MOVING`
starts the timer for the way at that moment (in an instance, where the samples stop, that's the
only reading), `PLAYER_STARTED_MOVING` also takes a distance sample when the old chain is still pending (a stop and a start within 0.25 s), `PLAYER_STOPPED_MOVING` takes a last sample (so a short move counts), stops the
three timers and forgets the last position (a boat may carry a standing player), and
`PLAYER_LEAVING_WORLD` / `PLAYER_ENTERING_WORLD` stop and forget too. After a loading screen in the middle of a move, the times start again only once a sample sees another position: the stop event may never come (🎮). Flight paths have their own chain
(`SampleFlight`): one sample a second from the flight timer's start until one sample after it
stops, feeding `distanceFlown` only, never Circles run. Worked out when shown (`compute`): `distance`
(the five added up), `steps` (distance on foot over 2.4 yards, `ns.MOVE.STRIDE`), `timeStanding` (time logged in
since `sinceTime.timeOnFoot`, minus the three moving times and the flight time since
`stats.movementFrom`, the flight timer's value when movement counting started; never below 0; time in vehicles has no timer and counts as standing still, which the tooltip says).
Cost: about 2.4 µs per sample in a plain Lua run (no tables per sample), 4 samples a second only
while moving; the in-game measure is check 99.

## Time played

"Time logged in" shows the character's /played total once the character has logged in with
this version: `Tracker.lua` calls `RequestTimePlayed()` once per login and stores
`TIME_PLAYED_MSG`'s total in `game.sessionTime`, so it's shown like a game statistic (WoW logo;
the tooltip says "Lifetime, from /played" via the metric's `gameSource`, and has Countless's own count).
`ns.FlushSession` adds the time since the total arrived, so it stays live in the window and is
current at logout; `CountlessCharDB.playedAt` records when, so after a `/reload` the saved
total carries on without asking again (only if it was saved during this login). Characters
that haven't logged in since show Countless's own count.

The answer may print the /played line in chat once per login; none was seen in game (check 35,
2026-12-27), and that is fine. Muting the chat frames for it
(unregistering `TIME_PLAYED_MSG` on them, then registering it again) left a typed /played
printing nothing in game (Forever 1.60.1), so the chat frames are left alone.

## Window art

The window reuses the game's Achievements window art by path (`Interface\AchievementFrame\UI-Achievement-*`),
with the sizes and texture coordinates of `Blizzard_AchievementUI.xml` (Retail source): `WoodBorder`
(backdrop edge, only with `BackdropTemplate`), `MetalBorder-Left/-Top/-Joint`, `WoodBorder-Corner`,
`Parchment` and `AchievementWatermark` (left), `Category-Background/-Highlight` (category buttons),
`StatsBackground` (right), `Stat-Buttons` (section banners and the light/dark row stripes),
`PlusMinus` (expand toggle), `RecentHeader` (title banner). The rock background is the atlas
`UI-Background-Rock-Brown` if `C_Texture.GetAtlasInfo` knows it, else a dark brown colour. A
missing file draws nothing; it doesn't error. None of this window art ships with the addon (only `Media/icon.tga` does).

Expanded stats (`expanded[metric id]`) last until `/reload`; they're not saved. With only one
character there is nothing to compare, so only rows with their own `details` (rolls, levels,
deaths, spells, ...) open. Those rows are built only while open: the window redraws every second.

In the window, a row whose value came from the game, or of a stat only WoW counts (`gameOnly`)
also while it shows `--`, shows the World of Warcraft logo after
its name (`Interface\Glues\Common\Glues-WoW-Logo`, 28x14, a game texture referenced by path);
the tooltip's "Lifetime" line carries the same logo.

The game's statistics are also read when the window opens. A statistic that reads `--` never
erases a value read before. Where the game has a value for a metric, it's shown instead of
Countless's own count (a lifetime number); the tooltip shows Countless's count and since when.

Values that can be secret on Forever (money, XP, zone and instance names) go through
`ns.IsReadable` and are skipped when secret.

## Globals

`CountlessDB`, `CountlessCharDB`, `SLASH_COUNTLESS1`, `SLASH_COUNTLESS2`. Listed in `.luacheckrc`.
Named frames (globals made by `CreateFrame`): `CountlessWindow` (in `UISpecialFrames`, so
Escape closes it), `CountlessWindowScrollFrame` (older scroll templates need a name) and
`CountlessWindowSearchBox` (likewise for the search box template).

## Stat tooltips

`ShowStatTooltip` (`Window.lua`), for rows and Dashboard tiles. Groups of lines with one empty line
between them; a group without lines is left out. In order: the title (white; the character under it
for a character's row or a record) with what it counts right under it (`metric.about`, gold; the red
"needs English" line), the top 10 of a "keyed" stat, the numbers in two columns (the game's lifetime number, Countless's own,
"Counting since", "Some characters since" if another day, "Covers"), the note and client language
(grey), and the clicks (green; a tile adds "Click to open its category"). A character's row has only
title, list, numbers and the red line. Inspecting: theirs above yours instead of the numbers, and no
note group. Rows under an opened stat (rolls, levels) show their own details, or no tooltip.

## Search and empty stats

**No value** (`ns.HasValue`): the stat shows `--`. That is a game-only statistic the game has
no value for, or a stat Countless hasn't started counting for the character (no `since`
entry: it hasn't logged in since the stat was added; for all characters, none has). A stat
Countless counts and that never happened shows 0, which is a value.

The search box (`SearchBoxTemplate` if `DoesTemplateExist` knows it, else a plain `EditBox`
with its own "Search" hint) matches its text, lowercased and trimmed, as plain text against
stat, section and category names. A section or category match shows all its stats. While
it has text, the right side shows the matches from every category under "Category: Section"
banners and no category button is lit. Clicking a category clears it. The text isn't saved.

"Hide stats with no value" (the profile's `hideEmpty`, off by default) hides those rows, and the
per-character rows without a value under an expanded stat. A section with nothing left
loses its banner. With no rows at all, one grey line says why ("No stats match", "No
matching stats have a value yet", "Matching stats are hidden in Settings", "No stats with a
value yet").

"Hide stats from WoW" and "Hide stats from Countless" (the profile's `hideWow` and `hideOwn`) hide
by where the number comes from (`ns.SourceHidden`): WoW's is a metric with `gameOnly`, `game` or
`gameSource`, also when Countless counts it too; the rest are Countless's. Ticking one unticks the
other, and both set (an edited profile) counts as neither. They apply to the category pages, the
Hardcore page and search, not to the Dashboard or "Countless in numbers", and never while
inspecting. A category or Hardcore button with nothing left is greyed ("Its stats are hidden in
Settings."). The Dashboard tile of a hidden stat says "Hidden from its category in Settings" and
its left-click does nothing.

`Window.lua`'s main chunk is at Lua 5.1's limit of 200 locals: add functions to `ns` there.

## Category list and character menu

The category buttons sit in a clipping `ScrollFrame` between the search box and the bottom
border (`ns.CategoryScrollRange`): when more categories than fit are added, the list scrolls with
the mouse wheel. Clicking a category also scrolls the stats to the
top. The character menu shows at most 16 rows; longer menus scroll with the mouse wheel or the
arrows at its right (the game's scroll-bar arrow art by path), and it opens scrolled so the
viewed character is in sight.

## Settings page

The third button beside the X (a gear, `Media/settings.tga`) opens it in the stats' place, like
"Coming next". It is about the logged-in character, whoever the window shows: the profiles with who
uses each (click one to use it; more than 10 scroll with the mouse wheel; a `|` is escaped), a name
box filled with the character's name and "Create" (a copy of the profile in use; an empty, taken or
over-long name says why), "Delete profile" (a second click within 5 seconds; grey for Default), "Hide
stats with no value", "Hide stats that are 0" (rows that show 0, `ns.IsZero`; works like the box above, on its own), "Hide stats from WoW", "Hide stats from Countless" and "Hide performance" (saved in the profile) and "Hide the minimap icon" (`settings.minimap.hide`,
the same for every character, changed through `ns.SetMinimapButtonShown` like `/cl minimap`). The
refresh never overwrites a name being typed; leaving the page or closing the window releases the
keyboard and disarms Delete.

## Window refresh

The window redraws when it opens, on every category or character switch, and once a second
while it's open (`C_Timer.After` loop, stopped when it closes), so session time and gold stay
current. Each redraw first adds the session time so far (`ns.FlushSession`), and each of those
ticks reads Countless's CPU and memory (`Performance.lua`, memory at most every 30 s) and refreshes the
performance button. Nothing in
`Tracker.lua` knows about the window.

## Known issues

- A skill point the game hides is lost if that skill had no readable message since login, or if
  you log out before its next one.
- A login may print the /played line in chat (the answer to Countless's request).
- A `/reload` before that answer arrives asks again, so the line prints once more.
- After a `/reload` as an unreleased corpse, if the character is resurrected and no event says
  so, the next death isn't counted (the first `PLAYER_DEAD` after that reload is taken for the
  game resending the old one).
- A corpse run is recognised by the instance's ID, which is the same for every run of that
  dungeon: dying, releasing, being resurrected by the spirit healer and coming back much later
  without any loading screen in between still counts as a corpse run.
- Session time is added at logout and `/reload`. After a crash, the time since the last of
  those is lost.
- A `/reload` during combat loses that fight (its start time is gone).
- XP that crosses more than one level in one update is undercounted.
- Circles run counts nothing where the game hides position or facing. Outdoors and on flight
  paths both are readable (check 7, 2026-12-19); in fights and inside instances still to check
  (check 7).
- `/roll` results the game hides from addons (secret messages, e.g. possibly in combat or in a
  dungeon: checks 71–74) aren't counted. Loot rolls are counted from the loot history
  (`LootRolls.lua`).
- Zone and instance names are in the client's language; switching language starts new entries.
- Boss kills are found by their English statistic names ("<Boss> kills (<Instance>)"); other
  client languages get no boss list.
- The game's money statistics are parsed from their coin icons (Forever's format, build 71427);
  plain "gold silver copper" numbers are a fallback.
