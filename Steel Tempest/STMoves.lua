-- Light strings, heavy attacks and hit shapes. Lengths use the same units as
-- the deck. 'arc' is the minimum dot product against the attack direction.
local function slash(seconds, damage, radius, arc, step, push, lift)
    return {duration=seconds,damage=damage,radius=radius,arc=arc,step=step,push=push,lift=lift}
end

local function beam(seconds, damage, range, width, push)
    local m=slash(seconds,damage,range,0,0,push)
    m.beam=width
    return m
end

local kits={
    DORA={
        slash(.34,24,4.75,-.14,1.05,2.1),
        slash(.37,28,4.9,-.30,1.23,2.5),
        slash(.42,33,5.25,-.55,1.15,3.2),
        slash(.53,48,5.9,-1,1.5,10,5),
        heavy=slash(.69,69,6.4,-1,1.4,13,7),
    },
    TOTO={
        slash(.54,54,4.65,-.13,.72,5),
        slash(.59,63,4.9,-.32,.82,7),
        slash(.72,85,5.4,-.7,1.1,12,6),
        heavy=slash(.92,112,8,-1,.5,18,10),
    },
    SERA={
        slash(.43,27,6.2,-.55,.86,1),
        slash(.46,31,6.6,-.68,.9,2),
        slash(.55,44,6.9,-1,.9,3),
        heavy=slash(.80,54,9.25,-1,.4,0,3),
    },
    TINIE={
        beam(.31,28,14,.67,2),
        beam(.33,30,14,.78,2),
        beam(.41,41,16,1.1,5),
        heavy=beam(.72,92,22,1.9,9),
    },
    ROLA={
        slash(.34,37,3.3,.24,1.45,1),
        slash(.36,40,3.4,.18,1.38,1),
        slash(.39,43,3.6,.05,1.32,2),
        slash(.48,57,4.2,-.21,1.7,9,4),
        heavy=slash(.73,102,10,.52,1.65,19,6),
    },
    ECHO={
        slash(.22,16,3.8,-.07,1.65,1),
        slash(.24,19,4.0,-.19,1.65,1),
        slash(.23,20,4.1,-.3,1.55,2),
        slash(.30,26,4.4,-.57,1.4,4),
        heavy=slash(.48,80,9,0,9,5,4),
    },
    BLAZE={
        slash(.21,17,3.1,.19,1.18,1),
        slash(.22,19,3.2,.09,1.25,1),
        slash(.21,19,3.2,0,1.1,1),
        slash(.22,22,3.4,-.13,1.25,2),
        slash(.24,24,3.5,-.22,1.2,2),
        slash(.32,32,3.8,-.38,1.6,5,3),
        heavy=slash(.66,35,4.15,-.35,6.5,2),
    }
}
kits.ECHO.heavy.lane=1.8
kits.BLAZE.heavy.barrage=true
kits.ROLA.heavy.cone=true
kits.SERA.heavy.pull=true
for _,kit in pairs(kits) do
    for i,move in ipairs(kit) do
        move.anim=i%2==1 and "Slash" or "Reverse"
    end
    kit.heavy.anim="Heavy"
    kit.heavy.heavy=true
end
return kits
