-- Shared walkable footprint for simulation, route planning and radar.
-- Rectangle bounds (min x, min z, max x, max z) are inclusive. The GLBs
-- extend slightly beyond this path for raised kerbs and the pilots' feet.
local Terrain={}
local min,max,sqrt=math.min,math.max,math.sqrt
local pad={radius=26.7}
local cross={
    model="Junction", radius=42,
    rects={
        {-11,-11,11,11}, {-5,-40,5,40}, {-40,-5,40,5},
        {-11,-40,11,-22}, {22,-11,40,11}, {-11,22,11,40}, {-40,-11,-22,11},
    },
    stations={{0,-30},{31,0},{-31,0},{0,30},{0,0}},
    portals={{0,0},{0,-8},{8,0},{0,8},{-8,0},{0,-25},{25,0},{0,25},{-25,0}},
    gates={{0,-36},{36,0},{0,36},{-36,0},{-6,-32},{32,-6},{6,32},{-32,6}},
}
local circuit={
    model="Circuit",radius=46,
    rects={
        {-35,-28,-22,28},{22,-28,35,28},
        {-35,-28,35,-17},{-35,-7,35,7},{-35,17,35,28},
    },
    stations={{0,-22},{28,0},{0,22},{-28,0}},
    portals={{-27,-22},{27,-22},{-27,0},{27,0},{-27,22},{27,22}},
    gates={{-28,-22},{27,0},{-10,22},{28,-22},{-27,0},{10,-22},{28,22},{-28,22}},
}

function Terrain.get(mission)
    local id=mission and mission.id
    if id==3 or id==6 then return cross end
    if id==4 or id==7 then return circuit end
    return pad
end

function Terrain.station(map,wave)
    if not map.stations then return 0,0 end
    local pos=map.stations[(wave-1)%#map.stations+1]
    return pos[1],pos[2]
end

function Terrain.spawn(map,serial,wave)
    local pos=map.gates[(serial+wave*3-1)%#map.gates+1]
    local a=serial*2.39996
    return pos[1]+math.cos(a)*3,pos[2]+math.sin(a)*3
end

function Terrain.project(map,x,z,radius)
    if not map.rects then
        local r=radius or 24.7
        local length=sqrt(x*x+z*z)
        if length>r then return x*r/length,z*r/length end
        return x,z
    end
    local best,px,pz=math.huge,x,z
    for _,r in ipairs(map.rects) do
        local a,b=min(r[3],max(r[1],x)),min(r[4],max(r[2],z))
        local d=(a-x)^2+(b-z)^2
        if d==0 then return x,z end
        if d<best then best,px,pz=d,a,b end
    end
    return px,pz
end

function Terrain.clamp(map,e,radius)
    e.x,e.z=Terrain.project(map,e.x,e.z,radius)
end

-- Clip the segment against all road rectangles and merge the covered
-- intervals from 0. A clear path has no gap anywhere in [0,1].
function Terrain.clear(map,x,z,tx,tz)
    if not map.rects then return true end
    local dx,dz=tx-x,tz-z
    local endAt=0
    for i=1,#map.rects do
        local before=endAt
        for _,r in ipairs(map.rects) do
            local lo,hi=0,1
            if dx>0 then lo,hi=(r[1]-x)/dx,(r[3]-x)/dx
            elseif dx<0 then lo,hi=(r[3]-x)/dx,(r[1]-x)/dx
            elseif x<r[1] or x>r[3] then hi=-1 end
            if dz>0 then lo,hi=max(lo,(r[2]-z)/dz),min(hi,(r[4]-z)/dz)
            elseif dz<0 then lo,hi=max(lo,(r[4]-z)/dz),min(hi,(r[2]-z)/dz)
            elseif z<r[2] or z>r[4] then hi=-1 end
            if lo<=endAt+1e-7 and hi>endAt then
                if hi>=1-1e-7 then return true end
                endAt=hi
            end
        end
        if before==endAt then break end
    end
    return false
end

-- Only the player or a rescue pod can be targeted. Solve the small
-- visibility graph once per layout and share each target's remaining costs.
local function paths(map)
    local p=map.portals
    local d={}
    for i,a in ipairs(p) do
        d[i]={}
        for j,b in ipairs(p) do
            d[i][j]=Terrain.clear(map,a[1],a[2],b[1],b[2])
                and sqrt((a[1]-b[1])^2+(a[2]-b[2])^2) or math.huge
        end
    end
    for k=1,#p do
        for i=1,#p do
            for j=1,#p do d[i][j]=min(d[i][j],d[i][k]+d[k][j]) end
        end
    end
    return d
end

local function costs(map,target)
    local x,z=target.x,target.z
    local cache=target.route
    if cache and cache.map==map and cache.x==x and cache.z==z then return cache end
    cache=cache or {}
    cache.map,cache.x,cache.z=map,x,z
    target.route=cache
    for i=1,#map.portals do cache[i]=math.huge end
    for j,b in ipairs(map.portals) do
        if Terrain.clear(map,b[1],b[2],x,z) then
            local tail=sqrt((x-b[1])^2+(z-b[2])^2)
            for i=1,#map.portals do cache[i]=min(cache[i],map.dist[i][j]+tail) end
        end
    end
    return cache
end
cross.dist=paths(cross)
circuit.dist=paths(circuit)

function Terrain.aim(map,e,target)
    local x,z=e.x,e.z
    if Terrain.clear(map,x,z,target.x,target.z) then return target.x,target.z end
    local cost=costs(map,target)
    local best,bx,bz=math.huge,target.x,target.z
    for i,v in ipairs(map.portals) do
        local d=sqrt((x-v[1])^2+(z-v[2])^2)
        if d>.12 and d+cost[i]<best and Terrain.clear(map,x,z,v[1],v[2]) then
            best,bx,bz=d+cost[i],v[1],v[2]
        end
    end
    return bx,bz
end

return Terrain
