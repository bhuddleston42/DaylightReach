-- Include Reach once in each full Daylight play preset. Later manual edits win.
local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:SetScript("OnEvent", function()
    local sam = SimpleAddonManager
    local db = sam and sam.GetDb and sam:GetDb()
    if not db or not db.sets then return end
    DaylightReachDB = DaylightReachDB or {}
    DaylightReachDB.presets = DaylightReachDB.presets or {}
    for name, preset in pairs(db.sets) do
        local addons = preset.addons
        if name:match("^Play %- ") and addons and addons.DaylightUI and not DaylightReachDB.presets[name] then
            DaylightReachDB.presets[name] = { before = addons.DaylightReach }
            if addons.DaylightReach == nil then addons.DaylightReach = true end
        end
    end
end)
