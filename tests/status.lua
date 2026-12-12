-- Run from the workspace root with Lua 5.1; optionally pass the installed addon folder.
local folder = arg and arg[1] or "work/daylight-reach/DaylightReach"
local loadStatus = ReachStatusLoader or assert(loadfile(folder .. "/Status.lua"))
local tests = 0
local function equal(actual, wanted, context)
    assert(actual == wanted, ("%s: expected %s, got %s"):format(context, tostring(wanted), tostring(actual)))
end
local function spell(name, icon)
    return {name = name, iconID = icon, maxRange = 30}
end
local spells = {
    [5176]=spell("Wrath",5176), [1082]=spell("Claw",1082), [3029]=spell("Claw",3029),
    [1822]=spell("Rake",1822), [6807]=spell("Maul",6807),
    [5019] = spell("Shoot", 135466), [5143] = spell("Arcane Missiles", 136096),
    [5144] = spell("Arcane Missiles", 136096), [116] = spell("Frostbolt", 135846),
    [133] = spell("Fireball", 135812), [75] = spell("Auto Shot", 135190),
    [6603] = spell("Attack", 132349), [585] = spell("Smite", 135924), [3018] = spell("Shoot", 132222),
}
for id, info in pairs(spells) do info.spellID = id end
local testSecret = {}
local function fixture()
    local state = {
        class = "MAGE", known = {[5019]=true, [5143]=true, [116]=true},
        target = true, hostile = true, dead = false, range = true, usable = true, noPower = false,
        start = 0, duration = 0, enabled = true, modRate = 1, now = 100,
        item = 5069, itemClass = 2, itemSub = 19, events = {}, calls = {},
    }
    local function idOf(spellID)
        if type(spellID) == "number" then return spellID end
        local best
        for id, info in pairs(spells) do
            if state.known[id] and info.name == spellID and (not best or id > best) then best = id end
        end
        return best
    end
    function issecretvalue(value) return value == testSecret end
    function GetTime() return state.now end
    function UnitClass() return state.class, state.class end
    function GetShapeshiftFormID() return state.form end
    function GetUnitSpeed() return state.speed or 0 end
    function UnitExists(unit) return unit == "player" or (unit == "target" and state.target) end
    function UnitCanAttack(source,unit) return source=="player" and unit=="target" and state.hostile end
    function UnitIsDeadOrGhost(unit) return unit == "target" and state.dead or false end
    function UnitIsDead(unit) return UnitIsDeadOrGhost(unit) end
    function IsPlayerSpell(id) return state.known[id] == true end
    IsSpellKnown = IsPlayerSpell
    function GetInventoryItemID(unit,slot) if unit == "player" and slot == 18 then return state.item end end
    function GetInventorySlotInfo(slot) if slot=="RangedSlot" then return 18 end end
    C_Item = {GetItemInfoInstant = function(id)
        if id==state.item then return id,"Weapon","Ranged","INVTYPE_RANGEDRIGHT",135466,state.itemClass,state.itemSub end
    end}
    Enum = {SpellBookSpellBank={Player=0}, SpellBookItemType={Spell=1},
        PlayerSwingType={MainHand=0,OffHand=1,Ranged=2}, ItemClass={Weapon=2}, ItemWeaponSubclass={Wand=19, Bows=2, Guns=3, Crossbow=18}}
    C_SpellBook = {
        IsSpellKnown = IsPlayerSpell, IsSpellInSpellBook = IsPlayerSpell,
        GetNumSpellBookSkillLines = function() return 1 end,
        GetSpellBookSkillLineInfo = function()
            local n=0;for _ in pairs(state.known) do n=n+1 end
            return {itemIndexOffset=0,numSpellBookItems=n}
        end,
        GetSpellBookItemInfo = function(slot)
            local ids={};for id in pairs(state.known) do ids[#ids+1]=id end; table.sort(ids)
            local id=ids[slot]
            if id then return {itemType=1,name=spells[id].name,spellID=id,actionID=id} end
        end,
    }
    C_Spell = {
        GetSpellInfo=function(id) return spells[idOf(id)] end,
        GetSpellName=function(id) local s=spells[idOf(id)];return s and s.name end,
        GetSpellTexture=function(id) local s=spells[idOf(id)];return s and s.iconID end,
        GetSpellIDForSpellIdentifier=function(input) return idOf(input) end,
        IsSpellInRange=function(id,unit)
            equal(unit,"target","range unit");state.calls.range=id;return state.range
        end,
        IsSpellUsable=function(id)
            state.calls.usable=id;return state.usable,state.noPower
        end,
        GetSpellCooldown=function(id)
            state.calls.cooldown=id
            return {startTime=state.start,duration=state.duration,isEnabled=state.enabled,modRate=state.modRate}
        end,
        GetSpellCharges=function() return state.charges end,
    }
    C_SwingTimer={IsTargetWithinSwingRange=function(which)
        equal(which,Enum.PlayerSwingType.Ranged,"swing mode");state.calls.swing=true;return state.swing
    end}
    local function casting(data)
        if data then return data.name,nil,nil,data.startMS,data.endMS,false end
    end
    function UnitCastingInfo(unit) if unit=="player" then return casting(state.cast) end end
    function UnitChannelInfo(unit) if unit=="player" then return casting(state.channel) end end
    function CreateFrame()
        return {
            RegisterEvent=function(_,name) state.events[name]=true end,
            SetScript=function() end,
        }
    end
    local ns = {}
    loadStatus("DaylightReach",ns)
    return ns,state
end
local function test(name, run)
    local ns,s=fixture()
    local ok, message=pcall(run,ns,s)
    assert(ok,name..": "..tostring(message))
    tests=tests+1
end
local function resolved(ns,selection,id)
    local actual,name,icon=ns.ResolveSpell(selection)
    equal(actual,id,"spell ID")
    if id then
        equal(name,spells[id].name,"spell name")
        equal(icon,spells[id].iconID,"spell icon")
    end
end
local function status(ns,id,want,seconds)
    local state,remaining=ns.ReadStatus(id,100)
    equal(state,want,"status")
    if seconds then assert(type(remaining)=="number" and math.abs(remaining-seconds)<.01,
        ("expected %.2fs remaining, got %s"):format(seconds,tostring(remaining))) end
end
test("druid shifts on the same target",function(ns,s)
    s.class="DRUID"
    s.known={[5176]=true,[3029]=true,[1822]=true,[6807]=true,[6603]=true}
    resolved(ns,"auto",5176)
    s.form=1; resolved(ns,"auto",3029)
    s.noPower=true; resolved(ns,"auto",3029)
    s.known[3029]=nil; resolved(ns,"auto",1822)
    s.known[1822]=nil; resolved(ns,"auto",6603)
    s.form=5; resolved(ns,"auto",6807)
    s.form=8; resolved(ns,"auto",6807)
    for _,form in ipairs({2,3,4}) do
        s.form=form; resolved(ns,"auto",false); status(ns,false,"idle")
    end
    s.form=31; resolved(ns,"auto",5176)
    s.form=nil; resolved(ns,"auto",5176)
end)
test("explicit learned spell by number",function(ns) resolved(ns,116,116) end)
test("explicit text ID",function(ns) resolved(ns,"5143",5143) end)
test("unlearned explicit spell",function(ns) resolved(ns,133,nil) end)
test("unrecognized explicit ID",function(ns) resolved(ns,999991,nil) end)
test("spellbook-only client reports a learned spell",function(ns)
    IsPlayerSpell,IsSpellKnown,C_SpellBook.IsSpellInSpellBook=nil,nil,nil
    resolved(ns,116,116);status(ns,116,"ready")
end)
test("automatic wand with equipped weapon",function(ns) resolved(ns,"auto",5019) end)
test("an unrelated Shoot action has the same localized name",function(ns,s)
    s.known[3018]=true
    local info=C_Spell.GetSpellInfo
    C_Spell.GetSpellInfo=function(id) if id=="Shoot" then return spells[3018] end;return info(id) end
    resolved(ns,"auto",5019)
end)
test("automatic mage without a ranged weapon",function(ns,s) s.item=nil;resolved(ns,nil,5143) end)
test("automatic highest learned rank",function(ns,s) s.item=nil;s.known[5144]=true;resolved(ns,"auto",5144) end)
test("explicit spell follows a learned higher rank",function(ns,s) s.known[5144]=true;resolved(ns,5143,5144) end)
test("wrong item class cannot pass as a wand",function(ns,s) s.itemClass=4;resolved(ns,"auto",5143) end)
test("hunter with a bow",function(ns,s) s.class="HUNTER";s.itemSub=2;s.known={[75]=true};resolved(ns,"auto",75) end)
test("an in-range hunter stops before the next Auto Shot",function(ns,s)
    s.itemSub=2;s.known={[75]=true};s.speed=7
    local state,_,reason=ns.ReadStatus(75)
    equal(state,"unusable","moving");equal(reason,"moving","reason")
    s.speed=0;status(ns,75,"ready")
end)
test("hunter cannot auto shoot a thrown weapon",function(ns,s)
    s.class="HUNTER";s.itemSub=16;s.known={[75]=true,[6603]=true};resolved(ns,"auto",6603)
end)
test("priest's learned spell replaces a missing wand",function(ns,s)
    s.class="PRIEST";s.item=nil;s.known={[5019]=true,[585]=true};resolved(ns,"auto",585)
end)
test("no learned candidate",function(ns,s) s.known={};resolved(ns,"auto",nil) end)
test("no target",function(ns,s) s.target=false;status(ns,116,"idle") end)
test("friendly target",function(ns,s) s.hostile=false;status(ns,116,"idle") end)
test("dead target",function(ns,s) s.dead=true;status(ns,116,"idle") end)
test("acquiring and releasing a target uses fresh information",function(ns,s)
    s.target=false;status(ns,116,"idle")
    s.target=true;s.range=false;status(ns,116,"out")
    s.range=true;status(ns,116,"ready")
    s.hostile=false;status(ns,116,"idle")
end)
test("no selected spell with a hostile target",function(ns) status(ns,nil,"missing") end)
test("forgetting a previously selected spell updates status immediately",function(ns,s)
    status(ns,116,"ready");s.known[116]=nil;status(ns,116,"missing")
end)
test("spell is in range and usable",function(ns,s) status(ns,116,"ready");equal(s.calls.range,116,"checked spell") end)
test("false range reply is conclusive",function(ns,s) s.range=false;status(ns,116,"out") end)
test("legacy numeric zero is out",function(ns,s) s.range=0;status(ns,116,"out") end)
test("unknown range is distinct from out",function(ns,s) s.range=nil;status(ns,116,"unknown") end)
test("no range read exposes the range reason",function(ns,s)
    s.range=nil;local st,_,why=ns.ReadStatus(116);equal(st,"unknown","status");equal(why,"range","reason")
end)
test("secret target classification never guesses hostility",function(ns,s)
    s.hostile=testSecret;local st,_,why=ns.ReadStatus(116);equal(st,"unknown","status");equal(why,"target","reason")
end)
test("secret range is unknown",function(ns,s) s.range=testSecret;status(ns,116,"unknown") end)
test("unknown spell range cannot borrow wand range",function(ns,s)
    s.range=nil;s.swing=true;status(ns,116,"unknown");assert(not s.calls.swing)
end)
test("equipped wand falls back to its ranged swing",function(ns,s)
    s.range=nil;s.swing=true;status(ns,5019,"ready");assert(s.calls.swing)
end)
test("removing the wand invalidates the current shot",function(ns,s)
    s.item=nil;s.range=true;s.swing=true;status(ns,5019,"missing");assert(not s.calls.swing)
end)
test("ranged swing rejects out of bow range",function(ns,s)
    s.class="HUNTER";s.itemSub=2;s.known={[75]=true};s.range=nil;s.swing=false;status(ns,75,"out")
end)
test("main-hand attack cannot use physical swing range as a distance estimate",function(ns,s)
    s.known={[6603]=true};s.range=nil;s.swing=true;status(ns,6603,"unknown");assert(not s.calls.swing)
end)
test("definitive spell range wins over swing",function(ns,s)
    s.range=false;s.swing=true;status(ns,5019,"out");assert(not s.calls.swing)
end)
test("unreadable native range fails safely",function(ns) C_Spell.IsSpellInRange=function()error("unavailable")end;status(ns,116,"unknown") end)
test("localized spell name works when the numeric range query is unsupported",function(ns)
    C_Spell.IsSpellInRange=function(input,unit) return input=="Frostbolt" and unit=="target" or nil end
    status(ns,116,"ready")
end)
test("native ranged swing fallback survives a failed spell range call",function(ns,s)
    s.swing=true;C_Spell.IsSpellInRange=function()error("range not implemented")end
    status(ns,5019,"ready");assert(s.calls.swing)
end)
test("a target check error cannot claim the attack is in range",function(ns,s)
    UnitCanAttack=function() error("target check unavailable") end
    status(ns,116,"unknown");assert(not s.calls.range)
end)
test("a range check error cannot keep the previous positive range",function(ns,s)
    status(ns,5019,"ready")
    s.range=nil
    C_SwingTimer.IsTargetWithinSwingRange=function() error("weapon range unavailable") end
    status(ns,5019,"unknown")
    s.range=false;status(ns,5019,"out")
end)
test("active cooldown",function(ns,s) s.start=98;s.duration=8;status(ns,116,"cooldown",6) end)
test("real global cooldown",function(ns,s) s.start=99.5;s.duration=1.5;status(ns,116,"cooldown",1) end)
test("expired cooldown",function(ns,s) s.start=95;s.duration=5;status(ns,116,"ready") end)
test("a zero-capacity charge record does not block a normal spell",function(ns,s)
    s.charges={maxCharges=0,currentCharges=0};status(ns,116,"ready")
end)
test("insufficient mana",function(ns,s) s.usable=false;s.noPower=true;status(ns,116,"unusable") end)
test("unusable without a resource shortage",function(ns,s) s.usable=false;status(ns,116,"unusable") end)
test("secret usability preserves confirmed range",function(ns,s) s.usable=testSecret;status(ns,116,"inRange") end)
test("missing usability API preserves confirmed range",function(ns) C_Spell.IsSpellUsable=nil;status(ns,116,"inRange") end)
test("hidden active cooldown timing preserves confirmed range",function(ns,s)
    s.duration=8;s.start=testSecret;status(ns,116,"inRange")
end)
test("confirmed active cooldown with hidden timing has no invented countdown",function(ns)
    C_Spell.GetSpellCooldown=function() return {isActive=true,startTime=testSecret,duration=testSecret} end
    local state,delay=ns.ReadStatus(116,100)
    equal(state,"cooldown","known wait");equal(delay,nil,"unknown seconds")
end)
test("confirmed inactive cooldown permits a supported ready verdict",function(ns)
    C_Spell.GetSpellCooldown=function() return {isActive=false,startTime=testSecret,duration=testSecret} end
    status(ns,116,"ready")
end)
test("a readiness query that throws still preserves confirmed range",function(ns)
    C_Spell.GetSpellCooldown=function() error("unavailable") end
    status(ns,116,"inRange")
end)
test("range transitions remain observable with missing readiness",function(ns,s)
    C_Spell.GetSpellCooldown=function() return nil end
    status(ns,116,"inRange")
    s.range=false;status(ns,116,"out")
    s.range=nil;status(ns,116,"unknown")
    s.range=true;status(ns,116,"inRange")
end)
test("missing cooldown data preserves a known cast countdown",function(ns,s)
    C_Spell.GetSpellCooldown=function() return nil end
    s.cast={name="Fireball",startMS=99200,endMS=100500}
    status(ns,116,"cooldown",.5)
end)
test("missing cooldown data preserves a known swing countdown",function(ns)
    C_Spell.GetSpellCooldown=function() return nil end
    ns.RecordSwing(1.6,Enum.PlayerSwingType.Ranged,99)
    status(ns,5019,"cooldown",.6)
end)
test("missing cooldown data preserves known resource failure",function(ns,s)
    C_Spell.GetSpellCooldown=function() return nil end
    s.usable=false;s.noPower=true;status(ns,116,"unusable")
end)
test("ready after an earlier cooldown expires",function(ns,s)
    s.start=99;s.duration=3;status(ns,116,"cooldown",2)
    s.now=102;local nextState=ns.ReadStatus(116);equal(nextState,"ready","live clock expiry")
end)
test("recharge with a remaining charge",function(ns,s)
    s.charges={currentCharges=1,maxCharges=2,cooldownStartTime=92,cooldownDuration=12,chargeModRate=1}
    status(ns,116,"ready")
end)
test("recharge with no charges",function(ns,s)
    s.charges={currentCharges=0,maxCharges=2,cooldownStartTime=92,cooldownDuration=12,chargeModRate=1}
    status(ns,116,"cooldown",4)
end)
test("a remaining charge cannot bypass the active global cooldown",function(ns,s)
    s.start=99.5;s.duration=1.5
    s.charges={currentCharges=1,maxCharges=2,cooldownStartTime=92,cooldownDuration=12,chargeModRate=1}
    status(ns,116,"cooldown",1)
end)
test("active non-channel cast",function(ns,s) s.cast={name="Fireball",startMS=98000,endMS=100800};status(ns,116,"cooldown",.8) end)
test("active channel",function(ns,s) s.channel={name="Arcane Missiles",startMS=98000,endMS=102500};status(ns,116,"cooldown",2.5) end)
test("finished channel",function(ns,s) s.channel={name="Arcane Missiles",startMS=97000,endMS=100000};status(ns,116,"ready") end)
test("ranged swing cycle blocks next wand shot",function(ns)
    ns.RecordSwing(1.6,Enum.PlayerSwingType.Ranged,99);status(ns,5019,"cooldown",.6)
end)
test("elapsed ranged swing is ready",function(ns)
    ns.RecordSwing(1.6,Enum.PlayerSwingType.Ranged,98);status(ns,5019,"ready")
end)
test("a main-hand swing does not block a wand",function(ns)
    ns.RecordSwing(2.5,Enum.PlayerSwingType.MainHand,99);status(ns,5019,"ready")
end)
test("a wand swing does not block a learned spell",function(ns)
    ns.RecordSwing(2.5,Enum.PlayerSwingType.Ranged,99);status(ns,116,"ready")
end)
test("hidden swing timing preserves range until a timed swing arrives",function(ns)
    ns.RecordSwing(testSecret,Enum.PlayerSwingType.Ranged,99);status(ns,5019,"inRange")
    ns.RecordSwing(1.8,Enum.PlayerSwingType.Ranged,99);status(ns,5019,"cooldown",.8)
end)
test("clearing swing history removes the old cooldown",function(ns)
    ns.RecordSwing(2.5,Enum.PlayerSwingType.Ranged,99);ns.ResetSwing();status(ns,5019,"ready")
end)
print(("%d Daylight Reach spell-selection and readiness checks passed."):format(tests))
