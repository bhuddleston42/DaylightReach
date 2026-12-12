local _, ns = ...

local WAND, AUTO_SHOT, ATTACK = 5019, 75, 6603
local automatic = {
    MAGE = { WAND, 5143, 116, 133 }, PRIEST = { WAND, 585 },
    WARLOCK = { WAND, 686 }, HUNTER = { AUTO_SHOT, 3044, 2973 },
    DRUID = { 5176, 8921 }, SHAMAN = { 403, 8042 },
    ROGUE = { 1752, 1776 }, WARRIOR = { 100, 78 }, PALADIN = { 20271 },
}

local function secret(value)
    return issecretvalue and issecretvalue(value)
end

local function number(value)
    if not secret(value) and type(value) == "number" then return value end
end

local function boolean(value)
    if secret(value) then return nil end
    if value == true or value == 1 then return true end
    if value == false or value == 0 then return false end
end

-- Forever's stance-bar positions depend on which forms the character knows.
-- Form IDs stay the same as the player learns new forms.
local feralAttacks = {
    [1] = {1082, 1822}, -- Cat: Claw, Rake
    [5] = {6807},       -- Bear and Dire Bear: Maul
}
function ns.SelectionForm()
    local _, class = UnitClass("player")
    if class ~= "DRUID" or not GetShapeshiftFormID then return end
    local form = GetShapeshiftFormID()
    if secret(form) then return "unknown" end
    if form == 8 then return 5 end
    if form and form ~= 0 and form ~= 31 then return form end -- caster and Moonkin share a pick
end

local function known(id)
    if C_SpellBook and C_SpellBook.IsSpellKnown and boolean(C_SpellBook.IsSpellKnown(id)) then return true end
    if IsPlayerSpell and boolean(IsPlayerSpell(id)) then return true end
    if IsSpellKnown and boolean(IsSpellKnown(id)) then return true end
    if C_SpellBook and C_SpellBook.IsSpellInSpellBook and Enum and Enum.SpellBookSpellBank then
        return boolean(C_SpellBook.IsSpellInSpellBook(id, Enum.SpellBookSpellBank.Player, false))
    end
end

-- A relic, thrown weapon or empty ranged slot cannot fire a wand spell.
local function equippedFor(id)
    if id ~= WAND and id ~= AUTO_SHOT then return true end
    local item = GetInventoryItemID and GetInventoryItemID("player", 18)
    local instant = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
    if not number(item) or not instant then return false end
    local _, _, _, _, _, class, sub = instant(item)
    if number(class) ~= 2 then return false end
    sub = number(sub)
    if id == WAND then return sub == 19 end
    return sub == 2 or sub == 3 or sub == 18  -- bow, gun or crossbow
end

local function learnedSpell(id)
    local info = C_Spell.GetSpellInfo(id)
    if not info or secret(info.name) or type(info.name) ~= "string" then return end
    -- Looking up the localized name selects its current learned rank on Forever.
    -- The same name and spellbook membership are checked before adopting it.
    -- The unranked weapon actions can share the name "Shoot" with an action
    -- for a different weapon. Their exact identity must be kept.
    local ranked = id ~= WAND and id ~= AUTO_SHOT and id ~= ATTACK
    local current = ranked and C_Spell.GetSpellInfo(info.name)
    if current and not secret(current.name) and current.name == info.name
        and number(current.spellID) and known(current.spellID) then
        info = current
    elseif not known(id) then
        return
    end
    if not equippedFor(id) then return end
    return number(info.spellID) or id, info.name, number(info.iconID)
end

local function resolve(selection)
    if selection ~= nil and selection ~= "auto" then
        local id = tonumber(selection)
        if id and id > 0 then return learnedSpell(id) end
        return
    end
    local _, class = UnitClass("player")
    local candidates = automatic[class]
    if class == "DRUID" then
        local form = ns.SelectionForm()
        if form then
            candidates = feralAttacks[form]
            if not candidates then return false end -- no automatic attack in travel or utility forms
        end
    end
    for _, candidate in ipairs(candidates or {}) do
        local id, name, icon = learnedSpell(candidate)
        if id then return id, name, icon end
    end
    return learnedSpell(ATTACK)
end

function ns.ResolveSpell(selection)
    local ok, id, name, icon = pcall(resolve, selection)
    if ok then return id, name, icon end
end

local function swingHand(id)
    local hands = Enum and Enum.PlayerSwingType
    if not hands then return end
    if id == WAND or id == AUTO_SHOT then return hands.Ranged end
    if id == ATTACK then return hands.MainHand end
end

local swingEnds = {}
function ns.RecordSwing(duration, hand, now)
    if not number(hand) then return end
    duration = number(duration)
    -- The client may hide a cycle's length in combat. Never extrapolate it
    -- from another tick, weapon or character's information.
    swingEnds[hand] = duration and duration > 0 and ((now or GetTime()) + duration) or false
end

function ns.ResetSwing()
    swingEnds = {}
end

local function reach(id)
    local check = C_Spell.IsSpellInRange
    if check then
        local ok, raw = pcall(check, id, "target")
        if ok then
            local result = boolean(raw)
            if result ~= nil then return result end
        end
        -- Some builds accept a learned spell's localized name here while
        -- replying nil to its ID. Weapon actions retain their exact identity.
        if id ~= WAND and id ~= AUTO_SHOT and id ~= ATTACK and C_Spell.GetSpellName then
            local name = C_Spell.GetSpellName(id)
            if not secret(name) and type(name) == "string" then
                ok, raw = pcall(check, name, "target")
                if ok then return boolean(raw) end
            end
        end
    end
    -- Only a real ranged weapon attack may use the equipped weapon's range.
    -- In particular, the main-hand range check on Forever can return true
    -- at any distance, so never substitute it for a selected melee spell.
    if (id == WAND or id == AUTO_SHOT) and swingHand(id) and C_SwingTimer
        and C_SwingTimer.IsTargetWithinSwingRange then
        return boolean(C_SwingTimer.IsTargetWithinSwingRange(swingHand(id)))
    end
end

local function remaining(start, duration, rate, now)
    if not number(duration) then return nil end
    if duration == 0 then return 0 end
    if not number(start) or secret(rate) then return nil end
    if rate == nil then rate = 1 end
    if not number(rate) or rate <= 0 then return nil end
    return math.max(0, start + duration / rate - now)
end

local function spellDelay(id, now)
    local cd = C_Spell.GetSpellCooldown(id)
    if secret(cd) or type(cd) ~= "table" then return nil end
    if boolean(cd.isEnabled) == false then return nil, "unusable" end
    local active = boolean(cd.isActive)
    local wait = remaining(cd.startTime, cd.duration, cd.modRate, now)
    -- The client can confirm a cooldown during combat while hiding both timestamps.
    if active == true and (not wait or wait <= 0) then return nil, "cooldown" end
    if wait == nil and active == false then wait = 0 end
    if wait == nil then return nil end
    if wait == 0 and secret(cd.isEnabled) then return nil end

    local charges = C_Spell.GetSpellCharges and C_Spell.GetSpellCharges(id)
    if secret(charges) then return wait > 0 and wait or nil end
    -- Depending on the client, a non-charge spell has nil or zero capacity.
    -- A spell with charges available can still run an ordinary or global
    -- cooldown; retain that wait and ignore its background charge refill.
    if charges and number(charges.maxCharges) ~= 0 then
        local count = number(charges.currentCharges)
        if not count then return wait > 0 and wait or nil end
        if count == 0 then
            local refill = remaining(charges.cooldownStartTime, charges.cooldownDuration, charges.chargeModRate, now)
            if not refill or refill <= 0 then return nil, "cooldown" end
            wait = math.max(wait, refill)
        end
    end
    return wait
end

local function castingDelay(api, now)
    if not api then return nil end
    local name, _, _, _, finish = api("player")
    if not secret(name) and name == nil then return 0 end
    if number(finish) then return math.max(0, finish / 1000 - now) end
end

local function targetRange(id)
    if id == false then return "idle" end
    local exists = UnitExists("target")
    if not secret(exists) and not boolean(exists) then return "idle" end
    local hostile = boolean(UnitCanAttack("player", "target"))
    local dead = boolean(UnitIsDeadOrGhost("target"))
    if hostile == false or dead == true then return "idle" end
    if secret(exists) or hostile == nil or dead == nil then return "unknown", nil, "target" end
    if not id or not known(id) or not equippedFor(id) then return "missing" end

    local inRange = reach(id)
    if inRange == nil then return "unknown", nil, "range" end
    if not inRange then return "out" end
    return "inRange"
end

local function read(fn, ...)
    if not fn then return end
    local ok, value, reason = pcall(fn, ...)
    if ok then return value, reason end
end

local function readiness(id, now)
    local wait, state = read(spellDelay, id, now)
    if state then return state end
    local cast = read(castingDelay, UnitCastingInfo, now)
    local channel = read(castingDelay, UnitChannelInfo, now)
    local swing = swingEnds[swingHand(id)]
    local delay = math.max(wait or 0, cast or 0, channel or 0, swing and swing - now or 0)
    if delay > 0 then return "cooldown", delay end

    -- Auto Shot can remain marked usable while movement holds its release.
    if id == AUTO_SHOT and GetUnitSpeed then
        local speed = number(read(GetUnitSpeed, "player"))
        if not speed then return "inRange" end
        if speed > 0 then return "unusable", nil, "moving" end
    end

    local canUse, noPower = read(C_Spell.IsSpellUsable, id)
    local usable = boolean(canUse)
    if usable == false or boolean(noPower) == true then return "unusable" end
    if not (usable and wait and cast and channel) or swing == false then return "inRange" end
    return "ready"
end

function ns.ReadStatus(id, now)
    local ok, state, delay, reason = pcall(targetRange, id)
    if not ok then return "unknown", nil, "range" end
    if state ~= "inRange" then return state, delay, reason end
    return readiness(id, now or GetTime())
end
