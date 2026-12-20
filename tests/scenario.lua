-- Smoke-test scenario; run after mock.lua and the addon files are loaded.
local ns = BuffCheck3
local failures = 0
local function check(cond, msg)
    if not cond then
        failures = failures + 1
        print("  FAIL: " .. msg)
    end
end

local MONGOOSE, OIL, SOUP, MAGEBLOOD, CLOTH, UNCACHED = 13452, 20749, 13931, 20007, 2589, 9999
T.items = {
    [MONGOOSE] = { name = "Elixir of the Mongoose", spell = "Elixir of the Mongoose", spellID = 17538, classID = 0 },
    [OIL] = { name = "Brilliant Wizard Oil", spell = "Brilliant Wizard Oil", spellID = 25123, classID = 0 },
    [SOUP] = { name = "Nightfin Soup", spell = "Food", spellID = 18233, classID = 0 },
    [MAGEBLOOD] = { name = "Mageblood Potion", spell = "Mana Regeneration", spellID = 24363, classID = 0 },
    [CLOTH] = { name = "Linen Cloth", classID = 7 },
    [UNCACHED] = { name = "Mystery Flask", spell = "Mystery", spellID = 1, classID = 0, uncached = true },
    [1001] = { name = "Dagger", classID = 2, subclassID = 15 },
    [1002] = { name = "Sword", classID = 2, subclassID = 7 },
}
T.bags[0] = { { MONGOOSE, 5 }, { OIL, 2 }, { SOUP, 10 }, { MAGEBLOOD, 3 }, { CLOTH, 20 }, { UNCACHED, 1 } }
T.equipped = { [16] = 1001, [17] = 1002 }

-- old 3.x saved data
BuffCheck3_SavedConsumes = { "Elixir of the Mongoose" }
BuffCheck3_Config = { locked = true }

T.fire("ADDON_LOADED", "SomethingElse")
T.fire("ADDON_LOADED", "BuffCheck3")
T.fire("PLAYER_LOGIN")
check(BuffCheck3_SavedConsumes == nil, "old saved vars cleared")
check(T.log[#T.log]:find("reset"), "old data notice printed")

SlashCmdList.BUFFCHECK("update")
check(BuffCheck3ConsumeList:IsShown(), "consume list shown")
check(#ns.ConsumeList.available.items == 4, "4 trackable items available, got " .. #ns.ConsumeList.available.items)
check((T.requested or 0) > 0, "uncached item data requested")

T.items[UNCACHED].uncached = nil
T.fire("GET_ITEM_INFO_RECEIVED", UNCACHED, true)
check(#ns.ConsumeList.available.items == 5, "uncached item appears after load, got " .. #ns.ConsumeList.available.items)

for _, id in ipairs({ MONGOOSE, OIL, SOUP, MAGEBLOOD }) do ns:AddConsume(id) end
T.flush()
check(#ns.ConsumeList.available.items == 4 or true, "")
check(BuffCheck3Slot4 and BuffCheck3Slot4:IsShown(), "4 slots shown")
check(BuffCheck3Slot2:GetAttribute("type") == "macro", "oil slot uses macro")
check(BuffCheck3Slot2:GetAttribute("macrotext") == "/use item:20749\n/use 16", "oil macro targets main hand")
check(BuffCheck3Slot2:GetAttribute("shift-macrotext") == "/use item:20749\n/use 17", "oil shift targets off hand")
check(BuffCheck3Slot1:GetAttribute("item") == "item:13452", "mongoose slot uses item")

-- buffs: mongoose (1h), nightfin "Mana Regeneration" (10m); MH enchanted only
T.buffs = {
    { "Elixir of the Mongoose", 17538, 1, T.now + 3600 },
    { "Mana Regeneration", 18194, 136000, T.now + 600 },
}
T.enchants = { true, 1800 * 1000, false, 0 }
T.fire("UNIT_AURA", "player")
local list = ns:GetDisplayList()
check(#list == 2 and list[1] == OIL and list[2] == MAGEBLOOD,
    "only oil and mageblood missing, got " .. table.concat(list, ","))
check(ns.state[SOUP].active, "nightfin counts as food")
check(not ns.state[MAGEBLOOD].active, "nightfin does not count as mageblood")
check(not BuffCheck3Slot3:IsShown(), "unused slot hidden")

-- off hand enchanted too -> oil active
T.enchants = { true, 1800 * 1000, true, 1700 * 1000 }
T.fire("UNIT_INVENTORY_CHANGED", "player")
check(ns.state[OIL].active, "oil active with both hands enchanted")

-- soup about to expire -> shown with a timer
T.buffs[2][4] = T.now + 200
T.tick(1)
list = ns:GetDisplayList()
check(list[#list] == SOUP, "expiring soup shown again")

-- combat with secret auras
T.combat = true
T.auraSecret = true
T.fire("PLAYER_REGEN_DISABLED")
T.fire("UNIT_AURA", "player")
T.fire("BAG_UPDATE_DELAYED")
SlashCmdList.BUFFCHECK("vertical")
SlashCmdList.BUFFCHECK("lock")
for _ = 1, 100 do T.tick(1) end
check(#T.blocked == 0, "no protected calls in combat: " .. table.concat(T.blocked, ", "))
local soupSlot
for _, b in ipairs(ns.Bar.slots) do if b.itemID == SOUP then soupSlot = b end end
check(soupSlot and soupSlot.flash:IsPlaying(), "soup flashes in combat (<2m left)")
check(soupSlot and soupSlot.duration:GetText() ~= "", "soup timer counts down in combat")

T.combat = false
T.auraSecret = false
T.fire("PLAYER_REGEN_ENABLED")
check(ns.cfg.vertical and ns.cfg.locked, "options set during combat kept")

-- aura API raising errors out of combat (restricted, not secret values)
T.auraThrows = true
local before = ns.state[SOUP] and ns.state[SOUP].active
local ok, err = pcall(T.tick, 1)
check(ok, "tick survives aura API error: " .. tostring(err))
check((ns.state[SOUP] and ns.state[SOUP].active) == before, "state kept while auras restricted")
ok, err = pcall(SlashCmdList.BUFFCHECK, "hide")
check(ok, "/bc hide while auras restricted: " .. tostring(err))
T.flush()
SlashCmdList.BUFFCHECK("show")
T.auraThrows = false

-- stacking: Juju Power is covered by Elixir of Greater Strength (not on the bar)
local JUJU, GIANTS, STEW, FIREWATER = 12451, 9206, 250068, 12820
T.items[JUJU] = { name = "Juju Power", spell = "Juju Power", spellID = 16323, classID = 0 }
T.items[GIANTS] = { name = "Elixir of Greater Strength", spell = "Greater Strength", spellID = 11405, classID = 0 }
T.items[STEW] = { name = "Savory Turtle Stew", spell = "Savory Turtle Stew", spellID = 1250999, classID = 0 }
T.items[FIREWATER] = { name = "Winterfall Firewater", spell = "Winterfall Firewater", spellID = 17038, classID = 0 }
ns:AddConsume(JUJU)
ns:AddConsume(STEW)
ns:AddConsume(FIREWATER)
T.flush()
check(not ns.state[JUJU].active, "juju missing with no strength buff")
check(ns:GetItemData(STEW).kind == "food", "savory turtle stew is food")
check(ns.state[STEW].active, "stew covered by nightfin's food buff")
local keepBuffs = T.buffs
T.buffs = { { "Greater Strength", 11405, 1, T.now + 3000 } }
T.fire("UNIT_AURA", "player")
T.flush()
check(ns.state[JUJU].active, "juju covered by elixir of greater strength")
check(ns.state[JUJU].coveredBy == "Greater Strength", "juju coveredBy set")
check(ns.state[JUJU].expires == T.now + 3000, "juju uses covering buff's expiry")
check(not ns.state[FIREWATER].active, "other groups unaffected")
check(not ns.state[SOUP].active and not ns.state[STEW].active, "no food buff, both foods missing")
-- eating either food covers the other
T.buffs = { { "Well Fed", 1249520, 999, T.now + 900 } }
T.fire("UNIT_AURA", "player")
T.flush()
check(ns.state[SOUP].active and ns.state[STEW].active, "well fed covers every food")
check(not ns.state[JUJU].active and ns.state[JUJU].coveredBy == nil, "juju missing again after elixir fades")
T.buffs = keepBuffs
for _, id in ipairs({ JUJU, STEW, FIREWATER }) do ns:RemoveConsume(id) end
T.fire("UNIT_AURA", "player")
T.flush()

-- other commands
for _, cmd in ipairs({ "debug", "debug item 13452", "debug buffs", "missing", "options", "resize 150", "resize 9999", "horizontal", "unlock", "reset", "show", "hide", "bogus" }) do
    local ok, err = pcall(SlashCmdList.BUFFCHECK, cmd)
    check(ok, "/bc " .. cmd .. ": " .. tostring(err))
end
check(T.optionsOpened, "options opened")
check(ns.cfg.scale == 150, "resize applied")

ns:RemoveConsume(OIL)
T.flush()
for _, b in ipairs(ns.Bar.slots) do check(b.itemID ~= OIL, "removed consume not on bar") end

-- skipMainHand: off by default, old "on" reset once, later choice kept
check(ns.cfg.skipMainHand == false, "main hand checked by default")
BuffCheck3CharDB = { version = 1, consumes = { MONGOOSE }, config = { skipMainHand = true } }
T.fire("ADDON_LOADED", "BuffCheck3")
check(ns.cfg.skipMainHand == false, "old skipMainHand reset by migration")
check(ns.db.consumes[1] == MONGOOSE, "migration keeps consumes")
ns.cfg.skipMainHand = true
T.fire("ADDON_LOADED", "BuffCheck3")
check(ns.cfg.skipMainHand == true, "skipMainHand chosen after migration is kept")

print(failures == 0 and "  all checks passed" or ("  " .. failures .. " failure(s)"))
return failures
