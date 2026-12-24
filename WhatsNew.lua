-- Generated from CHANGELOG.md by tools/release-notes.cjs --write.
local addon, ns = ...
local notes = {
    {"version", "1.2.0"},
    {"heading", "New"},
    {"item", "The indicator flashes and plays a short chime when your target comes into range. Both start on. You can switch either off in your profile."},
    {"item", "Use Play sound in Reach settings to preview the chime without a target."},
    {"item", "Open What's New in settings to read recent changes in game."},
    {"version", "1.1.1"},
    {"item", "Hover over Daylight Reach to check your current attack or see when your form has no available attack."},
}
function ns.ShowWhatsNew()
    LibStub("StewardProfiles-1.0"):ShowNews(addon, "Daylight Reach", notes)
end
