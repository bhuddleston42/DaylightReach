local _, ns = ...
local API = DaylightUI.API
if not API or API.major ~= 1 or (API.minor or 0) < 22 then return end
local fallbackIcon = "Interface\\Icons\\Ability_Marksmanship"
local broker

function ns.GetSelection()
    local form = ns.SelectionForm()
    if form then
        local choices = DaylightReachCharDB and DaylightReachCharDB.forms
        return choices and choices[form] or "auto"
    end
    return DaylightReachCharDB and DaylightReachCharDB.spell or "auto"
end

local function selectedInfo()
    local choice = ns.GetSelection()
    local _, name, icon = ns.ResolveSpell(choice)
    if not name and type(choice) == "number" then name = C_Spell.GetSpellName(choice) end
    return name, icon
end

local function updateBroker()
    local name, icon = selectedInfo()
    broker.text = name or "Reach"
    broker.icon = icon or fallbackIcon
end

ns.RefreshProfileBroker=updateBroker
local function selectSpell(choice)
    DaylightReachCharDB = DaylightReachCharDB or {}
    local form = ns.SelectionForm()
    if form == "unknown" then return end
    if form then
        DaylightReachCharDB.forms = DaylightReachCharDB.forms or {}
        DaylightReachCharDB.forms[form] = choice
    else
        DaylightReachCharDB.spell = choice
    end
    ns.Refresh()
    updateBroker()
end

-- Rebuild on opening the menu so new spells, ranks and weapon changes are available.
local function targetedAttack(id, slot, bank)
    local harmful
    if C_Spell.IsSpellHarmful then
        harmful = C_Spell.IsSpellHarmful(id)
    elseif C_SpellBook.IsSpellBookItemHarmful then
        harmful = C_SpellBook.IsSpellBookItemHarmful(slot, bank)
    end
    return harmful and C_Spell.SpellHasRange(id)
end

local function spellChoices()
    local book = C_SpellBook
    local bank = Enum.SpellBookSpellBank.Player
    local byName = {}
    for line = 1, book.GetNumSpellBookSkillLines() or 0 do
        local section = book.GetSpellBookSkillLineInfo(line)
        if section and not section.shouldHide then
            for slot = section.itemIndexOffset + 1, section.itemIndexOffset + section.numSpellBookItems do
                local item = book.GetSpellBookItemInfo(slot, bank)
                if item and item.itemType == Enum.SpellBookItemType.Spell and not item.isPassive then
                    local id, name = item.spellID, item.name
                    local weapon = id == 5019 or id == 75 or id == 6603
                    if id and name and (weapon or targetedAttack(id, slot, bank)) then
                        -- Spellbook ranks run low to high (some clients omit the rank text).
                        byName[name] = id
                    end
                end
            end
        end
    end
    -- Some class books omit the baseline weapon action, even while it is usable.
    for _, id in ipairs({ 5019, 75, 6603 }) do
        local known, name = ns.ResolveSpell(id)
        if known and name and not byName[name] then byName[name] = known end
    end
    local names = {}
    for name in pairs(byName) do names[#names + 1] = name end
    table.sort(names)
    return names, byName
end

function ns.OpenMenu(anchor)
    local names, byName = spellChoices()
    local keys, labels = { "auto" }, {}
    local _, auto = ns.ResolveSpell("auto")
    labels.auto = auto and ("Automatic (" .. auto .. ")") or "Automatic"
    local selected = ns.GetSelection()
    local selectedName = selected ~= "auto" and selectedInfo()
    for _, name in ipairs(names) do
        local id = byName[name]
        keys[#keys + 1], labels[id] = id, name
        if name == selectedName then selected = id end
    end
    API.Menu(anchor or UIParent, keys, labels, selected, selectSpell, 225, { atCursor = true })
end

local function message(text)
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cff70cfffDaylight Reach|r  " .. text) end
end

local function command(input)
    local value = (input or ""):match("^%s*(.-)%s*$")
    local lower = value:lower()
    if lower == "" then ns.OpenMenu()
    elseif lower == "settings" then ns.OpenSettings()
    elseif lower == "preview" then ns.TogglePreview()
    elseif lower == "auto" then selectSpell("auto")
    else
        local names, byName = spellChoices()
        local wantedID = tonumber(value)
        for _, name in ipairs(names) do
            if name:lower() == lower or wantedID == byName[name] then
                selectSpell(byName[name])
                return
            end
        end
        message("Choose a learned attack from the spell menu.")
        ns.OpenMenu()
    end
end

local function claimed(alias)
    for _, key in ipairs({ "hash_SlashCmdList", "hash_EmoteTokenList", "hash_ChatTypeInfoList" }) do
        local cache = _G[key]
        if type(cache) == "table" and cache[alias:upper()] ~= nil then return true end
    end
    for key, value in pairs(_G) do
        if type(key) == "string" and (key:match("^SLASH_") or key:match("^EMOTE%d+_CMD%d+$"))
            and type(value) == "string" and not (issecretvalue and issecretvalue(value))
            and value:lower() == alias then return true end
    end
    return false
end

local function registerCommands()
    local count = 0
    for _, alias in ipairs({ "/daylightreach", "/reach", "/rch" }) do
        if not claimed(alias) then
            count = count + 1
            _G["SLASH_DAYLIGHTREACH" .. count] = alias
        end
    end
    if count > 0 then SlashCmdList.DAYLIGHTREACH = command end
end

broker = LibStub("LibDataBroker-1.1"):NewDataObject("Daylight Reach", {
    type = "data source", label = "Daylight Reach", text = "Reach", icon = fallbackIcon,
    OnClick = function(owner, button)
        if button == "RightButton" then ns.OpenMenu(owner) else ns.OpenSettings() end
    end,
    OnTooltipShow = function(tip)
        local name = selectedInfo()
        if not tip.NumLines or tip:NumLines()==0 then tip:AddLine("Daylight Reach") end
        if name then tip:AddLine(name, 1, 1, 1)
        else tip:AddLine("No attack available for this form.",1,.75,.3) end
        tip:AddLine("Left-click for settings. Right-click to choose an attack.", 0.8, 0.85, 0.9)
    end,
})

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
events:RegisterEvent("SPELLS_CHANGED")
events:RegisterEvent("UPDATE_SHAPESHIFT_FORM")
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then registerCommands() end
    updateBroker()
end)
