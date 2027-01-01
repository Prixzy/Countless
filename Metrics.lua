-- What Countless counts: the list of metrics, and the functions that change and read them.
-- No events here (Tracker.lua counts) and no UI.
--
-- Each metric has:
--   id       key in a character's stats table (and game table, see below)
--   category, section, label   where and how the window shows it
--   kind     "sum"   a number; all characters: added up
--            "max"   a record; all characters: the highest, and whose it is
--            "keyed" { [name] = count }; all characters: merged, counts added up
--            "none"   no total (a statistic Countless doesn't know): all characters see it per character
--            "average" worked out (compute), never added up: all characters' rolls are merged first
--   top      a "keyed" metric shown as its biggest name and that count, not how many names
--   format   "number", "money" (copper), "time" (seconds), "decimal", "distance" (yards), "ms"
--            (milliseconds), "memory" (KB) or "memoryOfAll" (all addons' KB, after Countless's own)
--   game     the game's own statistic for it (an ID for GetStatistic), read by GameStats.lua
--            into the character's game table. Where the game has a value, the window shows
--            it: a lifetime number, from before Countless was installed.
--   gameOnly true if Countless can't count it itself (kills: the combat log is closed). Only the
--            game's value is read, never one an older version saved in the stats table.
--   gameSource  where the game's value comes from, for the tooltip, if not the statistics
--            (Time logged in: /played, read by Tracker.lua).
--   named    the game's value carries a name ("1400 (Humanoid)"), saved in the character's
--            game.names[id] and shown after the number.
--   compute  function(rolls, charKey) for metrics worked out from saved data when shown (the
--            /roll results, Rolls.lua; time per level, Timers.lua; last deaths, Deaths.lua): gets one
--            character's rolls, or all characters' merged, and the character's key (nil: all characters). Returns the
--            value (nil: none yet). Never stored.
--   countedAs  the id of the stat whose "counted since" a computed one shares.
--   details  function(rolls, charKey) for metrics whose row opens to its own rows (numbers,
--            ranges, levels, deaths) instead of one row per character: returns { { label, value, tooltip } }.
--   noZero   true if no value shows "--", not 0 (an average of nothing).
--   about, note  the tooltip's texts: what it counts, and a caveat. All of them are in About.lua.
--   nameFormat  how a "keyed" name is shown, if not as saved (string.format, e.g. "Level %s", or a function).
--   language "english" if it only works in an English game client (it matches English names);
--            "names" if it stores names in the client's language (zones). The window's tooltip
--            says so. Metrics without it work the same in every language.
local _, ns = ...

local function M(id, category, section, label, kind, format, game)
  return { id = id, category = category, section = section, label = label, kind = kind, format = format, game = game }
end

-- Only from the game's statistics.
local function G(id, category, section, label, kind, format, game)
  local metric = M(id, category, section, label, kind, format, game)
  metric.gameOnly = true
  return metric
end

-- A statistic whose value carries a name ("1400 (Humanoid)"): the name is saved beside the number
-- and shown after it. It's the game's, in the client's language, and replaced when the game's changes.
local function Named(metric)
  metric.named = true
  metric.language = "names"
  return metric
end

-- Game statistic IDs: the ones that had a value on Forever (docs/game-statistics.md).
ns.METRICS = {
  M("logins", "Character", "Sessions", "Logins", "sum"),
  M("reloads", "Character", "Sessions", "UI reloads", "sum"),
  M("loadingScreens", "Character", "Sessions", "Loading screens", "sum"),
  M("levelUps", "Character", "Experience", "Level-ups", "sum"),
  M("xp", "Character", "Experience", "Experience gained", "sum"),
  M("gearChanges", "Character", "Gear", "Gear slots changed", "sum"),
  M("durabilityLost", "Character", "Gear", "Durability points lost", "sum"),
  M("itemsBroken", "Character", "Gear", "Items broken", "sum"),
  G("factionsEncountered", "Character", "Reputation", "Factions encountered", "max", nil, 931),
  G("factionsHonored", "Character", "Reputation", "Factions at Honored or higher", "max", nil, 529),
  -- Messages.lua: reputation messages, in the client's language.
  M("repGained", "Character", "Reputation", "Reputation gained", "sum"),
  M("repLost", "Character", "Reputation", "Reputation lost", "sum"),
  M("barberVisits", "Character", "Other", "Barber shop visits", "sum"),
  G("timesCamped", "Character", "Other", "Times camped", "sum", nil, 64222),
  M("screenshots", "Character", "Other", "Screenshots taken", "sum"),

  -- Messages.lua: skill messages, in the client's language.
  M("skillUps", "Skills", "Skills", "Skill-ups", "sum"),
  M("spellsLearned", "Skills", "Skills", "Spells learned", "sum"),
  M("itemsCrafted", "Skills", "Professions", "Items crafted", "sum"),
  -- { [item ID] = number made }. Shown as the biggest one (metric.top), opening to all of them.
  M("craftedItems", "Skills", "Professions", "Most crafted item", "keyed"),
  M("fishingCatches", "Skills", "Professions", "Fishing catches", "sum"),
  M("oreVeinsMined", "Skills", "Professions", "Ore veins mined", "sum"),
  M("herbsPicked", "Skills", "Professions", "Herbs picked", "sum"),
  M("creaturesSkinned", "Skills", "Professions", "Creatures skinned", "sum"),
  G("professionsLearned", "Skills", "Professions", "Professions learned", "max", nil, 1199),
  G("professionsMaxed", "Skills", "Professions", "Professions at maximum skill", "max", nil, 1201),
  G("secondaryMaxed", "Skills", "Professions", "Secondary skills at maximum skill", "max", nil, 1200),
  G("weaponMaxed", "Skills", "Professions", "Weapon skills at maximum skill", "max", nil, 1202),
  G("skillAlchemy", "Skills", "Skill levels", "Alchemy skill", "max", nil, 1527),
  G("skillBlacksmithing", "Skills", "Skill levels", "Blacksmithing skill", "max", nil, 1532),
  G("skillCooking", "Skills", "Skill levels", "Cooking skill", "max", nil, 1524),
  G("skillEnchanting", "Skills", "Skill levels", "Enchanting skill", "max", nil, 1535),
  G("skillEngineering", "Skills", "Skill levels", "Engineering skill", "max", nil, 1544),
  G("skillFirstAid", "Skills", "Skill levels", "First Aid skill", "max", nil, 281),
  G("skillFishing", "Skills", "Skill levels", "Fishing skill", "max", nil, 1519),
  G("skillHerbalism", "Skills", "Skill levels", "Herbalism skill", "max", nil, 1538),
  G("skillLeatherworking", "Skills", "Skill levels", "Leatherworking skill", "max", nil, 1536),
  G("skillMining", "Skills", "Skill levels", "Mining skill", "max", nil, 1537),
  G("skillSkinning", "Skills", "Skill levels", "Skinning skill", "max", nil, 1541),
  G("skillTailoring", "Skills", "Skill levels", "Tailoring skill", "max", nil, 1542),
  G("recipesAlchemy", "Skills", "Recipes known", "Alchemy recipes", "max", nil, 1729),
  G("recipesBlacksmithing", "Skills", "Recipes known", "Blacksmithing plans", "max", nil, 1730),
  G("recipesCooking", "Skills", "Recipes known", "Cooking recipes", "max", nil, 1745),
  G("recipesEnchanting", "Skills", "Recipes known", "Enchanting formulae", "max", nil, 178),
  G("recipesEngineering", "Skills", "Recipes known", "Engineering schematics", "max", nil, 1734),
  G("recipesFirstAid", "Skills", "Recipes known", "First Aid manuals", "max", nil, 1748),
  G("recipesLeatherworking", "Skills", "Recipes known", "Leatherworking patterns", "max", nil, 1740),
  G("recipesSmelting", "Skills", "Recipes known", "Smelting recipes", "max", nil, 3216),
  G("recipesTailoring", "Skills", "Recipes known", "Tailoring patterns", "max", nil, 1741),

  M("moneyEarned", "Wealth", "Gold", "Gold earned", "sum", "money"),
  M("moneySpent", "Wealth", "Gold", "Gold spent", "sum", "money"),
  M("mostMoney", "Wealth", "Gold", "Most gold owned", "max", "money", 334),
  G("goldAcquired", "Wealth", "Income", "Total gold acquired", "sum", "money", 328),
  G("goldLooted", "Wealth", "Income", "Gold looted", "sum", "money", 333),
  G("goldFromQuests", "Wealth", "Income", "Gold from quest rewards", "sum", "money", 326),
  G("goldFromVendors", "Wealth", "Income", "Gold from vendors", "sum", "money", 921),
  M("goldFromAuctions", "Wealth", "Income", "Gold from auction sales", "sum", "money", 919),
  M("goldFromMail", "Wealth", "Income", "Gold from mail", "sum", "money"),
  G("goldPerDay", "Wealth", "Income", "Average gold earned per day", "max", "money", 753),
  G("goldOnTravel", "Wealth", "Spending", "Gold spent on travel", "sum", "money", 1146),
  G("goldOnPostage", "Wealth", "Spending", "Gold spent on postage", "sum", "money", 1148),
  M("goldOnRepairs", "Wealth", "Spending", "Gold spent on repairs", "sum", "money"),
  M("goldAtVendors", "Wealth", "Spending", "Gold spent at vendors", "sum", "money"),
  M("goldOnTraining", "Wealth", "Spending", "Gold spent on training", "sum", "money"),
  M("goldAtAuction", "Wealth", "Spending", "Gold spent at the auction house", "sum", "money"),
  G("auctionPurchases", "Wealth", "Auction house", "Auction purchases", "sum", nil, 330),
  G("biggestBid", "Wealth", "Auction house", "Most expensive bid", "max", "money", 331),
  G("auctionsPosted", "Wealth", "Auction house", "Auctions posted", "sum", nil, 329),
  G("biggestSale", "Wealth", "Auction house", "Most expensive auction sold", "max", "money", 332),
  M("goldTradedAway", "Wealth", "Trades and mail", "Gold given in trades", "sum", "money"),
  M("goldFromTrades", "Wealth", "Trades and mail", "Gold received in trades", "sum", "money"),
  M("goldMailed", "Wealth", "Trades and mail", "Gold mailed", "sum", "money"),

  M("itemsLooted", "Loot", "Items", "Items looted", "sum"),
  M("lootQuality", "Loot", "Items", "Items looted by quality", "keyed"),
  M("itemsDestroyed", "Loot", "Items", "Items destroyed", "sum"),
  M("lootWindows", "Loot", "Loot", "Loot windows opened", "sum"),
  M("containersOpened", "Loot", "Loot", "Chests and boxes opened", "sum"),
  M("containersReopened", "Loot", "Loot", "Chests and boxes reopened", "sum"),
  -- Worked out when shown (compute), from the kinds each character has opened (Tracker.lua).
  M("containerKinds", "Loot", "Loot", "Unique chests and boxes opened", "keyed"),
  M("chestsLeft", "Loot", "Loot", "Chests left with loot", "sum"),
  M("currencyRewards", "Loot", "Loot", "Currency rewards", "sum"),
  M("rollsNeed", "Loot", "Group loot", "Need rolls", "sum"),
  M("rollsGreed", "Loot", "Group loot", "Greed rolls", "sum"),
  M("rollsDisenchant", "Loot", "Group loot", "Disenchant rolls", "sum"),
  M("rollsPass", "Loot", "Group loot", "Passed on loot", "sum"),

  M("rolls1to100", "Rolls", "Rolls (1-100)", "Rolls", "sum"), -- not "rolls": that's the saved table
  M("rollAverage", "Rolls", "Rolls (1-100)", "Average roll", "average", "decimal"),
  M("rolled1", "Rolls", "Rolls (1-100)", "1s rolled", "sum"),
  M("rolled100", "Rolls", "Rolls (1-100)", "100s rolled", "sum"),
  M("rolled77", "Rolls", "Rolls (1-100)", "77s rolled", "sum"),
  M("rollResults", "Rolls", "Rolls (1-100)", "Different numbers rolled", "sum"),
  M("rollRanges", "Rolls", "Other ranges", "Other ranges used", "sum"),
  -- Group loot, from the game's loot history (LootRolls.lua); worked out when shown (compute).
  M("lootRollNeed", "Rolls", "Loot rolls", "Need rolls", "sum"),
  M("lootRollNeedWon", "Rolls", "Loot rolls", "Need rolls won", "sum"),
  M("lootRollGreed", "Rolls", "Loot rolls", "Greed rolls", "sum"),
  M("lootRollGreedWon", "Rolls", "Loot rolls", "Greed rolls won", "sum"),
  M("lootRoll1", "Rolls", "Loot rolls", "Loot rolls of 1", "sum"),
  M("lootRoll100", "Rolls", "Loot rolls", "Loot rolls of 100", "sum"),
  M("lootRollAverage", "Rolls", "Loot rolls", "Average loot roll", "average", "decimal"),
  -- How you did against others on them (ns.Luck, LootRolls.lua); worked out when shown (compute).
  M("luck", "Rolls", "Luck", "Cursed or Blessed", "sum", "luck"),
  M("lootFairShare", "Rolls", "Luck", "Rolls you should have won", "average", "decimal"),
  M("lootContestsWon", "Rolls", "Luck", "Rolls you won against others", "sum"),
  -- Who you lost those rolls to (LootRolls.lua); worked out when shown (compute).
  M("lootEpicsLost", "Rolls", "Lost rolls: Need and Greed", "Epics lost", "sum"),
  M("lootRollsLost", "Rolls", "Lost rolls: Need and Greed", "Loot rolls lost", "sum"),
  -- { [GUID] = times lost to }, shown as the biggest one (metric.top), opening to all of them.
  M("lootBeatsMost", "Rolls", "Lost rolls: Need and Greed", "Beats you most", "keyed"),
  -- The same for /roll with a loot master who uses Gargul (GargulRolls.lua).
  M("chatEpicsLost", "Rolls", "Lost rolls: /roll", "Epics lost (/roll)", "sum"),
  M("chatRollsLost", "Rolls", "Lost rolls: /roll", "Rolls lost (/roll)", "sum"),
  M("chatBeatsMost", "Rolls", "Lost rolls: /roll", "Beats you most (/roll)", "keyed"),
  M("rollsAll", "Rolls", "All rolls", "All rolls", "sum"),

  M("zoneChanges", "Travel", "Zones", "Zone changes", "sum"),
  M("zones", "Travel", "Zones", "Zones visited", "keyed"),
  M("subzones", "Travel", "Zones", "Places visited", "keyed"),
  G("flights", "Travel", "Getting around", "Flight paths taken", "sum", nil, 349),
  M("hearthstones", "Travel", "Getting around", "Times hearthed", "sum", nil, 353),
  M("hearthBinds", "Travel", "Getting around", "Hearthstone bound", "sum"),
  G("magePortals", "Travel", "Getting around", "Mage portals taken", "sum", nil, 350),
  Named(G("portalMost", "Travel", "Getting around", "Mage portal taken most", "max", nil, 1339)),
  M("mountsSummoned", "Travel", "Getting around", "Mounts summoned", "sum"),
  -- Movement.lua. The total, steps and time standing are worked out when shown (compute).
  M("distance", "Travel", "Distance", "Distance travelled", "sum", "distance"),
  M("distanceOnFoot", "Travel", "Distance", "Distance on foot", "sum", "distance"),
  M("distanceMounted", "Travel", "Distance", "Distance mounted", "sum", "distance"),
  M("distanceSwimming", "Travel", "Distance", "Distance swimming", "sum", "distance"),
  M("distanceInVehicles", "Travel", "Distance", "Distance in vehicles", "sum", "distance"),
  M("distanceFlown", "Travel", "Distance", "Distance on flight paths", "sum", "distance"),
  M("steps", "Travel", "Distance", "Steps (estimated)", "sum"),
  M("jumps", "Travel", "Movement", "Jumps", "sum"),
  M("circlesRun", "Travel", "Movement", "Circles run", "sum"),
  M("circlesInARow", "Travel", "Movement", "Most circles in a row", "max"),
  M("falls", "Travel", "Movement", "Falls", "sum"), -- Dangers.lua
  M("longestFall", "Travel", "Movement", "Longest fall", "max", "time"),

  M("fights", "Combat", "Fights", "Fights", "sum"),
  M("combatTime", "Combat", "Fights", "Time in combat", "sum", "time"),
  M("longestFight", "Combat", "Fights", "Longest fight", "max", "time"),
  M("lossOfControl", "Combat", "Fights", "Times crowd-controlled", "sum"),
  M("spellsCast", "Combat", "Fights", "Spells cast", "sum"),
  -- { [spell ID] = casts the player made }, shown as the biggest one (metric.top), ranks added up
  -- by name, opening to all of them. Effects that went off by themselves: stats.spellEffects.
  M("spellCasts", "Combat", "Fights", "Most cast spell", "keyed"),
  M("targetsSelected", "Combat", "Fights", "Targets selected", "sum"),
  -- Dangers.lua. Only mobs the player targets.
  M("eliteFights", "Combat", "Risky fights", "Fights against elites", "sum"),
  M("highLevelFights", "Combat", "Risky fights", "Fights against mobs 3+ levels above you", "sum"),
  M("highestMob", "Combat", "Risky fights", "Highest level mob fought", "max"),
  M("beatings", "Combat", "Close calls", "Took more damage than your health, and lived", "sum"),
  M("biggestBeating", "Combat", "Close calls", "Biggest beating survived", "max", "percent"),
  M("lowHealth", "Combat", "Close calls", "Low health warnings", "sum"), -- Dangers.lua
  -- { [spell ID] = times }: the row shows the presses added up and opens to one row each.
  M("emergencyButtons", "Combat", "Close calls", "Emergency buttons pressed", "keyed"),
  -- From the game's damage meter (Damage.lua).
  M("damageDone", "Combat", "Damage and healing", "Damage done", "sum"),
  M("mostDamageFight", "Combat", "Damage and healing", "Most damage in one fight", "max"),
  M("overkill", "Combat", "Damage and healing", "Overkill damage", "sum"),
  M("spellDamage", "Combat", "Damage and healing", "Damage by spell", "keyed"),
  M("healingDone", "Combat", "Damage and healing", "Healing done", "sum"),
  M("absorbs", "Combat", "Damage and healing", "Damage absorbed", "sum"),
  M("damageTaken", "Combat", "Damage and healing", "Damage taken", "sum"),
  M("avoidableDamage", "Combat", "Damage and healing", "Avoidable damage taken", "sum"),
  M("interrupts", "Combat", "Damage and healing", "Spells interrupted", "sum"),
  M("dispels", "Combat", "Damage and healing", "Dispels", "sum"),
  G("kills", "Combat", "Kills", "Total kills", "sum", nil, 1197),
  G("xpKills", "Combat", "Kills", "Kills that gave experience or honor", "sum", nil, 1198),
  G("creatureKills", "Combat", "Kills", "Creatures killed", "sum", nil, 107),
  G("critterKills", "Combat", "Kills", "Critters killed", "sum", nil, 108),
  G("creatureTypes", "Combat", "Kills", "Creature types killed", "max", nil, 1337),
  Named(G("creatureTypeMost", "Combat", "Kills", "Creature type killed the most", "max", nil, 1336)),
  Named(G("continentMost", "Combat", "Kills", "Continent with the most killing blows", "max", nil, 1489)),
  G("killingBlows", "Combat", "Kills", "Killing blows", "sum", nil, 1487),
  G("worldKillingBlows", "Combat", "Kills", "Killing blows in the world", "sum", nil, 1488),
  -- Pvp.lua: your killing blows on enemy players.
  M("playerKills", "PvP", "Player kills", "Players killed", "sum"),
  M("soloKills", "PvP", "Player kills", "Solo kills", "sum"),
  M("killStreak", "PvP", "Player kills", "Kills since your last death", "none"),
  M("bestKillStreak", "PvP", "Player kills", "Longest kill streak", "max"),
  M("mostKillsFight", "PvP", "Player kills", "Most kills in one fight", "max"),
  M("killLevels", "PvP", "Player kills", "Kills by level", "sum"), -- from stats.playerKillLevels
  M("levelGap", "PvP", "Player kills", "Biggest level gap beaten", "max"),
  M("untouchedKills", "PvP", "Player kills", "Untouched kills", "sum"),
  -- Duels won and solo kills (Pvp.lua): { duel = n, kill = n }, shown added up.
  M("wins1v1", "PvP", "1v1 wins", "1v1 wins", "keyed"),
  M("wins1v1Healthy", "PvP", "1v1 wins", "1v1 wins without low health", "keyed"),
  M("wins1v1Quarter", "PvP", "1v1 wins", "1v1 wins, damage up to 25% of health", "keyed"),
  M("wins1v1Half", "PvP", "1v1 wins", "1v1 wins, damage up to 50% of health", "keyed"),
  M("wins1v1Most", "PvP", "1v1 wins", "1v1 wins, damage up to 75% of health", "keyed"),
  -- From GetPVPLifetimeStats (GameStats.lua), not GetStatistic.
  G("honorKills", "PvP", "Honor and duels", "Honorable kills", "sum"),
  M("duels", "PvP", "Honor and duels", "Duels", "sum"),
  M("duelsWon", "PvP", "Honor and duels", "Duels won", "sum"),
  M("duelsLost", "PvP", "Honor and duels", "Duels lost", "sum"),
  M("duelsWonUntouched", "PvP", "Honor and duels", "Duels won untouched", "sum"),
  M("bestDuelStreak", "PvP", "Honor and duels", "Longest duel win streak", "max"),

  M("deaths", "Deaths", "Deaths", "Deaths", "sum", nil, 60),
  M("instanceDeaths", "Deaths", "Deaths", "Deaths in instances", "sum"),
  G("raidDungeonDeaths", "Deaths", "Deaths", "Raid and dungeon deaths", "sum", nil, 321),
  G("dungeonDeaths", "Deaths", "Deaths", "Deaths in 5-player dungeons", "sum", nil, 918),
  M("deathZones", "Deaths", "Deaths", "Zones died in", "keyed"),
  -- Deaths.lua. "Last deaths" is worked out from the saved log when shown (compute, details).
  M("deathLevels", "Deaths", "Deaths", "Levels died at", "keyed"),
  M("deathSubzones", "Deaths", "Deaths", "Places died in", "keyed"),
  M("deathCauses", "Deaths", "Deaths", "Causes of death", "keyed"), -- Dangers.lua
  M("deathLog", "Deaths", "Deaths", "Last deaths", "sum"),
  -- Dangers.lua: worked out when shown, from char.life and the saved records.
  M("aliveNow", "Deaths", "Lives", "Time without dying", "none", "time"),
  M("aliveLongest", "Deaths", "Lives", "Longest time without dying", "max", "time"),
  M("aliveLevels", "Deaths", "Lives", "Levels gained without dying", "max"),
  M("spiritReleases", "Deaths", "Coming back", "Spirit releases", "sum"),
  M("resurrectOffers", "Deaths", "Coming back", "Resurrections offered", "sum"),
  M("breathLow", "Deaths", "Close calls", "Breath nearly gone", "sum"), -- Dangers.lua
  M("fatigue", "Deaths", "Close calls", "Times in fatigue", "sum"),

  M("questsAccepted", "Quests", "Quests", "Quests accepted", "sum"),
  M("questsCompleted", "Quests", "Quests", "Quests completed", "sum", nil, 98),
  M("questsAbandoned", "Quests", "Quests", "Quests abandoned", "sum", nil, 94),

  M("instancesEntered", "Dungeons and raids", "Instances", "Instances entered", "sum"),
  M("instances", "Dungeons and raids", "Instances", "Instances", "keyed"),
  -- Going back into the instance after dying in it and releasing outside (Tracker.lua).
  M("corpseRuns", "Dungeons and raids", "Instances", "Corpse runs back in", "sum"),
  G("dungeonsEntered", "Dungeons and raids", "Instances", "5-player dungeons entered", "sum", nil, 932),
  M("dungeonFinderGroups", "Dungeons and raids", "Instances", "Dungeon finder groups", "sum"),
  M("dungeonFinderDone", "Dungeons and raids", "Instances", "Dungeon finder dungeons completed", "sum"),
  M("readyChecks", "Dungeons and raids", "Instances", "Ready checks", "sum"),
  M("bossFights", "Dungeons and raids", "Bosses", "Boss fights", "sum"),
  M("bossWins", "Dungeons and raids", "Bosses", "Boss fights won", "sum"),
  M("bossWipes", "Dungeons and raids", "Bosses", "Boss fights lost", "sum"),
  -- Every "<Boss> kills (<Instance>)" statistic, collected by name (GameStats.lua).
  G("bossKills", "Dungeons and raids", "Bosses", "Different bosses killed", "keyed"),

  G("food", "Consumables", "Consumables", "Food eaten", "sum", nil, 347),
  G("drinks", "Consumables", "Consumables", "Beverages consumed", "sum", nil, 346),
  G("healthPotions", "Consumables", "Consumables", "Health potions consumed", "sum", nil, 345),
  G("manaPotions", "Consumables", "Consumables", "Mana potions consumed", "sum", nil, 922),
  G("elixirs", "Consumables", "Consumables", "Elixirs consumed", "sum", nil, 923),
  G("bandages", "Consumables", "Consumables", "Bandages used", "sum", nil, 344),
  G("flasks", "Consumables", "Consumables", "Flasks consumed", "sum", nil, 811),
  G("healthstones", "Consumables", "Consumables", "Healthstones used", "sum", nil, 812),

  M("groupsJoined", "Social", "Groups", "Groups joined", "sum"),
  M("partyInvites", "Social", "Groups", "Group invites received", "sum"),
  M("emotesUsed", "Social", "Chat", "Emotes used", "sum"),
  M("emotes", "Social", "Chat", "Different emotes used", "keyed"),
  M("saysSent", "Social", "Chat", "Messages said", "sum"),
  M("yellsSent", "Social", "Chat", "Messages yelled", "sum"),
  M("whispersReceived", "Social", "Chat", "Whispers received", "sum"),
  M("whispersSent", "Social", "Chat", "Whispers sent", "sum"),
  M("guildMessagesSent", "Social", "Chat", "Guild messages sent", "sum"),
  M("mailsSent", "Social", "Mail", "Mails sent", "sum"),
  M("mailRecipients", "Social", "Mail", "Mails sent to", "keyed"),
  M("codMails", "Social", "Mail", "Cash on delivery mails sent", "sum"),
  M("mailItems", "Social", "Mail", "Items mailed", "sum"),
  M("trades", "Social", "Trading", "Trade windows opened", "sum"),
  M("tradesCompleted", "Social", "Trading", "Trades completed", "sum"),
  M("tradesCancelled", "Social", "Trading", "Trades cancelled", "sum"),

  M("sessionTime", "Time", "Sessions", "Time logged in", "sum", "time"),
  M("longestSession", "Time", "Sessions", "Longest session", "max", "time"),
  -- Seconds per day / hour / weekday (local time): the count is how many, the tooltip the most.
  M("playDays", "Time", "When you play", "Days played", "keyed", "time"),
  M("playHours", "Time", "When you play", "Hours of the day played", "keyed", "time"),
  M("playWeekdays", "Time", "When you play", "Weekdays played", "keyed", "time"),

  -- Timers (Timers.lua): running states added up in seconds, never polled.
  M("timePerLevel", "Time", "Time per level", "Time per level", "sum", "time"), -- from stats.levelTimes
  M("timeMounted", "Time", "Moving", "Time mounted", "sum", "time"),
  M("timeOnFoot", "Time", "Moving", "Time on foot", "sum", "time"),
  M("timeRiding", "Time", "Moving", "Time riding", "sum", "time"),
  M("timeSwimming", "Time", "Moving", "Time swimming", "sum", "time"),
  M("timeStanding", "Time", "Moving", "Time standing still", "sum", "time"),
  M("timeOnFlights", "Time", "Moving", "Time on flight paths", "sum", "time"),
  M("timeDead", "Time", "Other", "Time dead", "sum", "time"),
  M("timeAFK", "Time", "Other", "Time AFK", "sum", "time"),
  M("timeResting", "Time", "Other", "Time resting", "sum", "time"),
  M("timeInInstances", "Time", "Other", "Time in instances", "sum", "time"),
  M("timePvP", "Time", "Other", "Time flagged for PvP", "sum", "time"),

  -- Only in the Hardcore page (ns.HARDCORE_SECTIONS): no category of their own in the list.
  M("hardcoreDeaths", "Hardcore", "Hardcore world", "Hardcore deaths announced", "sum"),
  M("fallen", "Hardcore", "Hall of the fallen", "Hall of the fallen", "sum"), -- Deaths.lua

  -- Performance.lua, on its own page (no category in the list). All but the two Countless records
  -- are about this computer and worked out when shown (compute, below).
  M("fpsNow", "Performance", "Frames per second", "FPS now", "sum", "fps"),
  M("fpsSessionHigh", "Performance", "Frames per second", "Highest FPS this session", "max", "fps"),
  M("fpsHigh", "Performance", "Frames per second", "Highest FPS of all time", "max", "fps"),
  M("pingWorld", "Performance", "Ping", "Ping now, world", "sum", "ping"),
  M("pingHome", "Performance", "Ping", "Ping now, home", "sum", "ping"),
  M("pingSessionHigh", "Performance", "Ping", "Highest world ping this session", "max", "ping"),
  M("pingSessionLow", "Performance", "Ping", "Lowest world ping this session", "max", "ping"),
  M("pingHigh", "Performance", "Ping", "Highest world ping of all time", "max", "ping"),
  M("pingLow", "Performance", "Ping", "Lowest world ping of all time", "max", "ping"),
  M("cpuAverage", "Performance", "Countless itself", "CPU time per frame", "sum", "ms"),
  M("cpuPeak", "Performance", "Countless itself", "Highest CPU spike", "max", "ms"),
  M("memoryNow", "Performance", "Countless itself", "Memory in use", "sum", "memory"),
  M("memoryShare", "Performance", "Countless itself", "Memory among all addons", "sum", "memoryOfAll"),
  M("memoryPeak", "Performance", "Countless itself", "Most memory in use", "max", "memory"),
}

ns.METRIC_BY_ID = {}
for _, m in ipairs(ns.METRICS) do
  m.format = m.format or "number"
  ns.METRIC_BY_ID[m.id] = m
end
-- The Hardcore page: its sections and stats, in order. Most stats also have their own category.
ns.HARDCORE_SECTIONS = {
  { "This life", { "aliveNow", "aliveLevels" } },
  { "Close calls", { "beatings", "biggestBeating", "lowHealth", "breathLow", "emergencyButtons" } },
  { "Risky fights", { "eliteFights", "highLevelFights", "highestMob", "lossOfControl" } },
  { "Falls", { "falls", "longestFall" } },
  { "Hardcore world", { "hardcoreDeaths", "timePvP" } },
  { "Hall of the fallen", { "fallen" } },
}
for _, section in ipairs(ns.HARDCORE_SECTIONS) do
  for _, id in ipairs(section[2]) do
    ns.METRIC_BY_ID[id].hardcore = section[1]
  end
end
-- The Hardcore page (all its sections), and the part of it that's in no other category (own), for
-- the search. Built once.
local page, pageOwn
function ns.HardcorePage()
  if page then
    return page, pageOwn
  end
  page, pageOwn = { name = "Hardcore", sections = {} }, { name = "Hardcore", sections = {} }
  for _, entry in ipairs(ns.HARDCORE_SECTIONS) do
    local section, mine = { name = entry[1], metrics = {} }, { name = entry[1], metrics = {} }
    for _, id in ipairs(entry[2]) do
      local metric = ns.METRIC_BY_ID[id]
      section.metrics[#section.metrics + 1] = metric
      if metric.category == "Hardcore" then
        mine.metrics[#mine.metrics + 1] = metric
      end
    end
    page.sections[#page.sections + 1] = section
    if #mine.metrics > 0 then
      pageOwn.sections[#pageOwn.sections + 1] = mine
    end
  end
  return page, pageOwn
end
-- The Performance page: its sections and stats, built once.
local performance
function ns.PerformancePage()
  if not performance then
    performance = { name = "Performance", sections = {} }
    local section
    for _, metric in ipairs(ns.METRICS) do
      if metric.category == "Performance" then
        if not section or section.name ~= metric.section then
          section = { name = metric.section, metrics = {} }
          performance.sections[#performance.sections + 1] = section
        end
        section.metrics[#section.metrics + 1] = metric
      end
    end
  end
  return performance
end
ns.METRIC_BY_ID.sessionTime.gameSource = "/played"
ns.METRIC_BY_ID.honorKills.gameSource = "the game's PvP stats"
-- Damage and healing: the game's damage meter, the player's own entry.
-- { [name] = casts } for a character or all: ranks share a name. The game names them when shown.
local function CastsByName(charKey)
  local names = {}
  for _, char in pairs(charKey and { ns.LookupChar(charKey) } or CountlessDB.chars) do
    for key, casts in pairs(char.stats and char.stats.spellCasts or {}) do
      local spellID = tonumber(key)
      local name = spellID and C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spellID)
      name = ns.IsReadable(name) and name or "Spell " .. key
      names[name] = (names[name] or 0) + casts
    end
  end
  return names
end
ns.METRIC_BY_ID.spellCasts.top = true
ns.METRIC_BY_ID.spellCasts.noZero = true -- "--" until something is cast
ns.METRIC_BY_ID.spellCasts.nameFormat = function(name)
  return name
end
ns.METRIC_BY_ID.spellCasts.compute = function(_, charKey)
  local names = CastsByName(charKey)
  return next(names) and names or nil
end
ns.METRIC_BY_ID.spellCasts.details = function(_, charKey)
  return ns.TotalRows(CastsByName(charKey))
end
ns.METRIC_BY_ID.spellDamage.nameFormat = function(key)
  return ns.SpellName(key)
end
ns.METRIC_BY_ID.spellDamage.details = function(_, charKey)
  return ns.SpellDamageRows(charKey)
end
-- A counted duel is won or lost (Messages.lua), so the lost ones are worked out, never saved: duels
-- from before this stat count too, and it's "counted since" whenever duels are.
ns.METRIC_BY_ID.duelsLost.countedAs = "duels"
ns.METRIC_BY_ID.duelsLost.compute = function(_, charKey)
  local duels = ns.GetStat(charKey, "duels")
  return duels and duels - (ns.GetStat(charKey, "duelsWon") or 0)
end
ns.METRIC_BY_ID.biggestBeating.noZero = true
-- This computer's values (Performance.lua), the same whichever character is asked for (live). The
-- highs and lows are records of this session or of all time, not of a character.
for id, read in pairs({
  fpsNow = function() return ns.FPS() end,
  pingWorld = function() return (ns.Ping()) end,
  pingHome = function() return select(2, ns.Ping()) end,
  fpsSessionHigh = function() return ns.PerformanceRecord("fpsHigh") end,
  fpsHigh = function() return ns.PerformanceRecord("fpsHigh", true) end,
  pingSessionHigh = function() return ns.PerformanceRecord("pingHigh") end,
  pingSessionLow = function() return ns.PerformanceRecord("pingLow") end,
  pingHigh = function() return ns.PerformanceRecord("pingHigh", true) end,
  pingLow = function() return ns.PerformanceRecord("pingLow", true) end,
  cpuAverage = function() return ns.CPUAverage() end,
  memoryNow = function() return ns.MemoryInUse() end,
  -- The value is all addons' memory; it's shown with Countless's own before it.
  memoryShare = function() return ns.MemoryInUse() and ns.MemoryOfAllAddons() end,
}) do
  local metric = ns.METRIC_BY_ID[id]
  metric.noSince, metric.noZero, metric.live = true, true, true
  metric.compute = read
end
ns.METRIC_BY_ID.cpuPeak.noZero = true
ns.METRIC_BY_ID.memoryPeak.noZero = true
-- compute returns value, holder, any: the record holder shows for all characters. Not counted from
-- a moment (noSince): they're worked out from the character's life.
for id, compute in pairs({ aliveNow = "AliveNow", aliveLongest = "LongestAlive", aliveLevels = "LevelsAlive" }) do
  local metric = ns.METRIC_BY_ID[id]
  metric.holds, metric.noSince, metric.noZero = true, true, true
  metric.compute = function(_, charKey)
    return ns[compute](charKey)
  end
end
-- "keyed" shows how many names; this one shows the presses (total), and opens to each ability.
ns.METRIC_BY_ID.emergencyButtons.total = true
ns.METRIC_BY_ID.emergencyButtons.nameFormat = function(key)
  return ns.SpellName(key)
end
ns.METRIC_BY_ID.emergencyButtons.details = function(_, charKey)
  return ns.BreakdownRows(charKey, "emergencyButtons", ns.SpellName)
end
ns.METRIC_BY_ID.fallen.noSince = true
ns.METRIC_BY_ID.fallen.compute = function()
  return #ns.GetFallen()
end
ns.METRIC_BY_ID.fallen.details = function()
  return ns.FallenRows()
end
-- Movement (Movement.lua): distance by the way of travelling, time moving and standing.
ns.METRIC_BY_ID.distance.compute = function(_, charKey)
  return ns.TotalDistance(charKey)
end
ns.METRIC_BY_ID.steps.compute = function(_, charKey)
  return ns.EstimatedSteps(charKey)
end
ns.METRIC_BY_ID.timeStanding.compute = function(_, charKey)
  return ns.StandingTime(charKey)
end

-- Loot, skills, reputation and duels (Messages.lua).
ns.METRIC_BY_ID.lootQuality.nameFormat = function(key)
  return ns.QualityName(key)
end
-- An item's name in the client's language, or nil while the game doesn't know it.
function ns.ItemName(itemID)
  if not (C_Item and C_Item.GetItemNameByID) then
    return nil
  end
  local ok, name = pcall(C_Item.GetItemNameByID, itemID)
  return ok and ns.IsReadable(name) and name or nil
end

-- An item's name for a list or a value, "Item <id>" while the game doesn't know it. Then the game
-- is asked once to load it, and the window's next refresh has the name.
local requested = {}
function ns.ItemLabel(key)
  local itemID = tonumber(key)
  local name = itemID and ns.ItemName(itemID)
  if name then
    return name
  end
  if itemID and not requested[itemID] and C_Item and C_Item.RequestLoadItemDataByID then
    requested[itemID] = true
    pcall(C_Item.RequestLoadItemDataByID, itemID)
  end
  return "Item " .. tostring(key)
end

ns.METRIC_BY_ID.craftedItems.top = true
ns.METRIC_BY_ID.craftedItems.noZero = true -- "--", not 0, until something is made
ns.METRIC_BY_ID.craftedItems.nameFormat = ns.ItemLabel
ns.METRIC_BY_ID.craftedItems.details = function(_, charKey)
  return ns.BreakdownRows(charKey, "craftedItems", ns.ItemLabel)
end

-- The one name a kind goes by, or nil: an item's from the game, else the one this character saved
-- (likeliest in the client's language), else any character's (the first in order, to stay the same).
local function KindName(kind)
  if kind:sub(1, 1) == "i" then
    local name = ns.ItemName(tonumber(kind:sub(2)))
    if name then
      return name
    end
  end
  local own = ns.char and ns.char.openedKinds and ns.char.openedKinds[kind]
  if own and own.name then
    return own.name
  end
  local first
  for _, char in pairs(CountlessDB.chars) do
    local entry = char.openedKinds and char.openedKinds[kind]
    if entry and entry.name and (not first or entry.name < first) then
      first = entry.name
    end
  end
  return first
end

-- { [name] = times opened }: kinds that share a name are one, also across characters.
ns.METRIC_BY_ID.containerKinds.language = "names" -- chest names, saved in the client's language
ns.METRIC_BY_ID.containerKinds.compute = function(_, charKey)
  local names = {}
  for _, char in pairs(charKey and { ns.LookupChar(charKey) } or CountlessDB.chars) do
    for kind, entry in pairs(char.openedKinds or {}) do
      local name = KindName(kind) or (kind:sub(1, 1) == "i" and "Item " or "Unnamed chest #") .. kind:sub(2)
      names[name] = (names[name] or 0) + entry.count
    end
  end
  return next(names) and names or nil
end
ns.METRIC_BY_ID.skillUps.language = "names" -- skill names in the client's language
ns.METRIC_BY_ID.skillUps.details = function(_, charKey)
  return ns.BreakdownRows(charKey, "skillNames")
end
ns.METRIC_BY_ID.repGained.language = "names" -- faction names in the client's language
ns.METRIC_BY_ID.repGained.details = function(_, charKey)
  return ns.BreakdownRows(charKey, "repGainedBy")
end
ns.METRIC_BY_ID.repLost.language = "names"
ns.METRIC_BY_ID.repLost.details = function(_, charKey)
  return ns.BreakdownRows(charKey, "repLostBy")
end
-- Player kills (Pvp.lua).
ns.METRIC_BY_ID.playerKills.details = function(_, charKey)
  return ns.BreakdownRows(charKey, "playerKillClasses", ns.ClassName)
end
for _, id in ipairs({ "killStreak", "killLevels", "levelGap" }) do
  ns.METRIC_BY_ID[id].countedAs = "playerKills" -- worked out, so since the kills are counted
end
ns.METRIC_BY_ID.killStreak.holds = true
ns.METRIC_BY_ID.killStreak.compute = function(_, charKey)
  return ns.KillStreak(charKey)
end
ns.METRIC_BY_ID.killLevels.compute = function(_, charKey)
  return ns.KillsByLevel(charKey)
end
ns.METRIC_BY_ID.killLevels.details = function(_, charKey)
  return ns.KillLevelRows(charKey)
end
ns.METRIC_BY_ID.levelGap.holds, ns.METRIC_BY_ID.levelGap.noZero = true, true
ns.METRIC_BY_ID.levelGap.compute = function(_, charKey)
  return ns.BiggestLevelGap(charKey)
end

for _, id in ipairs({ "wins1v1", "wins1v1Healthy", "wins1v1Quarter", "wins1v1Half", "wins1v1Most" }) do
  local metric = ns.METRIC_BY_ID[id]
  metric.total = true
  metric.nameFormat = function(key)
    return ns.PvpWinName(key)
  end
  metric.details = function(_, charKey)
    return ns.BreakdownRows(charKey, id, metric.nameFormat)
  end
end

-- Mail and durability (Mail.lua, Durability.lua).
ns.METRIC_BY_ID.mailRecipients.nameFormat = function(key)
  return ns.MailRecipientName(key)
end
-- Activity counters (Activity.lua, Tracker.lua).
ns.METRIC_BY_ID.emotes.nameFormat = function(key)
  return ns.EmoteName(key)
end
ns.METRIC_BY_ID.subzones.language = "names" -- place names in the client's language
ns.METRIC_BY_ID.deathZones.language = "names" -- zone names in the client's language
ns.METRIC_BY_ID.deathSubzones.language = "names"
ns.METRIC_BY_ID.deathLevels.nameFormat = "Level %s"
ns.METRIC_BY_ID.longestFall.noZero = true -- "--", not 0s, until there is one
ns.METRIC_BY_ID.deathCauses.nameFormat = function(key)
  return ns.CauseName(key)
end
ns.METRIC_BY_ID.bossKills.language = "english" -- "<Boss> kills (<Instance>)" statistic names
ns.METRIC_BY_ID.zones.language = "names"
ns.METRIC_BY_ID.instances.language = "names"

-- /roll metrics, worked out from the saved results (Rolls.lua) when shown.
local function Lucky(rolls)
  return rolls and rolls[ns.ROLLS.LUCKY]
end
local function LuckyCount(number)
  return function(rolls)
    local range = Lucky(rolls)
    return range and (range[number] or 0)
  end
end
local ROLL_COMPUTE = {
  rolls1to100 = function(rolls)
    local range = Lucky(rolls)
    return range and range.n
  end,
  rollAverage = function(rolls)
    local range = Lucky(rolls)
    if range and range.n > 0 then
      return ns.RangeSummary(ns.ROLLS.LUCKY, range).sum / range.n
    end
  end,
  rolled1 = LuckyCount(1),
  rolled100 = LuckyCount(100),
  rolled77 = LuckyCount(77),
  rollResults = function(rolls)
    local range = Lucky(rolls)
    if not range then
      return nil
    end
    local n = 0
    for number = 1, 100 do
      if range[number] then
        n = n + 1
      end
    end
    return n
  end,
  rollRanges = function(rolls)
    return rolls and #ns.OtherRanges(rolls)
  end,
  -- /roll and loot rolls together (the second argument is the character key, as for every compute).
  rollsAll = function(rolls, charKey)
    local loot = ns.LootRollTotals(ns.GetLootRolls(charKey))
    if not rolls and loot == 0 then
      return nil
    end
    local n = loot
    for _, range in pairs(rolls or {}) do
      n = n + range.n
    end
    return n
  end,
}
for id, compute in pairs(ROLL_COMPUTE) do
  ns.METRIC_BY_ID[id].compute = compute
end
ns.METRIC_BY_ID.rollAverage.noZero = true

-- Loot rolls (LootRolls.lua): what you rolled on group loot, from the game's loot history, once a
-- drop is finished. Passes are never counted here (they're under Loot).
local function LootCompute(read)
  return function(_, charKey)
    local rolls = ns.GetLootRolls(charKey)
    local value = read(rolls)
    return value
  end
end
local LOOT_COMPUTE = {
  lootRollNeed = LootCompute(function(rolls)
    local rolled = ns.LootRollTotals(rolls, "need")
    return rolled > 0 and rolled or nil
  end),
  lootRollNeedWon = LootCompute(function(rolls)
    local rolled, won = ns.LootRollTotals(rolls, "need")
    return rolled > 0 and won or nil
  end),
  lootRollGreed = LootCompute(function(rolls)
    local rolled = ns.LootRollTotals(rolls, "greed")
    return rolled > 0 and rolled or nil
  end),
  lootRollGreedWon = LootCompute(function(rolls)
    local rolled, won = ns.LootRollTotals(rolls, "greed")
    return rolled > 0 and won or nil
  end),
  lootRoll1 = LootCompute(function(rolls)
    return ns.LootRollTotals(rolls) > 0 and ns.LootRollsOf(rolls, 1) or nil
  end),
  lootRoll100 = LootCompute(function(rolls)
    return ns.LootRollTotals(rolls) > 0 and ns.LootRollsOf(rolls, 100) or nil
  end),
  lootRollAverage = LootCompute(function(rolls)
    return ns.LootRollAverage(rolls)
  end),
}
for id, compute in pairs(LOOT_COMPUTE) do
  ns.METRIC_BY_ID[id].compute = compute
end
ns.METRIC_BY_ID.lootRollAverage.noZero = true
-- Luck (LootRolls.lua). The value is the number, with a half-step either side of 50 so the shown
-- text knows which way an even 50 went (ns.FormatStat).
ns.METRIC_BY_ID.luck.noZero = true -- "--" until the first contest
ns.METRIC_BY_ID.luck.compute = function(_, charKey)
  local luck = ns.Luck(charKey)
  if luck then
    return luck.number ~= 50 and luck.number or (luck.blessed and 50.1 or 49.9)
  end
end
ns.METRIC_BY_ID.luck.details = function(_, charKey)
  return ns.LuckRows(charKey)
end
-- A line for the tooltip: how much the number is worth.
ns.METRIC_BY_ID.luck.basis = function(charKey)
  local luck = ns.Luck(charKey)
  if luck then
    local text = "Based on " .. ns.FormatNumber(luck.rolls) .. (luck.rolls == 1 and " roll." or " rolls.")
    return luck.rolls < 10 and text .. " Under 10 it means little." or text
  end
end
ns.METRIC_BY_ID.lootFairShare.noZero = true
ns.METRIC_BY_ID.lootFairShare.compute = function(_, charKey)
  local luck = ns.Luck(charKey)
  return luck and luck.fair
end
ns.METRIC_BY_ID.lootContestsWon.compute = function(_, charKey)
  local luck = ns.Luck(charKey)
  return luck and luck.wins
end

-- Lost rolls (LootRolls.lua): which items, and to whom, on group loot and on /roll with Gargul.
local function LostMetrics(source, epicsID, allID, beatsID)
  for _, id in ipairs({ epicsID, allID }) do
    local quality = id == epicsID and 4 or nil -- 4: Epic and up; nil: every item
    local metric = ns.METRIC_BY_ID[id]
    metric.language = "names" -- item names, saved in the client's language
    metric.compute = function(_, charKey)
      return ns.LostRollCount(charKey, quality, source)
    end
    metric.details = function(_, charKey)
      return ns.LostItemRows(charKey, quality, source)
    end
  end
  local beats = ns.METRIC_BY_ID[beatsID]
  beats.top = true
  beats.noZero = true -- "--" until someone does
  beats.nameFormat = function(guid)
    return ns.RivalName(guid, source)
  end
  beats.compute = function(_, charKey)
    return ns.BeatenBy(charKey, source)
  end
  beats.details = function(_, charKey)
    return ns.RivalRows(charKey, source)
  end
end
LostMetrics("loot", "lootEpicsLost", "lootRollsLost", "lootBeatsMost")
LostMetrics("chat", "chatEpicsLost", "chatRollsLost", "chatBeatsMost")

-- Need and Greed open to groups of ten: "Rolled 1-10: won 1 of 4".
ns.METRIC_BY_ID.lootRollNeed.details = function(_, charKey)
  return ns.LootRollRows(ns.GetLootRolls(charKey), "need")
end
ns.METRIC_BY_ID.lootRollGreed.details = function(_, charKey)
  return ns.LootRollRows(ns.GetLootRolls(charKey), "greed")
end

local function Average(sum, n)
  return string.format("%.1f", sum / n)
end

-- Results opens to every number of 1-100 and how often it came up.
ns.METRIC_BY_ID.rollResults.details = function(rolls)
  local range = Lucky(rolls) or {}
  local rows = {}
  for number = 1, 100 do
    rows[number] = { label = tostring(number), value = ns.FormatNumber(range[number] or 0) }
  end
  return rows
end

-- Other ranges opens to one row per range: rolls, and the rest in its tooltip.
ns.METRIC_BY_ID.rollRanges.details = function(rolls)
  local rows = {}
  for _, r in ipairs(ns.OtherRanges(rolls)) do
    local s = r.summary
    local label = r.low == 1 and ("/roll " .. r.high) or ("/roll " .. r.low .. "-" .. r.high)
    rows[#rows + 1] = {
      label = label,
      value = ns.FormatNumber(s.n) .. (s.n == 1 and " roll" or " rolls"),
      tooltip = {
        { "Average", Average(s.sum, s.n) },
        { "Highest", ns.FormatNumber(s.high) },
        { "Lowest", ns.FormatNumber(s.low) },
        { "Rolled " .. ns.FormatNumber(r.high) .. " (the top)", ns.FormatNumber(s.top) },
        { "Rolled " .. ns.FormatNumber(r.low) .. " (the bottom)", ns.FormatNumber(s.bottom) },
      },
    }
  end
  return rows
end

-- Last deaths: the count of the saved deaths (at most 20), opening to one row each, newest first.
-- The compared player has none (Collect returns nothing for it).
ns.METRIC_BY_ID.deathLog.compute = function(_, charKey)
  local n = #ns.GetDeathLog(charKey)
  return n > 0 and n or nil
end
ns.METRIC_BY_ID.deathLog.details = function(_, charKey)
  local rows = {}
  for i, death in ipairs(ns.GetDeathLog(charKey)) do
    rows[i] = { label = ns.DescribeDeath(death, charKey == nil), value = ns.FormatDate(death.time) }
  end
  return rows
end

-- Time per level: the average, opening to one row per level (Timers.lua).
ns.METRIC_BY_ID.timePerLevel.noZero = true
ns.METRIC_BY_ID.timePerLevel.compute = function(_, charKey)
  return ns.AverageLevelTime(charKey)
end
ns.METRIC_BY_ID.timePerLevel.details = function(_, charKey)
  return ns.LevelTimeRows(charKey)
end

-- True in an English game client (enUS, enGB). Unknown (no GetLocale) counts as English.
function ns.IsEnglishClient()
  local locale = GetLocale and GetLocale()
  return locale == nil or locale:sub(1, 2) == "en"
end
ns.METRIC_BY_ID.levelUps.gameSource = "the character's level" -- Database.lua: ns.SetLevel

-- True if the addon can use the value (not nil, not secret). issecretvalue only exists in
-- clients with secret values; elsewhere every value is readable.
function ns.IsReadable(v)
  return v ~= nil and not (issecretvalue and issecretvalue(v))
end

-- Changing this character's stats. All do nothing before PLAYER_LOGIN (no ns.char yet).

function ns.Add(id, n)
  local char = ns.char
  if char then
    local stats = char.stats
    stats[id] = (stats[id] or 0) + (n or 1)
  end
end

function ns.SetMax(id, v)
  local char = ns.char
  if char then
    local stats = char.stats
    if v > (stats[id] or 0) then
      stats[id] = v
    end
  end
end

function ns.AddKeyed(id, name, n)
  local char = ns.char
  if char then
    local t = char.stats[id]
    if not t then
      t = {}
      char.stats[id] = t
    end
    t[name] = (t[name] or 0) + (n or 1)
  end
end

-- Reading stats, for the window.

-- A character's value for a metric: the game's lifetime number where it has one, otherwise
-- what Countless counted. The second value is true if it came from the game.
local function CharValue(char, metric, ownOnly)
  local v
  if not ownOnly and type(char.game) == "table" then
    if metric.wow then
      v = char.game.wow and char.game.wow[metric.wow]
    else
      v = char.game[metric.id]
    end
  end
  if v ~= nil then
    return v, true
  end
  if metric.gameOnly then
    return nil, false
  end
  return char.stats and char.stats[metric.id], false
end

-- A character by key: one of CountlessDB.chars, or the compared player (ns.COMPARED_KEY: a
-- session-only entry that has only game statistics, see GameStats.lua).
function ns.LookupChar(key)
  if key == ns.COMPARED_KEY then
    return ns.compared and ns.compared.char
  end
  return CountlessDB.chars[key]
end

-- The name saved with a named statistic's value, or nil.
local function GameName(char, metric)
  local names = (metric.named or metric.wow) and type(char.game) == "table" and char.game.names
  return names and names[metric.id] or nil
end

local function Collect(charKey, id, ownOnly)
  local metric = ns.METRIC_BY_ID[id]
  if metric.compute then
    if charKey and not CountlessDB.chars[charKey] then
      return nil
    end
    if metric.holds then
      local v, holder, any = metric.compute(ns.GetRolls(charKey), charKey)
      return v, holder, any or false
    end
    return metric.compute(ns.GetRolls(charKey), charKey), nil, false
  end
  if charKey then
    local char = ns.LookupChar(charKey)
    if not char then
      return nil
    end
    local v, fromGame = CharValue(char, metric, ownOnly)
    return v, nil, fromGame, fromGame and GameName(char, metric) or nil
  end
  local total, holder, anyGame, gameName
  local only, onlyName, characters = nil, nil, 0 -- for "none": what a single character has
  for _, char in pairs(CountlessDB.chars) do
    local v, fromGame = CharValue(char, metric, ownOnly)
    characters = characters + 1
    if v ~= nil then
      anyGame = anyGame or fromGame
      if metric.kind == "none" then
        only, onlyName = v, GameName(char, metric)
      elseif metric.kind == "sum" then
        total = (total or 0) + v
      elseif metric.kind == "max" then
        if total == nil or v > total then
          total, holder = v, char.name
          gameName = fromGame and GameName(char, metric) or nil
        end
      else -- keyed: a new table, built only when shown
        total = total or {}
        for name, count in pairs(v) do
          total[name] = (total[name] or 0) + count
        end
      end
    end
  end
  if characters == 1 then
    total, gameName = total or only, gameName or onlyName
  end
  return total, holder, anyGame or false, gameName
end

-- charKey = a key of CountlessDB.chars, or nil for all characters together.
-- Returns the value (number, or a { [name] = count } table for "keyed"; nil if never counted),
-- for a "max" metric over all characters the name of the character holding the record, and
-- true if (some of) it came from the game's statistics, and for a named statistic its name.
function ns.GetStat(charKey, id)
  return Collect(charKey, id, false)
end

-- Only what Countless counted itself, ignoring the game's statistics. Same returns.
function ns.GetOwnStat(charKey, id)
  return Collect(charKey, id, true)
end

-- When counting a metric started (a time() value), for the window's "counted since".
-- charKey = a key of CountlessDB.chars, or nil for all characters: then the earliest start,
-- and as a second value the latest (later than the first if some characters started later).
-- nil if no character has started counting it.
function ns.GetSince(charKey, id)
  id = ns.METRIC_BY_ID[id] and ns.METRIC_BY_ID[id].countedAs or id
  if charKey then
    local char = ns.LookupChar(charKey)
    return char and char.since and char.since[id]
  end
  local earliest, latest
  for _, char in pairs(CountlessDB.chars) do
    local t = char.since and char.since[id]
    if t then
      if earliest == nil or t < earliest then
        earliest = t
      end
      if latest == nil or t > latest then
        latest = t
      end
    end
  end
  return earliest, latest
end

-- Coverage: the share (0 to 1) of /played time a stat has been counted for, from Countless's
-- own time logged in since the stat started (sinceTime) over the /played total. For all
-- characters (charKey nil), summed over the characters that have both. nil if unknown.
-- Also returns the two times in seconds: counted, and played.
function ns.GetCoverage(charKey, id)
  id = ns.METRIC_BY_ID[id] and ns.METRIC_BY_ID[id].countedAs or id
  local counted, played = 0, 0
  local function Add(char)
    local start = type(char.sinceTime) == "table" and char.sinceTime[id]
    local total = type(char.game) == "table" and char.game.sessionTime
    if start and type(total) == "number" and total > 0 then
      local own = type(char.stats) == "table" and char.stats.sessionTime or 0
      -- A /played total not yet brought up to date can be behind Countless's own count.
      counted = counted + math.min(total, math.max(0, own - start))
      played = played + total
    end
  end
  if charKey then
    local char = ns.LookupChar(charKey)
    if char then
      Add(char)
    end
  else
    for _, char in pairs(CountlessDB.chars) do
      Add(char)
    end
  end
  if played <= 0 then
    return nil
  end
  return counted / played, counted, played
end

-- Coverage as text: "50%", "<1%" for a little, "100%".
function ns.FormatCoverage(share)
  local percent = math.floor(share * 100 + 0.5)
  if percent == 0 and share > 0 then
    return "<1%"
  end
  return percent .. "%"
end

-- Number of names in a "keyed" value (e.g. how many different zones).
function ns.CountKeys(t)
  local n = 0
  for _ in pairs(t or {}) do
    n = n + 1
  end
  return n
end
