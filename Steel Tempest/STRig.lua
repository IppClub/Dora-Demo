-- Single source for the runtime pivot hierarchy and offline coverage baking.
-- Child parts are placed on their parent's sheet, not on its texture.
local bodies=require("STCastA")
local castB=require("STCastB")
local props=require("STProps")
local art,extras={},{}
for n,rig in pairs(bodies) do art[n]=rig end
for n,rig in pairs(castB) do art[n]=rig end
for n,rig in pairs(props) do art[n]=rig end
for i=1,4 do
    for shot,list in pairs(require("STCuts"..i)) do
        extras[shot]={}
        for _,piece in ipairs(list) do
            -- The detail masks omit a 5 px safe margin around the original.
            local poly={}
            for k,v in ipairs(piece.path) do poly[k]=v+5 end
            extras[shot][piece.id]={kind=piece.id,poly=poly,pivot={piece.pivot[1]+5,piece.pivot[2]+5}}
        end
    end
end
return function(id,add)
    local spec,more=art[id],extras[id]
    local function extra(name,parent) return add(more[name],name,parent) end
    local function part(index,name,parent)
        local layer=spec.parts[index]
        return add(layer,name or layer.kind,parent)
    end
    if spec and spec.body then
        if id==11 then extra("dish") end
        if id==7 then part(1) end
        add({poly=spec.body,pivot={418,415}},"body")
        for k,v in ipairs(spec.parts) do
            if v.kind~="clock" then part(k,v.kind,v.kind~="console" and "body" or nil) end
        end
        if id==2 then extra("ribbon","body")
        elseif id==3 then extra("ear","body")
        elseif id==9 then extra("mane","body")
        elseif id==11 then add({pivot={599,308}},"wave","palm")
        elseif id==13 then extra("earring","body")
        elseif id==16 then extra("tongue","toto");extra("paw","toto") end
    elseif id==1 then
        part(1,"boat1");extra("boat2");part(2,"boat3");extra("boat4")
    elseif id==4 then
        -- The shield follows the shoulder but must draw after the pod.
        extra("mech");extra("fist","mech")
        extra("pod");extra("shield");extra("pier")
        add({pivot={0,0},lines=true},"rail","pier")
    elseif id==6 then
        extra("dish");extra("west");extra("east");part(1);part(2,"mast","island")
    elseif id==8 then
        extra("rim");part(1);extra("iris","eye");part(2);extra("road")
    elseif id==10 then
        extra("titan");part(1,"fist1","titan");part(2,"fist2","titan")
    elseif id==12 then
        add({pivot={0,0},lines=true},"cables")
        extra("bridge");extra("lift")
    elseif id==14 then
        extra("leftwing");extra("rightwing");extra("keeper");extra("hand","keeper")
    elseif id==15 then
        extra("escort");part(1);part(2);extra("wing","gull")
    end
end
