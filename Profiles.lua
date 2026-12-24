local addon, ns = ...
local function spell(v)
    return v=="auto" or (type(v)=="number" and v>0 and v<10000000 and v%1==0)
end
local defaults={spell="auto",enabled=true,flashOnRange=true,chimeOnRange=true,clickToConfigure=true}
local rules={spell=spell}
-- Store stable form IDs, never the order of buttons in the stance bar.
for form=1,40 do defaults["form"..form]="auto"; rules["form"..form]=spell end
ns.RegisterProfiles({
    title="Daylight Reach", note="Display settings and attack choices transfer. Choose a profile suitable for this class.",
    defaults=defaults,rules=rules,
    ready=function() return ns.Refresh and DaylightUI:Get(addon,"clickToConfigure")~=nil end,
    read=function()
        local c=DaylightReachCharDB or {}
        local v={spell=c.spell,enabled=DaylightUI:Get(addon,"enabled"),clickToConfigure=DaylightUI:Get(addon,"clickToConfigure")}
        v.flashOnRange=DaylightUI:Get(addon,"flashOnRange")~=false
        v.chimeOnRange=DaylightUI:Get(addon,"chimeOnRange")~=false
        for form=1,40 do v["form"..form]=c.forms and c.forms[form] end
        return v
    end,
    write=function(v,old)
        DaylightReachCharDB=DaylightReachCharDB or {}
        local c=DaylightReachCharDB
        c.spell=v.spell
        c.forms=c.forms or {}
        for form=1,40 do
            local value=v["form"..form]
            if value=="auto" then c.forms[form]=nil else c.forms[form]=value end
        end
        for _,key in ipairs({"enabled","flashOnRange","chimeOnRange","clickToConfigure"}) do
            if old[key]~=v[key] then DaylightUI:Set(addon,key,v[key]) end
        end
        ns.Refresh()
        ns.RefreshProfileBroker()
        if DaylightUI.API.RefreshOptions then DaylightUI.API.RefreshOptions() end
    end,
})
