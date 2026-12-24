local addon, ns = ...
local DUI = _G.DaylightUI
local API = DUI and DUI.API
if not API or API.major ~= 1 then return end

local iconPath = "Interface\\Icons\\Ability_Marksmanship"
local plugin = DUI:RegisterPlugin(addon, {
    needs = { 1, 22 }, short = "Reach", icon = iconPath,
    blurb = "See when your chosen attack is in range and ready.",
})
if not plugin or plugin.off then return end

local me = API.For(addon)
local pill, icon, label, accent, colors, monitor
local enabled, previewUntil, hostPreview
local flash, flashRemaining
local wasOut, flashEnabled, chimeEnabled
local FLASH_DURATION, FLASH_ALPHA = 0.35, 0.38
local inRange = { ready = true, cooldown = true, unusable = true, inRange = true }
local spellID, spellIcon
local lastText, lastColor, lastIcon
local moverKey = "plugin." .. addon .. ".pill"

local labels = {
    out = "Out of range", ready = "Ready", missing = "No attack",
    cooldown = "In range · wait", unusable = "In range · blocked", preview = "Preview",
    moving = "In range · moving",
    inRange = "In range",
}
local colorKeys = {
    ready = "GOOD", inRange = "GOOD", out = "BAD", cooldown = "WARN", unusable = "WARN",
    missing = "LABEL", preview = "TEXT",
}

local function hideFlash()
    if flashRemaining then
        flashRemaining = nil
        flash:Hide()
    end
end

local function playRangeSound()
    if PlaySoundFile then
        PlaySoundFile("Interface\\AddOns\\DaylightReach\\InRange.ogg", "SFX")
    end
end

-- Readiness can change many times while the target stays in range.
local function updateRange(state)
    local entered = wasOut and inRange[state]
    wasOut = state == "out"
    if not flashEnabled or not inRange[state] then
        hideFlash()
    elseif entered then
        flashRemaining = FLASH_DURATION
        flash:SetAlpha(FLASH_ALPHA)
        flash:Show()
    end
    if entered and chimeEnabled then playRangeSound() end
end

local function paint()
    if not pill then return end
    local now = GetTime()
    if previewUntil and now >= previewUntil then previewUntil = nil end
    local preview = previewUntil ~= nil or hostPreview == true
    if not enabled and not preview then updateRange(nil); pill:Hide(); monitor:Hide(); return end
    local state, seconds, reason = ns.ReadStatus(spellID, now)
    updateRange(not preview and state)
    -- While range is unreadable, keep checking even though the pill is hidden.
    -- A target can become measurable as the player moves without raising an event.
    monitor:SetShown(preview or state ~= "idle")
    if state == "idle" or state == "unknown" or not enabled then
        if not preview then pill:Hide(); return end
        state = "preview"
    end

    local text = labels[state]
    if state == "unusable" and reason == "moving" then
        text = labels.moving
    elseif state == "cooldown" and seconds and seconds > 0 then
        if seconds < 10 then
            text = ("In range · %.1f s"):format(math.ceil(seconds * 10) / 10)
        else
            text = ("In range · %d s"):format(math.ceil(seconds))
        end
    end
    local color = colors[colorKeys[state] or "LABEL"]
    if color ~= lastColor then
        label:SetTextColor(unpack(color))
        lastColor = color
    end
    if text ~= lastText then label:SetText(text); lastText = text end
    local texture = spellIcon or iconPath
    if lastIcon ~= texture then icon:SetTexture(texture); lastIcon = texture end
    pill:Show()
end

local function canConfigure()
    if InCombatLockdown() or DUI:Get(addon, "clickToConfigure") == false or API.IsUnlocked() then return false end
    local movers = DUI.Movers
    return not (movers and movers.Locked and movers.Locked(moverKey))
end

function ns.Refresh()
    if not pill then return end
    local id, _, texture = ns.ResolveSpell(ns.GetSelection())
    if id ~= spellID then updateRange(nil) end
    spellID, spellIcon = id, texture
    flashEnabled = DUI:Get(addon, "flashOnRange") ~= false
    chimeEnabled = DUI:Get(addon, "chimeOnRange") ~= false
    enabled = DUI:Get(addon, "enabled") ~= false
    hostPreview = me.IsPreviewing("pill")
    pill:EnableMouse(canConfigure())
    paint()
end

function ns.TogglePreview()
    if not pill then return end
    previewUntil = not previewUntil and (GetTime() + 6) or nil
    paint()
end

function ns.OpenSettings()
    local panel = DUI.OptionsPanel
    if panel and panel.ShowSection then panel.ShowSection("plugin:" .. addon) end
end

local function restyle()
    if not pill then return end
    colors = API.Colors()
    -- Measure once per font/theme change. State changes never resize the pill.
    local widest = 0
    for _, sample in pairs(labels) do
        label:SetText(sample)
        widest = math.max(widest, label:GetStringWidth())
    end
    label:SetText("In range · 9999 s")
    widest = math.max(widest, label:GetStringWidth())
    pill:SetSize(math.max(138, math.ceil(widest) + 48), math.max(28, math.ceil(label:GetStringHeight()) + 6))
    lastText, lastColor = nil, nil
    API.PaintAccent(accent, 0.9, "HORIZONTAL")
    API.PaintAccent(flash, 1, "HORIZONTAL")
    paint()
end

local function onEvent(_, event, arg1, arg2)
    if event == "PLAYER_TARGET_CHANGED" or event == "PLAYER_ENTERING_WORLD" then updateRange(nil) end
    if event == "PLAYER_SWING" then
        ns.RecordSwing(arg1, arg2)
    elseif event == "PLAYER_REGEN_DISABLED" then
        pill:EnableMouse(false)
    elseif event == "PLAYER_REGEN_ENABLED" then
        ns.ResetSwing()
        pill:EnableMouse(canConfigure())
    elseif event == "PLAYER_ENTERING_WORLD" or event == "WEAPON_SLOT_CHANGED" or event == "PLAYER_EQUIPMENT_CHANGED" then
        -- Inventory slots 16–18 are main hand, off hand and ranged on Forever.
        if event == "PLAYER_EQUIPMENT_CHANGED" and arg1 ~= 16 and arg1 ~= 17 and arg1 ~= 18 then return end
        ns.ResetSwing()
        ns.Refresh()
        return
    elseif event == "SPELLS_CHANGED" or event == "UPDATE_SHAPESHIFT_FORM" then
        if event == "UPDATE_SHAPESHIFT_FORM" then ns.ResetSwing() end
        ns.Refresh()
        return
    end
    paint()
end

local function create()
    monitor = CreateFrame("Frame")
    pill = API.Chip(UIParent, "")
    pill:SetSize(138, 28)
    pill:SetFrameStrata("MEDIUM")
    pill:SetClampedToScreen(true)
    pill:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    pill:SetScript("OnClick", function(self, button)
        if not canConfigure() then return end
        if button == "LeftButton" then ns.OpenSettings()
        elseif button == "RightButton" then ns.OpenMenu(self) end
    end)
    icon = pill:CreateTexture(nil, "ARTWORK")
    icon:SetSize(16, 16)
    icon:SetPoint("LEFT", 12, 0)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    label = API.Text(pill, "body", "LEFT")
    label:SetPoint("LEFT", icon, "RIGHT", 8, 0)
    label:SetWordWrap(false)
    accent = pill:CreateTexture(nil, "ARTWORK")
    accent:SetPoint("BOTTOMLEFT", pill, "BOTTOMLEFT", 14, 2)
    accent:SetPoint("BOTTOMRIGHT", pill, "BOTTOMRIGHT", -14, 2)
    accent:SetHeight(1)
    -- Keep the icon, status text and Daylight's rounded border visible.
    flash = pill:CreateTexture(nil, "BACKGROUND", nil, 2)
    flash:SetTexture("Interface\\Buttons\\WHITE8X8")
    flash:SetPoint("TOPLEFT", pill, "TOPLEFT", 3, -3)
    flash:SetPoint("BOTTOMRIGHT", pill, "BOTTOMRIGHT", -3, 3)
    flash:Hide()
    restyle()

    -- The mover owns the anchor, including profile changes and future reloads.
    me.RegisterMover(pill, "pill", "Daylight Reach", { "CENTER", UIParent, "CENTER", 0, -115 },
        { page = addon .. ".main", setting = "enabled" })
    me.RegisterTestPart("pill", "Daylight Reach")
    me.On("TestModeChanged", ns.Refresh)
    me.On("UnlockChanged", ns.Refresh)

    local elapsed = 0
    monitor:SetScript("OnUpdate", function(_, dt)
        if flashRemaining then
            flashRemaining = flashRemaining - dt
            if flashRemaining <= 0 then
                hideFlash()
            else
                flash:SetAlpha(FLASH_ALPHA * flashRemaining / FLASH_DURATION)
            end
        end
        elapsed = elapsed + dt
        if elapsed >= 0.10 then elapsed = 0; paint() end
    end)

    monitor:SetScript("OnEvent", onEvent)
    for _, event in ipairs({ "PLAYER_TARGET_CHANGED", "PLAYER_ENTERING_WORLD", "SPELLS_CHANGED",
        "PLAYER_SWING", "WEAPON_SLOT_CHANGED", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
        "UPDATE_SHAPESHIFT_FORM" }) do
        pcall(monitor.RegisterEvent, monitor, event)
    end
    monitor:RegisterUnitEvent("UNIT_FLAGS", "target")
    monitor:RegisterUnitEvent("UNIT_FACTION", "target")
    monitor:RegisterUnitEvent("UNIT_HEALTH", "target")
    ns.Refresh()
end

local function openPicker()
    local focus = GetMouseFoci and GetMouseFoci()
    ns.OpenMenu(focus and focus[1] or UIParent)
end

DUI:RegisterModule(addon, {
    plugin = addon, label = "Daylight Reach", defaults = { enabled = true, flashOnRange = true, chimeOnRange = true, clickToConfigure = true },
    options = { pages = {{
        id = "main", label = "Daylight Reach",
        groups = {{ label = "Attack indicator", items = {
            { type = "button", label = "Daylight Reach", text = "Profiles", func = function() if ns.ShowProfiles then ns.ShowProfiles() end end },
            { type = "button", label = "Release notes", text = "What's New", func = function() if ns.ShowWhatsNew then ns.ShowWhatsNew() end end },
            { type = "toggle", key = "enabled", label = "Show indicator",
              desc = "Show your chosen attack's status while you have a living enemy targeted." },
            { type = "toggle", key = "flashOnRange", label = "Flash on entering range",
              desc = "Briefly highlight the indicator when your target comes into range, even during a cooldown." },
            { type = "toggle", key = "chimeOnRange", label = "Sound on entering range",
              desc = "Play a short chime once when your target comes into range. Uses your sound effects volume." },
            { type = "button", label = "Range chime", text = "Play sound", func = playRangeSound,
              desc = "Hear the chime once without changing your settings." },
            { type = "button", label = "Attack for this character", text = "Choose attack", func = openPicker,
              desc = "For druids, shift into the form you want to configure. Bear and Dire Bear share an attack. Moonkin uses your caster choice." },
            { type = "button", label = "Preview indicator", text = "Preview", func = ns.TogglePreview,
              desc = "Show the indicator for six seconds. Move it in Unlock frames." },
            { type = "toggle", key = "clickToConfigure", label = "Click pill to configure",
              desc = "Out of combat, left-click for settings or right-click to choose an attack. Clicks pass through in combat and while the pill is locked in place." },
        } }},
    }} },
    OnEnable = create,
    OnSettingChanged = ns.Refresh,
    OnStyleChanged = restyle,
})
