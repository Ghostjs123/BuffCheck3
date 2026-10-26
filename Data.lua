-- Data.lua
-- Static item/spell tables. Everything is keyed by ID so it works in any
-- locale. Each table has a fallback (localized spell names, English names,
-- item subclass) so an ID missing here only costs accuracy, never errors.
-- Use "/bc debug item <link>" in game to get the IDs for a new entry.

local _, ns = ...

local Data = {}
ns.Data = Data

local function set(list)
    local t = {}
    for _, v in ipairs(list) do t[v] = true end
    return t
end

-- Item classes (Enum.ItemClass)
Data.CLASS_CONSUMABLE = 0
Data.CLASS_WEAPON = 2
Data.CLASS_QUEST = 12

-- Weapon subclasses that accept temporary enchants (Enum.ItemWeaponSubclass)
Data.EnchantableWeaponSubclasses = set({
    0,  -- one-handed axes
    1,  -- two-handed axes
    4,  -- one-handed maces
    5,  -- two-handed maces
    6,  -- polearms
    7,  -- one-handed swords
    8,  -- two-handed swords
    10, -- staves
    13, -- fist weapons
    15, -- daggers
    20, -- fishing poles
})

-- Items applied to a weapon (temporary enchants)
Data.WeaponItems = set({
    -- sharpening stones
    2862, 2863, 2871, 7964, 12404, 18262, 23122,
    -- weightstones
    3239, 3240, 3241, 7965, 12643,
    -- wizard / mana oils
    20744, 20746, 20750, 20749, 20745, 20747, 20748, 23123,
    -- shadow / frost oil
    3824, 3829,
    -- instant poison I-VI
    6947, 6949, 6950, 8926, 8927, 8928,
    -- deadly poison I-V
    2892, 2893, 8984, 8985, 20844,
    -- crippling poison I-II
    3775, 3776,
    -- mind-numbing poison I-III
    5237, 6951, 9186,
    -- wound poison I-IV
    10918, 10920, 10921, 10922,
    -- fishing lures
    6529, 6530, 6532, 6533, 6811, 7307,
    -- spellstones
    5522, 13602, 13603,
    -- firestones
    1254, 13699, 13700, 13701,
})

-- English fallback for weapon items not in the list above (matched
-- against words in the item's use-spell name)
Data.WeaponSpellWordsEnglish = set({
    "Sharpen", "Weight", "Oil", "Spellstone", "Firestone",
})
Data.WeaponSpellFirstWordsEnglish = set({
    "Enhance", "Deadly", "Crippling", "Mind-numbing", "Wound", "Instant",
    "Shiny", "Consecrated", "Aquadynamic", "Nightcrawlers", "Flesh",
})

-- Items without a buff that should still be offered in the consume list
Data.ExtraItems = set({
    12662, -- Demonic Rune
    20520, -- Dark Rune
})

-- The "eating" spell cast by food items. Their names are resolved to the
-- client's locale at runtime; English names are kept as a fallback.
Data.EatingSpellIDs = { 433 }
Data.EatingSpellNamesEnglish = set({ "Food", "Refreshment", "Food & Drink" })

-- The buff left behind after eating ("Well Fed" and friends)
Data.FoodBuffSpellIDs = set({
    19705, 19706, 19708, 19709, 19710, 19711, -- Well Fed
    24799, -- Well Fed (strength)
    25694, 25941, -- Well Fed (mp5)
    18125, -- Blessed Sunfruit
    18141, -- Blessed Sunfruit Juice
    18192, -- Increased Agility
    18194, -- Mana Regeneration (Nightfin Soup)
    18222, -- Health Regeneration
    22730, -- Increased Intellect
    25661, -- Increased Stamina
})
Data.FoodBuffNamesEnglish = set({
    "Well Fed", "Increased Stamina", "Increased Intellect", "Increased Agility",
    "Brain Food", "Blessed Sunfruit", "Blessed Sunfruit Juice",
})
Data.FoodBuffIcon = 136000 -- Interface\Icons\Spell_Misc_Food

-- Items whose buff differs from their use spell, keyed by itemID or by
-- (English) use-spell name. Values are buff names and/or spellIDs.
Data.AltBuffs = {
    ["Cooked Deviate Fish"] = { "Flip Out", "Yaaarrrr" },
    ["Savory Deviate Delight"] = { "Flip Out", "Yaaarrrr" },
}

-- Thresholds (seconds)
Data.WARN_SHOW = 300 -- show an active consume again when this close to expiring
Data.WARN_FLASH = 120 -- flash it when this close

Data.MAX_BINDINGS = 10

Data.DIALOG_BACKDROP = {
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile = true,
    tileSize = 32,
    edgeSize = 32,
    insets = { left = 12, right = 12, top = 12, bottom = 11 },
}
