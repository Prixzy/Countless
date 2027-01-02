# Countless

How many times did I...? Counts everything your characters do, from jumps to rolls of 1 and 100.

**Loot rolls:** group loot rolls (Need and Greed) are counted in every client language. `/roll` for a loot
master counts only when they use the Gargul addon with its chat messages in English (the default), and not
while the game hides chat from addons.

For WoW Forever (Interface 16001).

## Usage

`/countless` (or `/cl`) opens the stats window; the minimap button does too. Pick a
character, or all of them, at the top, and a category on the left. Hover over a stat to see
since when it's been counted. Right-click a stat to put it on the Dashboard, or click an empty box
there and choose one. A star left of a stat marks the ones already on it; click the star to take
one off. The Dashboard also shows how much of your played time Countless was there for.
`/cl help` lists the other commands.
The button under the categories shows your FPS, ping and Countless's memory use. It opens a
Performance page with the highest FPS and the highest and lowest ping, for this session and of all time on this computer.
Click "Stats" under the game's inspect window, or target a player and type `/cl inspect`, to
see that player's game statistics, with yours when you hover (not saved; boss kills need an
English client). That view lists only what the game counts, and has its own Dashboard picks.
The gear button beside the window's X opens "Settings": "Hide stats with no value", "Hide stats that are 0", "Hide stats
from WoW", "Hide stats from Countless", "Hide performance", "Hide the minimap icon", and profiles. "From WoW" means
the stats with the game's own number, also the ones Countless counts too, such as deaths. A
profile is a named set of settings: the Dashboard picks and the "Hide" boxes above the minimap one. Every character starts on "Default". Make one to give a character its own
setup, or use one profile on several characters; the character you're logged in to decides which
applies. The counted stats never depend on a profile.
The "!" button beside the window's X opens "Coming next", the stats planned next. Missing a stat, or found a
bug? Open an issue at https://github.com/Prixzy/Countless/issues, or comment on
https://www.curseforge.com/wow/addons/countless. The envelope button beside it has both addresses.

## Client languages

Countless works in every client language. A few stats depend on names, and their tooltip in
the window says so:

| Stat | In other languages |
|---|---|
| Different bosses killed (Dungeons and raids) | English client only: found by the English names of the game's boss statistics. |
| WoW's own statistics (in most categories) | The statistics have the game's names, in your client's language. Outside English, the boss kill statistics are listed one by one under Dungeons and raids. |
| Unique chests and boxes opened (the names in its tooltip) | Counted. Chest names are saved in your client's language, so after switching, two chest types with one name can count as two until both are opened again. |
| Creature type killed the most, Continent with the most killing blows, Mage portal taken most | Counted. The name after the number is the game's, in your client's language. |
| Places visited | Counted, with names in your client's language. Switching language starts new entries. |
| Skill-ups, Reputation gained and lost (the rows that open by skill or faction) | Counted, with names in your client's language. Switching language starts new entries. |
| Zones visited, Zones died in, Places died in, Instances | Counted, with names in your client's language. Switching language starts new entries. "Last deaths" shows the names as they were when you died. |

Everything else works the same in every language.
