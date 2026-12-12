-- Run from the workspace root. Pass an installed DaylightReach folder to test that copy.
local folder = arg and arg[1] or "work/daylight-reach/DaylightReach"
local loadCore = assert(loadfile(folder .. "/Core.lua"))
local loadPresets = assert(loadfile(folder .. "/Presets.lua"))
local checks = 0
local function eq(actual, expected, why)
    checks = checks + 1
    assert(actual == expected, ("%s: expected %s, got %s"):format(why, tostring(expected), tostring(actual)))
end

local frames, broker, menu, message = {}
local previews, settings, refreshes = 0, 0, 0
DaylightUI = { API = { major = 1, minor = 22 } }
function DaylightUI.API.Menu(owner, keys, labels, selected, pick, _, opts)
    menu = { owner = owner, keys = keys, labels = labels, selected = selected, pick = pick, opts = opts }
end
UIParent = {}
DEFAULT_CHAT_FRAME = { AddMessage = function(_, text) message = text end }
function CreateFrame()
    local frame = { events = {} }
    function frame:RegisterEvent(event) self.events[event] = true end
    function frame:SetScript(script, callback) self[script] = callback end
    frames[#frames + 1] = frame
    return frame
end
local function fire(event)
    for _, frame in ipairs(frames) do
        if frame.events[event] then frame:OnEvent(event) end
    end
end
function LibStub()
    return { NewDataObject = function(_, name, object)
        eq(name, "Daylight Reach", "broker registration")
        broker = object
        return object
    end }
end

Enum = { SpellBookSpellBank = { Player = 5 }, SpellBookItemType = { Spell = 1 } }
local function spell(id, name, kind, passive)
    return { spellID = id, name = name, itemType = kind or 1, isPassive = passive }
end
local slots = {
    spell(116, "Frostbolt"), spell(205, "Frostbolt"), spell(133, "Fireball"),
    spell(1459, "Arcane Intellect"), spell(1449, "Arcane Explosion"),
    spell(13000, "Passive", 1, true), spell(13001, "Flyout", 2), spell(13002, "Hidden"),
}
local names = { [5019] = "Shoot" }
for _, row in ipairs(slots) do names[row.spellID] = row.name end
C_Spell = {
    IsSpellHarmful = function(id) return id ~= 1459 end,
    SpellHasRange = function(id) return id ~= 1449 end,
    GetSpellName = function(id) return names[id] end,
}
C_SpellBook = {
    GetNumSpellBookSkillLines = function() return 2 end,
    GetSpellBookSkillLineInfo = function(line)
        if line == 1 then return { itemIndexOffset = 0, numSpellBookItems = 7 } end
        return { shouldHide = true, itemIndexOffset = 7, numSpellBookItems = 1 }
    end,
    GetSpellBookItemInfo = function(slot, bank)
        assert(bank == Enum.SpellBookSpellBank.Player)
        return slots[slot]
    end,
}
local form
local ns = {
    SelectionForm = function() return form end,
    ResolveSpell = function(id)
        if id == "auto" then id = 5019 end
        if id == 116 then id = 205 end
        if names[id] then return id, names[id], 20000 + id end
    end,
    Refresh = function() refreshes = refreshes + 1 end,
    OpenSettings = function() settings = settings + 1 end,
    TogglePreview = function() previews = previews + 1 end,
}
local function newCore()
    frames, SlashCmdList = {}, {}
    for i = 1, 3 do _G["SLASH_DAYLIGHTREACH" .. i] = nil end
    loadCore("DaylightReach", ns)
    eq(SlashCmdList.DAYLIGHTREACH, nil, "registration waits for login")
    fire("PLAYER_LOGIN")
    return SlashCmdList.DAYLIGHTREACH
end

local dispatch = newCore()
eq(SLASH_DAYLIGHTREACH1, "/daylightreach", "long command")
eq(SLASH_DAYLIGHTREACH2, "/reach", "readable alias")
eq(SLASH_DAYLIGHTREACH3, "/rch", "short alias")
eq(broker.text, "Shoot", "resolved automatic attack in broker")
local owner = {}
broker.OnClick(owner, "LeftButton")
eq(settings, 1, "left-click opens settings")
broker.OnClick(owner, "RightButton")
eq(menu.owner, owner, "right-click opens spell menu on broker")
eq(menu.opts.atCursor, true, "right-click opens at cursor")
eq(table.concat(menu.keys, ","), "auto,133,205,5019", "automatic, sorted learned attacks, best rank and usable wand")
eq(menu.labels.auto, "Automatic (Shoot)", "automatic choice names its attack")
eq(menu.labels[205], "Frostbolt", "numeric menu keys have readable labels")
eq(menu.selected, "auto", "new character defaults to auto")
menu.pick(205)
eq(ns.GetSelection(), 205, "native menu callback saves selected key")
eq(broker.text, "Frostbolt", "menu selection refreshes broker")
eq(refreshes, 1, "menu selection refreshes indicator")
local firstCharacter = DaylightReachCharDB
DaylightReachCharDB = nil
eq(ns.GetSelection(), "auto", "other character defaults independently")
dispatch(" FIREball ")
eq(ns.GetSelection(), 133, "slash selects learned attack by name for second character")
DaylightReachCharDB = firstCharacter
eq(ns.GetSelection(), 205, "first character's choice persists")
firstCharacter.spell = 116
dispatch("")
eq(menu.selected, 205, "newly learned rank remains highlighted for old saved choice")
eq(menu.owner, UIParent, "slash menu gets a valid owner")
dispatch("133")
eq(ns.GetSelection(), 133, "select learned attack by ID")
dispatch("1459")
eq(ns.GetSelection(), 133, "invalid or untargeted selection preserves saved choice")
eq(type(message), "string", "invalid input produces feedback")
dispatch("settings")
dispatch("Preview")
eq(settings, 2, "settings subcommand")
eq(previews, 1, "preview subcommand")
dispatch("auto")
eq(ns.GetSelection(), "auto", "automatic subcommand")
dispatch("133")
form=1; fire("UPDATE_SHAPESHIFT_FORM")
eq(broker.text,"Shoot","shifting refreshes the broker immediately with the automatic choice")
eq(ns.GetSelection(),"auto","caster override does not leak into Cat")
dispatch("205")
eq(ns.GetSelection(),205,"Cat override saved")
form=5; eq(ns.GetSelection(),"auto","Bear remains automatic")
form=nil; eq(ns.GetSelection(),133,"caster choice restored")
form=1; eq(ns.GetSelection(),205,"Cat choice restored")
form=nil

-- Exercise each kind of collision separately from unclaimed aliases.
local original = function() end
SLASH_OTHER1, EMOTE12_CMD1 = "/rCh", "/REACH"
hash_ChatTypeInfoList = { ["/DAYLIGHTREACH"] = original }
eq(newCore(), nil, "all three claimed commands leave our handler unregistered")
eq(SLASH_DAYLIGHTREACH1, nil, "occupied names do not alias the new handler")
eq(SLASH_OTHER1, "/rCh", "registered third-party slash retained")
eq(EMOTE12_CMD1, "/REACH", "native emote retained")
eq(hash_ChatTypeInfoList["/DAYLIGHTREACH"], original, "chat handler retained")
SLASH_OTHER1, EMOTE12_CMD1, hash_ChatTypeInfoList = nil, nil, nil
hash_SlashCmdList, hash_EmoteTokenList = { ["/REACH"] = original }, { ["/RCH"] = original }
eq(type(newCore()), "function", "unclaimed original remains active when aliases collide")
eq(SLASH_DAYLIGHTREACH1, "/daylightreach", "register only remaining name")
eq(SLASH_DAYLIGHTREACH2, nil, "colliding cached alias skipped")

local sets = {
    ["Play - Shared"] = { addons = { DaylightUI = true } },
    ["Play - Opted out"] = { addons = { DaylightUI = true, DaylightReach = false } },
    ["Play - Already on"] = { addons = { DaylightUI = true, DaylightReach = true } },
    ["Play - Forge"] = { addons = { DaylightUI = false } },
    ["Parts - Daylight"] = { addons = { DaylightUI = true } },
}
frames = {}
loadPresets()
fire("PLAYER_ENTERING_WORLD")
eq(DaylightReachDB, nil, "SAM absent leaves preset state alone")
SimpleAddonManager = { GetDb = function() return { sets = sets } end }
fire("PLAYER_ENTERING_WORLD")
eq(sets["Play - Shared"].addons.DaylightReach, true, "full Daylight preset inherits indicator")
eq(sets["Play - Opted out"].addons.DaylightReach, false, "existing explicit disable respected")
eq(DaylightReachDB.presets["Play - Opted out"].before, false, "explicit false recorded")
eq(DaylightReachDB.presets["Play - Already on"].before, true, "existing enable recorded")
eq(sets["Play - Forge"].addons.DaylightReach, nil, "other layout preserved")
eq(sets["Parts - Daylight"].addons.DaylightReach, nil, "parts preset preserved")
sets["Play - Shared"].addons.DaylightReach = nil
sets["Play - New alt"] = { addons = { DaylightUI = true } }
fire("PLAYER_ENTERING_WORLD")
eq(sets["Play - Shared"].addons.DaylightReach, nil, "later manual removal survives subsequent load")
eq(sets["Play - New alt"].addons.DaylightReach, true, "later eligible preset inherits indicator")
print(("%d Daylight Reach control and preset checks passed."):format(checks))
