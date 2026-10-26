std = "lua51"
max_line_length = false
self = false -- module methods use ns:Method() style
exclude_files = { "libs/", "tests/", ".release/" }

-- globals BuffCheck3 defines
globals = {
    "BuffCheck3",
    "BuffCheck3CharDB",
    "BuffCheck3_SavedConsumes",
    "BuffCheck3_Config",
    "BuffCheck3_Textures",
    "BINDING_HEADER_BUFFCHECK3",
    "SLASH_BUFFCHECK1",
    "SLASH_BUFFCHECK2",
    "SlashCmdList",
}

-- WoW API used (directly or via feature detection in Compat.lua)
read_globals = {
    "BackdropTemplateMixin", "C_Container", "C_Item", "C_Spell", "C_Timer", "C_UnitAuras",
    "CreateFrame", "DEFAULT_CHAT_FRAME", "GameTooltip", "GetBindingKey", "GetBuildInfo",
    "GetCVarBool", "GetInventoryItemID", "GetSpellInfo", "GetTime", "GetWeaponEnchantInfo",
    "InCombatLockdown", "INVSLOT_MAINHAND", "INVSLOT_OFFHAND", "IsInInstance", "IsShiftKeyDown",
    "LibStub", "NUM_BAG_SLOTS", "NUM_TOTAL_EQUIPPED_BAG_SLOTS", "Settings", "tinsert", "UIParent",
    "UISpecialFrames", "UnitBuff", "UnitClass", "UnitFactionGroup", "WOW_PROJECT_CAMELOT",
    "WOW_PROJECT_ID", "issecretvalue",
    "InterfaceOptions_AddCategory", "InterfaceOptionsFrame_OpenToCategory",
}
