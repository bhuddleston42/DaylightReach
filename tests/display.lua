-- Mock the Daylight HUD and drive the installed display with a simulated clock.
local folder = arg[1] or "."
local unpack = unpack or table.unpack
local checks=0
local function chk(ok, what) assert(ok,what); checks=checks+1 end
local now,hostPreview,setting,state,seconds,reason=12,false,true,"idle",nil,nil
local configure,locked,editing,flashEnabled,flash
local chimeEnabled, chimes = nil, 0
local combat=true
local sizeScale=1
local callbacks,server,panelShown = {},{},nil
local pill,label,icon,eventFrame,mover
local function noop() end
local function newFrame()
    local f={scripts={}, events={}, calls=0, shown=true}
    function f:SetSize(w,h) self.w=w;self.h=h end
    function f:EnableMouse(v) self.mouse=v end
    function f:Show() self.shown=true end
    function f:Hide() self.shown=false end
    function f:SetShown(v) self.shown=not not v end
    function f:IsShown() return self.shown end
    function f:SetPoint(...) self.calls=self.calls+1 end
    function f:SetText(t) self.t=t end
    function f:GetStringWidth() return #self.t*7*sizeScale end
    function f:GetStringHeight() return 14*sizeScale end
    function f:SetTextColor(r,g,b) self.color=r end
    function f:SetTexture(t) self.tex=t end
    function f:SetAlpha(alpha) self.alpha=alpha end
    function f:CreateTexture(_,layer)
        local t=newFrame()
        if layer=="BACKGROUND" then flash=t else icon=icon or t end
        return t
    end
    function f:SetScript(name,fn) self.scripts[name]=fn end
    function f:RegisterForClicks(...) self.clicks={...} end
    function f:RegisterEvent(name) self.events[name]=true end
    function f:RegisterUnitEvent(name,unit) self.events[name]=unit end
    for _,name in ipairs({"SetHeight","SetTexCoord","SetFrameStrata","SetClampedToScreen","SetWordWrap"}) do f[name]=noop end
    return f
end
UIParent=newFrame()
function CreateFrame() eventFrame=newFrame(); return eventFrame end
function GetTime() return now end
function InCombatLockdown() return combat end
local palette={GOOD={1,0,0},BAD={2,0,0},WARN={3,0,0},LABEL={4,0,0},TEXT={5,0,0}}
local me={
   RegisterMover=function(frame,key,name,a,opts) mover={frame,key,name,a,opts};frame:SetPoint(unpack(a)) end,
   RegisterTestPart=function(key) server[key]=true end, On=function(key,func) callbacks[key]=func end,
   IsPreviewing=function(key) return hostPreview and key=="pill" end,
}
local dui={L=setmetatable({},{__index=function(_,k)return k end}),DB={GetPath=function(t,k)return t[k]end}}
_G.DaylightUI=dui
local expectedSound="Interface\\AddOns\\DaylightReach\\InRange.ogg"
local sound=assert(io.open(folder.."/InRange.ogg","rb"))
chk(sound:read(4)=="OggS","packaged range chime")
sound:close()
function PlaySoundFile(file,channel)
    assert(file==expectedSound and channel=="SFX","range chime at effects volume")
    chimes=chimes+1
end
dui.API={major=1,For=function() return me end,Colors=function()return palette end,
    IsUnlocked=function() return editing end,
    Chip=function() pill=newFrame(); return pill end,Text=function() label=newFrame();return label end,PaintAccent=noop}
dui.Movers={Locked=function(id)
    assert(id=="plugin.DaylightReach.pill","native Daylight Reach mover id")
    return locked
end}
function dui:RegisterPlugin(id,meta) self.plugin=meta;return {off=false} end
function dui:RegisterModule(id,def) self.module=def end
function dui:Get(scope,path)
    assert(scope=="DaylightReach","Reach profile scope")
    if path=="clickToConfigure" then return configure end
    if path=="flashOnRange" then return flashEnabled end
    if path=="chimeOnRange" then return chimeEnabled end
    assert(path=="enabled","known Reach setting")
    return setting
end
dui.OptionsPanel={ShowSection=function(s)panelShown=s end}
local ns={swingCount=0,resets=0,resolves=0, selection="auto"}
function ns.GetSelection() return ns.selection end
function ns.ResolveSpell(sel) ns.resolves=ns.resolves+1; return sel=="auto" and 5019 or sel,"Spell",((sel=="auto") and 7 or 8) end
function ns.ReadStatus(id,n) ns.lastID=id;return state,seconds,reason end
function ns.RecordSwing(a,b) ns.swing={a,b};ns.swingCount=ns.swingCount+1 end
function ns.ResetSwing() ns.resets=ns.resets+1 end
function ns.OpenMenu(anchor)ns.menu=anchor end
assert(loadfile(folder .. "/Display.lua"))("DaylightReach", ns)
local mod=dui.module
local page=mod.options.pages[1]
page.defaults=mod.defaults

chk(dui.plugin.needs[1]==1 and dui.plugin.needs[2]==22,"API version")
chk(page.defaults.clickToConfigure==true,"click to configure is enabled by default")
local toggle,picker,flashToggle
local chimeToggle,playSound
for _,group in ipairs(page.groups) do
    for _,item in ipairs(group.items) do
        if item.key=="clickToConfigure" then toggle=item end
        if item.key=="flashOnRange" then flashToggle=item end
        if item.key=="chimeOnRange" then chimeToggle=item end
        if item.text=="Play sound" then playSound=item end
        if item.text=="Choose attack" then picker=item end
    end
end
chk(toggle and toggle.type=="toggle","click-through option is accessible")
chk(flashToggle and flashToggle.type=="toggle" and page.defaults.flashOnRange==true,"flash toggle defaults on")
chk(chimeToggle and chimeToggle.type=="toggle" and page.defaults.chimeOnRange==true,"chime toggle defaults on")
configure,locked,editing=page.defaults.clickToConfigure,false,false
mod.OnEnable()
chk(not pill.shown,"idle pill is hidden")
chk(mover[2]=="pill" and mover[1]==pill and mover[5].page=="DaylightReach.main" and mover[5].setting=="enabled","mover and native page")
chk(pill.calls==1 and server.pill,"registered one anchor and test part")
local function event(ev,a,b)
    assert(eventFrame.events[ev],ev);return eventFrame.scripts.OnEvent(eventFrame,ev,a,b)
end
-- The native client advances only shown frames. A hidden pill cannot wake itself.
local function tick(dt)
    now=now+dt
    for _, frame in ipairs({eventFrame,pill}) do
        if frame.shown and frame.scripts.OnUpdate then frame.scripts.OnUpdate(frame,dt) end
    end
end
state="ready";event("PLAYER_TARGET_CHANGED")
chk(pill.shown and label.t=="Ready" and label.color==1 and icon.tex==7,"ready")
chk(flash and flash.tex and not flash.shown,"acquiring an in-range target is quiet")
chk(chimes==0,"no sound on first acquisition")
local registered={}
for _,kind in ipairs(pill.clicks or {}) do registered[kind]=true end
chk(registered.AnyUp or (registered.LeftButtonUp and registered.RightButtonUp),"left and right clicks registered")
local function click(button)
    panelShown,ns.menu=nil,nil
    if pill.scripts.OnClick then pill.scripts.OnClick(pill,button) end
    return panelShown or ns.menu
end
local function expectInert(why)
    chk(pill.mouse==false,why.." does not intercept the world")
    chk(click("LeftButton")==nil and click("RightButton")==nil,why.." blocks both actions")
end
expectInert("loading during combat")
combat=false;event("PLAYER_REGEN_ENABLED")
chk(pill.mouse==true,"default pill accepts configuration clicks out of combat")
chk(click("LeftButton")=="plugin:DaylightReach","direct left click opens settings")
chk(click("RightButton")==pill,"direct right click opens the pill's attack picker")
combat=true;event("PLAYER_REGEN_DISABLED");expectInert("entering combat")
chk(pill.shown and label.t=="Ready","combat mouse suppression leaves the live readout visible")
combat=false;event("PLAYER_REGEN_ENABLED")
chk(pill.mouse and click("LeftButton")=="plugin:DaylightReach","combat exit restores permitted interaction")
configure=false;mod.OnSettingChanged();expectInert("click to configure disabled")
combat=true;event("PLAYER_REGEN_DISABLED")
combat=false;event("PLAYER_REGEN_ENABLED");expectInert("combat exit with click to configure disabled")
configure=true;mod.OnSettingChanged();chk(pill.mouse and click("RightButton")==pill,"option restores interaction")
locked=true;ns.Refresh();expectInert("native mover lock")
combat=true;event("PLAYER_REGEN_DISABLED")
combat=false;event("PLAYER_REGEN_ENABLED");expectInert("combat exit with mover locked")
locked=false;ns.Refresh();chk(pill.mouse and click("LeftButton")=="plugin:DaylightReach","native mover unlocked")
editing=true;callbacks.UnlockChanged();expectInert("native Daylight edit mode")
editing=false;callbacks.UnlockChanged();chk(pill.mouse and click("RightButton")==pill,"leaving edit mode restores clicks")
local width=pill.w
state="out";tick(0.12)
chk(label.t=="Out of range" and label.color==2 and pill.w==width,"out")
for _,r in ipairs({"range","target"}) do
    state,reason="unknown",r;tick(0.12);chk(not pill.shown,"hide unreadable "..r)
    tick(1);chk(not pill.shown,"stay quiet while "..r.." is unreadable")
    state,reason="inRange",nil;tick(1)
    chk(pill.shown and label.t=="In range" and label.color==1 and pill.w==width,"recover "..r.." on the same target")
end
state,reason="unknown","range";tick(0.12)
state,reason="out",nil;tick(1);chk(pill.shown and label.t=="Out of range" and label.color==2,"recover directly to out of range")
state,seconds="cooldown",1.21;tick(0.12)
chk(label.t=="In range · 1.3 s" and label.color==3,"visible countdown confirms range")
seconds=12.9;tick(0.12);chk(label.t=="In range · 13 s","long countdown")
seconds=nil;tick(0.12);chk(label.t=="In range · wait" and label.color==3,"known wait has no invented seconds")
state="unusable";tick(0.12);chk(label.t=="In range · blocked","unusable")
reason="moving";tick(0.12);chk(label.t=="In range · moving","hunter moving")
state="missing";tick(0.12);chk(label.t=="No attack","missing")
state="idle";event("UNIT_HEALTH","target");chk(not pill.shown,"cleared when target dies")
hostPreview=true;callbacks.UnlockChanged();chk(pill.shown and label.t=="Preview","unlock")
hostPreview=false;callbacks.TestModeChanged();chk(not pill.shown,"exit preview")
ns.TogglePreview();chk(pill.shown and label.t=="Preview","explicit preview")
tick(6.2);chk(not pill.shown,"preview expires")
state="ready";ns.selection=116;ns.Refresh();chk(ns.lastID==116 and icon.tex==8 and pill.shown,"manual selection")
local n=ns.resolves;event("SPELLS_CHANGED");chk(ns.resolves==n+1,"spellbook update")
n=ns.resolves;event("UPDATE_SHAPESHIFT_FORM");chk(ns.resolves==n+1,"form change refreshes the pill without retargeting")
event("PLAYER_SWING",1.55,2);chk(ns.swing[1]==1.55 and ns.swing[2]==2,"native swing args")
local before=ns.resets
event("PLAYER_EQUIPMENT_CHANGED",5);chk(ns.resets==before,"armor change preserves swing")
event("PLAYER_EQUIPMENT_CHANGED",18);chk(ns.resets==before+1,"weapon slot change")
event("WEAPON_SLOT_CHANGED");chk(ns.resets==before+2,"Forever weapon change")
event("PLAYER_ENTERING_WORLD");chk(ns.resets==before+3,"world entry")
event("PLAYER_REGEN_ENABLED");chk(ns.resets==before+4,"combat exit")
setting=false;mod.OnSettingChanged();chk(not pill.shown,"profile disabled")
setting=true;mod.OnSettingChanged();chk(pill.shown,"profile enabled")
sizeScale=1.7;mod.OnStyleChanged()
chk(pill.w>width and label.t=="Ready" and label.color==1 and pill.calls==1,"font restyle fits; anchor retained")
ns.OpenSettings();chk(panelShown=="plugin:DaylightReach","open settings")
assert(picker,"settings picker").func();chk(ns.menu==UIParent,"settings picker anchor")
local function sample(value)
    state=value
    tick(0.11)
end
for _,result in ipairs({"ready","cooldown","unusable","inRange"}) do
    local before=chimes
    sample("out")
    sample(result)
    chk(chimes==before+1,"single chime on entering "..result)
    chk(flash.shown and flash.alpha>0 and flash.alpha<1,"enter range during "..result)
    local peak=flash.alpha
    sample("ready")
    chk(flash.shown and flash.alpha<peak,"no restart on readiness or repeated samples")
    tick(0.3)
    chk(chimes==before+1,"no repeats for same range")
    chk(not flash.shown and pill.shown,"flash ends and indicator stays visible")
end
local quiet=chimes
for _,gap in ipairs({"idle","missing","unknown"}) do
    sample("out")
    sample(gap)
    state="ready";event("UNIT_FLAGS","target")
    chk(not flash.shown,"no false crossing after "..gap)
end
for _,ev in ipairs({"PLAYER_TARGET_CHANGED","PLAYER_ENTERING_WORLD"}) do
    sample("out")
    state="ready";event(ev)
    chk(not flash.shown,"no flash after "..ev)
end
sample("out")
state="ready";ns.selection=5019;ns.Refresh()
chk(not flash.shown,"changing attack is quiet")
sample("out")
ns.TogglePreview();sample("ready");ns.TogglePreview()
chk(not flash.shown,"preview cannot trigger flash")
chk(chimes==quiet,"no chime across gaps, new targets, attack changes or preview")
sample("out");sample("ready");sample("out")
chk(not flash.shown,"leaving range ends the flash")
sample("ready")
chk(flash.shown,"re-entry flashes again")
flashEnabled=false;mod.OnSettingChanged()
chk(not flash.shown,"disabling mid-flash clears the highlight")
quiet=chimes
sample("out");sample("ready")
chk(chimes==quiet+1,"chime works without flash")
chimeEnabled=false;mod.OnSettingChanged()
sample("out");sample("ready")
chk(chimes==quiet+1 and not flash.shown,"both cues can be muted")
chk(not flash.shown and label.t=="Ready","disabled crossings still update the readout")
flashEnabled=true;mod.OnSettingChanged()
chk(not flash.shown,"re-enabling in range is quiet")
sample("out");sample("ready")
chk(flash.shown,"re-enabled on next crossing")
chk(chimes==quiet+1,"flash works without chime")
chimeEnabled=true;mod.OnSettingChanged()
chk(chimes==quiet+1,"enabling in range stays quiet")
setting=false;mod.OnSettingChanged()
state="out";event("UNIT_HEALTH","target")
state="ready";event("UNIT_HEALTH","target")
chk(chimes==quiet+1,"disabled indicator is silent")
chk(not flash.shown and not pill.shown,"hiding the indicator cancels the flash")

local profile
function ns.RegisterProfiles(def) profile=def end
function ns.RefreshProfileBroker() end
function dui:Set(scope,key,value)
    assert(scope=="DaylightReach" and (key=="flashOnRange" or key=="chimeOnRange"))
    if key=="chimeOnRange" then chimeEnabled=value else flashEnabled=value end
    mod.OnSettingChanged()
end
assert(loadfile(folder .. "/Profiles.lua"))("DaylightReach", ns)
setting=true
flashEnabled=nil
chimeEnabled=nil
chk(profile.read().chimeOnRange==true,"existing profiles have chime by default")
chk(profile.read().flashOnRange==true,"existing settings default on")
local saved=profile.read()
saved.flashOnRange=false
saved.chimeOnRange=false
quiet=chimes
profile.write(saved,profile.read())
chk(profile.read().flashOnRange==false,"profile can restore an opt-out")
sample("out");sample("ready")
chk(not flash.shown,"restored opt-out takes effect immediately")
chk(chimes==quiet and profile.read().chimeOnRange==false,"restored profile mutes chime")
chk(playSound and playSound.type=="button","sound preview in settings")
playSound.func()
chk(chimes==quiet+1 and profile.read().chimeOnRange==false,"preview plays once without enabling range sounds")
quiet=chimes
sample("out"); sample("ready")
chk(chimes==quiet,"automatic chime stays muted after preview")
profile.write(profile.defaults,profile.read())
sample("out");sample("ready")
chk(flash.shown and profile.read().flashOnRange,"reset restores the default flash")
chk(chimes==quiet+1 and profile.read().chimeOnRange,"reset restores default chime")
print(checks.." HUD and profile checks passed")
