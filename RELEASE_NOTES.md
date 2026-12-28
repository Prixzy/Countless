# Countless 1.0.0-beta.3

This is still a beta. A few counts haven't been fully tested yet, and estimated steps are off for
some races (too high on tauren, too low on gnomes). Please report anything odd at https://github.com/Prixzy/Countless/issues.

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

Full history: [CHANGELOG.md](https://github.com/Prixzy/Countless/blob/main/CHANGELOG.md) · [Report a bug](https://github.com/Prixzy/Countless/issues)
