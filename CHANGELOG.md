# Changelog

All notable changes to **Countless** are documented in this file.

Before the first beta, each entry is one pull request: the date it was merged (Swedish time)
and its number, newest merge first. Pull requests that changed nothing for players have no entry.

## [Unreleased]

### New

- Most cast spell (Combat): the spell or ability you've cast the most, and every one with its count. Ranks are added up, and effects that go off by themselves aren't counted. Counted from this version on.
- Cursed or Blessed (Rolls): how often you win the rolls others also made, next to the fair share. The number is how many of 100 players with the same rolls you'd be luckier than.
- Lost rolls (Rolls): the epics you lost a roll for, every item you lost, and who beats you most. Open a row for each item with its last losses, or each player with how you did against them. Only from this version on.
- `/roll` for a loot master who uses the Gargul addon: lost rolls in their own list (lost only if whoever got the item rolled higher than you), and counted in Cursed or Blessed. Gargul's chat messages must be in English, and nothing is counted while the game hides chat.
- Player kills (PvP): your killing blows on enemy players, by class and by level compared with yours, solo kills, the biggest level gap beaten, the most kills in one fight, and your kill streak now and longest. Counted from this version on. Kills in battlegrounds probably aren't counted, as the game hides them from addons.
- Untouched kills and duels won untouched: wins where you took no damage at all.
- 1v1 wins (PvP): duels won and players killed one at a time while not in a group, and how many of them took at most 25%, 50% or 75% of your health in damage, or never brought up the low-health warning. Also your longest duel win streak.
- Low health warnings (Combat, and the Hardcore page): how often the game's red low-health warning came up. Nothing is counted if the low-health flash is turned off in the game's settings.

### Changed

- Drag a Dashboard box onto another to swap them, or onto an empty box to move it last.
- Click an empty Dashboard box to choose a stat for it from a list with a search box.
- A stat on the Dashboard now has its star in a square to the left of its row. Hover it for a trash can, and click to take the stat off.
- A section title in the search results now has an arrow and opens its page at that section, so you can see the stats around the one you searched for.

### Fixed

- Pressing jump while stunned no longer counts as a jump.

## [1.1.0] - 2026-12-30

### New

- All of WoW's own statistics are in the window, each in the category it belongs in, and ones a game patch adds show up by themselves. Among them: profession skills and recipes, battlegrounds, auctions, the creature type you've killed the most, factions, raid and dungeon deaths, bandages, flasks and healthstones.
- A PvP category, with honorable kills, duels (moved there from Combat) and battlegrounds.
- A Hardcore page for Hardcore characters: this life, close calls, risky fights, falls, the Hardcore world and a Hall of the fallen with your characters that died. Self-Found is shown after the ruleset.
- Counted on every character: falls and your longest fall (Travel); close calls with breath and fatigue, and what killed you when it was a fall, drowning or fatigue (Deaths); risky fights against elites and higher-level mobs, emergency buttons pressed and time flagged for PvP (Combat); time without dying and the most levels gained in one life (Deaths).
- A button under the categories with your FPS, ping and Countless's memory use. It opens a Performance page with the highest FPS, the highest and lowest ping, and the CPU time and memory Countless itself takes, with its memory next to what all your addons use together.
- A Settings page, behind the gear beside the X: hide stats with no value, stats that are 0, stats from WoW or stats from Countless, hide performance or the minimap icon.
- Profiles: named sets of settings and Dashboard picks, one per character or shared.
- "With a value" under "Countless in numbers": how many stats show something.

### Changed

- The list on the left holds only stats. "Coming next" (now grouped under headings) and "Feedback" are small buttons beside the X.
- "Hide stats with no value" moved from the bottom of the window to Settings.
- "Countless in numbers" counts all of WoW's statistics, also those without a value yet.
- Stats only WoW counts show the WoW logo also while they have no value.
- "Gold from auction sales" shows the game's lifetime number, also from before Countless was installed.
- Some small help texts are easier to read.

### Fixed

- "Groups joined" no longer counts an invite of yours that was declined.
- Skill-ups the game hides, as in boss fights, are usually added at that skill's next message.
- A spirit release after a `/reload` as a corpse counts.
- Pressing jump while lying dead or stunned no longer counts as a jump.
- "XP gained" counts all of a gain that's bigger than a full level bar.
- A roll or duel by someone who has only your first name no longer counts as yours.
- A long name in a row no longer runs into its value. Whose record it is moves to the tooltip when there's no room.

## [1.0.0] - 2026-12-28

First release.

## [2026-12-28 #106]

### Changed

- "Missing a stat? Found a bug?" and the two addresses have their own Feedback page, under Coming next. The window is a little taller.

## [2026-12-28 #104]

### Added

- "Duels lost" under Combat. Duels you lost before this update count too.

## [2026-12-28 #103]

### Changed

- The tooltip on Greed rolls says that a Greed isn't counted there when someone picks Need.

## [2026-12-28 #101]

### Changed

- The Coming next page scrolls, and the two feedback addresses stay at the bottom.

## [2026-12-28 #100]

### Changed

- The Coming next page also lists mobs left with loot.

## [1.0.0-beta.3] - 2026-12-28

### Added

- "Most crafted item" under Skills: the item you've made the most of. Open the row to see every item
  and how many you've made. Counted from now on, in every client language.
- The Dashboard shows how much of your played time Countless was there for. Hover it for the two
  times behind the share.
- Every stat's tooltip now says what it counts.
- New stats under Skills: ore veins mined, herbs picked and creatures skinned. Each vein, herb or
  corpse counts once, however many swings it takes. Works in every client language.
- "Unique chests and boxes opened": how many different names you've opened, and hovering it lists them with
  how often you opened each. All clams with the same name count once. Counted from now on. Works in every
  client language; chest names are saved in your client's language.
- "Chests and boxes reopened": each time you open a chest, lockbox, clam or quest object again.
  Works in every client language.
- New stat under Loot: chests left with loot, the chests and quest objects you closed with something still in
  them. Come back and empty one, and it no longer counts. A full bag counts too. Works in every client language.
- A small star after a stat's name shows that it's already on your Dashboard. While inspecting, it
  marks the picks of the inspect Dashboard.

### Changed

- The GitHub address for bugs and stat requests is now github.com/Prixzy/Countless.
- A clearer tooltip on every stat: what it counts first, then the numbers in two columns, then notes and
  what clicking does. Dashboard tiles now say that a click opens the stat's category.
- "Things opened" is now called "Chests and boxes opened", so it can't be mistaken for "Loot
  windows opened". The tooltips of both say what counts.
- The Summary page is now called Dashboard. Your picked stats stay as they are.
- The Coming next page also lists profiles, with their own Dashboard and settings.
- The Coming next page also lists time spent in each dungeon.
- The Coming next page also lists how far you've travelled while dead.

### Fixed

- "Things opened" (now "Chests and boxes opened") didn't count chests. It now counts each chest,
  lockbox, clam or quest object you open once, even if you take nothing, and starts over from 0.
  Ore, herbs and fishing don't count. Works in every client language.
- "Steps (estimated)" was nearly three times too high: it used a real person's step length, and
  characters cover more ground per step. Steps you already have are corrected too, so the number drops.

## [1.0.0-beta.2] - 2026-12-25

### Added

- A "Stats" button with the Countless icon under the game's inspect window opens that player's
  statistics.
- Inspecting a player has its own Summary picks. Right-click stats while inspecting to choose up
  to 8; your own Summary stays as it is.

### Changed

- While inspecting a player, only the game's statistics are listed. Categories it has nothing for
  are greyed out, and "Countless in numbers" is hidden.
- "Compare with target" is no longer in the character menu: it's now an "Inspect target" button
  at the top of the window, greyed out until you target a player.
- Closing the Countless window ends inspecting: it opens on your own stats again.
- Looking at another player now says "inspect" everywhere: "Inspecting: <name>", "Stop
  inspecting" and `/cl inspect` (`/cl compare` still works). The Summary heading asks "How many
  times did <name>...?", and the Hardcore countdown is left out there.
- Stats are easier to find. A new Skills category holds skill-ups, spells learned, items crafted
  and fishing catches. Hearthstone bound is under Travel, durability and broken items under
  Character, and gold mailed under Wealth. Rolls comes right after Loot, and Loot starts with the
  items you looted. Your saved counts and Summary picks aren't affected.
- The Coming next page lists two new planned stats: your most flown routes and most visited flight
  masters.
- The Coming next page also lists a planned guild page, and stats per hour played.
- The Coming next page also lists dragging Summary tiles to reorder them.
- The Coming next page also lists the levels of the players you've killed.

### Fixed

- Damage, healing, absorbs, damage taken, interrupts, dispels, overkill and damage by spell could
  be counted again after logging out and back in. Those totals may be too high, so they start
  over from this version, for all your characters. "Most damage in one fight" stays.
- Money on the Summary is smaller, so it fits its box. A record no longer shows the character's
  name there; hover the box to see it.
- "Times camped" shows only the game's own number, which counts gathering around a campfire.
  Without one it showed how often you used `/camp` to log out.

## [1.0.0-beta.1] - 2026-12-24

First beta. It holds everything in the entries below.

## [2026-12-24 #56]

### Fixed

- Counts that could go wrong, found in a review of the riskiest stats: a spell the game's damage
  meter lists twice (yours and your pet's) no longer counts again at every fight; loot windows and
  fishing catches count with auto loot too; a mail to a stranger counts however long you take to
  confirm it, and one that failed no longer takes the place of the next; gold in trades isn't lost
  when the trade completes on the last click; a need or greed roll you cancelled and chose again
  counts once; the zone you log in to is no longer mixed up with another one; flight time and time
  dead stop when they should.

## [2026-12-23 #55]

### Added

- "Different emotes used" (hover for each). "Emotes used" is now the total; characters saved
  before this start it at the emotes they already had.

### Changed

- The default Summary page shows Jumps instead of Mounts summoned.
- The tooltips of Zone changes, Zones visited and Places visited say that flying over counts.

### Removed

- `/cl debug`, which switched on messages that nothing sent.

## [2026-12-23 #50]

### Added

- Mail (Social): mails sent, who you mailed (this character to a name, at most 200), gold mailed,
  cash on delivery mails and items mailed. Counted when the game confirms the mail or the
  postage leaves your purse. Names stay on your computer.
- Durability points lost and items broken (Deaths > Coming back). Repairs and changing gear don't
  count.

## [2026-12-23 #49]

### Added

- Loot rolls (Rolls): need and greed rolls and how many you won, your 1s and 100s and the
  average loot roll; Need and Greed open to groups of ten. Counted once when the roll is over;
  passes stay under Loot. Loot rolls are included in All rolls.

## [2026-12-23 #48]

### Added

- Movement: distance travelled (Travel): on foot, mounted, swimming, in vehicles and on flight
  paths, the total and estimated steps; time on foot, riding and swimming, and time standing
  still (Time). Worked out from where you are a few times a second while you move; not counted
  where the game hides your position (dungeons), and teleports are left out. Boats, zeppelins
  and the tram aren't counted. Counted from now on.

## [2026-12-23 #47]

### Added

- Activity counters: emotes used (per emote, shown as /dance), messages said and yelled, spells
  cast and targets selected (Combat), places visited (Travel: the area names inside zones, in
  your client's language), and Countless's own count of quests abandoned and times hearthed next
  to the game's numbers. Counted from now on.

## [2026-12-23 #46]

### Added

- Loot and skills: items looted (Loot) and by quality, fishing catches; skill-ups (opens by
  skill, weapon skills too), items crafted and reputation gained and lost (opens by faction)
  under Character; duels and duels won under Combat. Counted from now on. Skill, faction and
  quality names show in your client's language. A few skill-ups may be missed: the game hides
  some messages in combat.

## [2026-12-23 #45]

### Added

- Damage and healing (Combat): damage done, most damage in one fight, overkill, damage by spell
  (opens to your biggest 100 spells), healing done, damage absorbed, damage taken, avoidable
  damage taken, spells interrupted and dispels, from the game's own damage meter. Counted from now
  on; the numbers may include or leave out pets.

## [2026-12-22 #42]

### Changed

- The "Coming next" page links the CurseForge page.

## [2026-12-22 #41]

### Added

- Death details (Deaths): the levels and places you died in, and "Last deaths", your last 20
  deaths with level, place and date (click the row to open it; with all characters selected
  it merges them, newest first, with the name). Counted from now on. Places are in your client's
  language.

## [2026-12-22 #40]

### Added

- Where your gold goes and comes from (Wealth): gold spent on repairs, at vendors, on training
  and at the auction house; gold from auction sales and from mail; gold given and received in
  trades. Each change of money counts for at most one of them, so they never add up to more
  than Gold earned and Gold spent. Counted from now on.

## [2026-12-22 #39]

### Added

- Time stats (Time category): time per level, time dead, AFK, resting, in instances, mounted
  and on flight paths. Click "Time per level" to see each level, and hover a level to compare
  your characters on it. Counted from now on; levels before Countless was installed are missing
  from "Time per level" (except the one you're on, which takes the game's own number).

## [2026-12-22 #38]

### Added

- A "Coming next" page at the bottom of the category list: the stats planned next, and where to
  send a stat request or a bug report. Addresses sit in boxes you can click and copy with
  Ctrl+C.
- A greyed-out **Hardcore** category with a tooltip about what's coming, and a countdown line on
  the Summary page until Hardcore starts on February 4. The window is a little taller to fit
  both.

## [2026-12-21 #31]

### Added

- Compare with another player: target a player and type `/cl compare`, or pick "Compare with
  target" at the bottom of the window's character menu. The window shows their game statistics
  (deaths, quests, kills, gold, flights and the rest the game keeps) as "Compared: <name>", with
  `--` where the game has no statistic; hover a stat to see yours. Not saved: gone after `/reload`.
  Boss kill statistics still need an English client.

## [2026-12-21 #30]

### Added

- Rolls: a new category for your `/roll` results. Rolls of 1-100: how many, the average, 1s,
  100s and 77s, and how often each number came up (click "Different numbers rolled"). Other
  ranges (`/roll 1000`, `/roll 5-5`, ...) get a row each with their average, highest and lowest.
  Works in every client language. Only your own rolls.

## [2026-12-21 #28]

### Added

- Jumps: counts every jump from the ground (Travel → Movement). Presses in the air, in water,
  on a flight path and in a vehicle don't count.

## [2026-12-21 #21]

### Added

- Stats that depend on the client language say so in their tooltip: "Different bosses killed"
  only works in an English client (and says so in red in other languages); zone and instance
  names (Zones visited, Zones died in, Instances) are in the client's language. The
  README lists them too.

## [2026-12-21 #23]

### Added

- When you play: days played, hours of the day and weekdays, each with the time played (Time →
  When you play; hover for the most played). Compare characters by expanding the row.
- Each stat's tooltip says how much of the character's played time it has been counted for,
  e.g. "counted since 16 Dec 2026, 20:53 (50% of played time)". Stats added in a later version
  count from that version, so their share starts lower.

## [2026-12-21 #22]

### Added

- A Summary page, the first thing the window shows: up to 8 stats you choose as large tiles
  (right-click any stat to add it, right-click a tile to remove it, click a tile to open its
  category), and how many unique stats Countless counts, how many it counts itself and how many
  come from the game.

## [2026-12-21 #20]

### Added

- Circles run: counts how many times you run in a circle, and the most circles in a row
  (Travel → Movement). Turning on the spot and strafing don't count. Outdoors only: the game
  hides position and facing inside dungeons.

## [2026-12-21 #19]

### Added

- "Corpse runs back in" (Dungeons and raids): going back into an instance after dying in
  it and releasing outside. It no longer counts as entering the instance again.

### Fixed

- A death right after a resurrection is always counted, in combat or not, even if the game
  didn't say the character was alive again.
- The zone you log in to counts as one visit, not 0.
- "Time logged in" no longer stays stuck when you `/reload` right after logging in, before the
  /played answer arrives: Countless asks again (one more /played line in chat).
- Clicking a category shows it from the top, not at the old scroll position.
- The character menu stops at 16 rows and scrolls (mouse wheel or the arrows), so it no longer
  runs off the screen with many characters.
- The category list stops above "Hide stats with no value": if more categories are added than
  fit, the list scrolls with the mouse wheel instead of covering the checkbox.

## [2026-12-21 #18]

### Added

- A search box in the stats window: type part of a stat's name to see matching stats from
  every category. A section or category name shows all of its stats.
- "Hide stats with no value" checkbox in the window, saved across logins. It hides stats that
  show `--`; a 0 still shows (no deaths is a number too).
- A stat Countless hasn't started counting on a character (one that hasn't logged in since the
  stat was added) shows `--` instead of 0.

## [2026-12-21 #15]

### Added

- More stats, per character: loading screens, spells learned, gear slots changed, barber shop
  visits, hearthstone bound, screenshots, times camped; loot windows opened, things opened
  (lockboxes and the like), currency rewards, need/greed/disenchant rolls and passes, items destroyed; mounts
  summoned; longest fight, times crowd-controlled, honorable kills (from the game); deaths in
  instances, zones died in, spirit releases, resurrections offered; dungeon finder groups and
  completions, ready checks, boss fights won and lost; groups joined, group invites, whispers
  received and sent, guild messages sent (counted only, never stored), trade windows opened, trades completed and cancelled. New Loot and Social categories.

## [2026-12-17 #17]

### Changed

- New description in the AddOns list: "How many times did I...? Counts everything your
  characters do, from jumps to rolls of 1 and 100."

## [2026-12-16 #16]

### Added

- Level-ups shows a lifetime number for every character: its level − 1, with the WoW logo. The
  tooltip gives Countless's own count too.

## [2026-12-16 #14]

### Fixed

- A death is counted once. Logging in or reloading while dead no longer counts it again.

## [2026-12-16 #12]

### Fixed

- Characters with the same first name no longer share (and overwrite) each other's stats. Each
  character is now saved under its own ID, so a new character never gets the stats of a
  deleted one with the same name. Stats saved before this go to the first of them to log in.
  The window shows first name and surname with the ruleset in parentheses, e.g.
  "Plutonius Forever (Normal)", and the level when two characters share both. The character
  menu groups characters under their ruleset.

## [2026-12-16 #11]

### Added

- "Time logged in" shows each character's full /played time once you've logged into it with
  Countless. It's read at login, so the /played line shows in chat once per login.

## [2026-12-16 #10]

### Added

- Click a stat to compare it across characters: each character's value, highest first.

### Changed

- The stats window now looks like the game's Achievements > Statistics window: bronze category
  buttons on parchment on the left, banner headers and striped rows on the right.

## [2026-12-16 #9]

### Added

- Shows the game's own lifetime statistics where it keeps them, including from before Countless
  was installed: kills, killing blows, bosses, gold looted, flights, hearthstones, quests
  abandoned, food and potions (new Consumables category). Where Countless counts the same thing
  (deaths, quests completed, most gold owned), the game's number is shown and Countless's own
  count is in the tooltip. A small World of Warcraft logo marks every value that comes from the
  game.

## [2026-12-16 #6]

### Added

- A stats window, like the game's Statistics view: categories on the left, stats on the right.
  Show this character, another one, or all characters together (records show whose they are).
  Hover over a stat to see since when it's been counted, and for lists such as zones the top
  entries. Remove characters you no longer play. Opens with `/countless`, `/cl` or the minimap
  button; Escape closes it.

## [2026-12-16 #4]

### Added

- Counts, per character: logins, UI reloads, level-ups, experience gained, gold earned and spent,
  most gold owned, zone changes and zones visited, fights and time in combat, deaths, quests
  accepted and completed, instances entered (and which), time logged in and longest session.
  There was no window to show them yet.

## [2026-12-15 #8]

### Added

- An icon (an open ledger with a bar chart) for the minimap button, Titan Panel and the AddOns list.

## [2026-12-15 #1]

### Added

- First version: `/countless` (or `/cl`) command, saved settings, minimap button and Titan Panel support.
