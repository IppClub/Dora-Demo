-- Rigged cut-paper scenes. Each cel has its own local hinge; moving a hand
-- also carries whatever is attached to it. All artwork stays in source pixels
-- until the outer panel applies its camera. Coordinates start at top left.
local D=require("Dora")
local K=require("STKit")
local Signals=require("STSignals")
local lightCues=require("STPulseFX")
local V,C,R=D.Vec2,D.Color,D.Rect
local sin,cos,min,max,pi=math.sin,math.cos,math.min,math.max,math.pi
local rig=require("STRig")
local sprites=require("STAtlas")
local backgrounds={[2]=1,[3]=2,[5]=3,[7]=4,[9]=5,[11]=6,[13]=7,[16]=8,
    [4]=9,[10]=10,[12]=11,[14]=12}
local function ease(t,a,b)
    local f=min(1,max(0,(t-a)/(b-a)))
    return f*f*(3-2*f)
end
local function hit(t,a,length)
    local s=(t-a)/length
    return s>0 and s<1 and sin(pi*s) or 0
end
local function taps(t)
    local k=Signals.knocks
    return hit(t,k[1]-.1,.2)+hit(t,k[2]-.09,.18)+hit(t,k[3]-.09,.18)
end
local Cel={}
Cel.__index=Cel
local function background(id)
    local bg=backgrounds[id]
    if bg then return "Plates",bg end
    return "Signal",id
end
function Cel.collectAssets(id,addAsset)
    local sheet,index=background(id)
    addAsset(K.art(sheet..math.ceil(index/4)))
    rig(id,function(layer)
        if layer.asset then addAsset(K.art(layer.asset))
        elseif layer.poly then addAsset(K.art("Cel"..id)) end
    end)
end
local function tile(file,index)
    local a=assert(D.Texture2D(K.art(file..math.ceil(index/4))))
    local w,h=a.width/2,math.floor(a.height/2)
    return a,R((index-1)%2*w,math.floor((index-1)%4/2)*h,w,h)
end
local function sprite(parent,texture,region)
    local s=D.Sprite(texture,region)
    s.size=D.Size(836,470)
    s.position=V(418,-235)
    parent:addChild(s)
    return s
end

-- The rail sits behind the lip of the dock. Narrow gradient strips keep
-- the lit upper edge smooth while the cabin moves through the openings.
local function drawRail(d)
    local function metal(x0,y0,x1,y1,w)
        local angle=math.atan(y1-y0,x1-x0)
        local n=V(-sin(angle),-cos(angle))
        local a,b=V(x0,-y0),V(x1,-y1)
        local lastA,lastB
        local function band(t,color)
            local p,q={a+n*t,C(color)},{b+n*t,C(color)}
            if lastA then d:drawVertices({lastA,lastB,q,p}) end
            lastA,lastB=p,q
        end
        band(-w-.65,0x00f3cf92)
        band(-w+.18,0xffe6c190)
        band(-.24*w,0xff704533)
        band(.62*w,0xff1a1622)
        band(w+.63,0x001a1622)
    end
    for i=0,8 do
        local x=322+i*28
        local base=342+x*.1
        metal(x,base+1,x+1,base-18,1.34)
    end
    metal(323,356.2,547,378.6,1.65)
    metal(323,365.5,547,387.9,.84)
end

local function add(self,layer,name,parent)
    local base=self.nodes[parent]
    local x,y=layer.pivot[1],layer.pivot[2]
    local root=K.node(base and base.sheet or self.root)
    local sheet=K.node(root)
    sheet.position=V(-x,y)
    -- Each sprite has straight-alpha coverage, including the hair tips.
    -- A procedural joint (the projected signal) carries light only.
    local ink
    if layer.lines then
        ink=K.canvas(sheet)
        if name=="rail" then
            root.order=-1
            drawRail(ink)
        end
    elseif layer.asset then
        ink=assert(D.Sprite(K.art(layer.asset)))
        ink.size=D.Size(layer.size,layer.size)
        ink.position=V(x+2,-y-3)
        sheet:addChild(ink)
    elseif layer.poly then
        local r=assert(sprites[self.id][name],name)
        local atlas=assert(D.Texture2D(K.art("Cel"..self.id)))
        ink=D.Sprite(atlas,R(r[1],r[2],r[3],r[4]))
        local scale=r[7] or 1
        local w,h=r[3]/scale,r[4]/scale
        if scale~=1 then ink.size=D.Size(w,h) end
        ink.position=V(r[5]+w/2,-r[6]-h/2)
        sheet:addChild(ink)
    end
    local joint={node=root,sheet=sheet,art=ink,x=x,y=y,data=layer}
    self.nodes[name]=joint
    root.position=V(x,-y)
    return joint
end

function Cel.new(parent,id)
    local self=setmetatable({root=K.node(parent),id=id,nodes={}},Cel)
    self.back=sprite(self.root,tile(background(id)))
    rig(id,function(layer,name,parentName) add(self,layer,name,parentName) end)
    -- Keep the light source on its moving object, even in close-ups.
    local ink={}
    self.ink=ink
    self.fx=function(name)
        name=name or "front"
        if not ink[name] then
            local g=K.canvas(name=="front" and self.root or self.nodes[name].sheet)
            g.position=V(5,-5)
            ink[name]=g
        end
        return ink[name]
    end
    return self
end

local function pose(j,dx,dy,a,s)
    j.node.position=V(j.x+dx,-j.y-dy)
    j.node.angle=a or 0
    if s then j.node.scaleX,j.node.scaleY=s,s end
end
-- Resolve the wire in the torso sheet. The plug belongs to the stationary
-- foreground, while the two loose ends belong to different rotating gloves.
local function pin(j,x,y,inverse)
    local a=math.rad(j.node.angle)
    local c,s=cos(a),sin(a)
    local p=j.node.position
    if inverse then
        local u,v=(x-p.x)/j.node.scaleX,(y+p.y)/j.node.scaleY
        return j.x+u*c+v*s,j.y-u*s+v*c
    end
    local u,v=(x-j.x)*j.node.scaleX,(y-j.y)*j.node.scaleY
    return p.x+u*c-v*s,-p.y+u*s+v*c
end
-- A continuous, shaded strip. The two copper tips meet at the same pin
-- as the timed flash, without per-segment edges showing in close-ups.
local function braid(d,x,y,bx,by,bend,lit)
    local gold=lit and 0xff9bff51 or 0xfff0a935
    local palette={0x00633818,0xff854725,gold,0xfffff7ba,gold,0x00633818}
    local widths={-2.5,-1.7,-1,.5,1.36,2.15}
    local last
    for i=0,12 do
        local u=i/12
        local px=x+(bx-x)*u-5
        local py=5-y-(by-y)*u+sin(pi*u)*bend
        local row={}
        for k,w in ipairs(widths) do
            row[k]={V(px,py+w),C(palette[k])}
            if last and k>1 then d:drawVertices({last[k-1],last[k],row[k],row[k-1]}) end
        end
        last=row
    end
end

-- Continue the narrow lines painted across the lift all the way to the
-- edge of the panel. Cropping vertical strips out of the source cel
-- would drag bright window fragments through the clouds as the car moves.
local function rigging(j,climb)
    local d=j.cables.art
    d:clear()
    local function ropes(topX,topY,endX,endY,gap)
        for i=0,1 do
            local a,b=V(topX+i*gap,-topY),V(endX+i*gap,-endY)
            d:drawSegment(a,b,2,C(0xff0b1625))
            d:drawSegment(a+V(1,0),b+V(1,0),.57,C(0xff64a4be))
        end
    end
    local drift=-climb*.1
    ropes(383,-18,378+drift,63+climb,11)
    ropes(407,-18,399+drift,91+climb,10)
    ropes(453,-18,443+drift,84+climb,12)
    ropes(496,-18,484+drift,72+climb,11)
    ropes(398+drift,347+climb,383,480,6)
    ropes(415+drift,347+climb,403,480,7)
end

function Cel:update(t,f,beat,phase)
    local n,j=self.id,self.nodes
    for _,brush in pairs(self.ink) do brush:clear() end
    local wind=sin(t*2.8+phase)
    local wave=sin(t*1.8+phase)
    local q=taps(t)
    local arrive=ease(t,.05,.92)
    local breath=sin(t*2.4)
    if backgrounds[n] then
        self.back.scaleX,self.back.scaleY=1.12,1.12
        self.back.position=V(418+20*(f-.5)+4*wave,-235+6*wave)
    end
    if j.body then
        local lean=(beat%2==1 and 1 or -1)*(1-arrive)
        pose(j.body,lean*7+wave*1.5,2.8*breath,lean*.52+.18*wave,1.025)
    end
    if n==1 then
        for i=1,4 do
            local boat=j["boat"..i]
            local value=sin(t*3+i*1.5)
            pose(boat,(i-2.5)*f,1.5*value,value*1.3,1.12)
        end
    elseif n==2 then
        local press=beat==3 and q or beat==5 and hit(t,Signals.knocks[1]-.1,.2) or 0
        pose(j.hand,6*(1-arrive)-press*3,15*(1-arrive)+1.4*wind,3*(arrive-1)+press*1.4)
        pose(j.ribbon,-1,wind*2,wind*1.3)
    elseif n==3 then
        local punch=beat==2 and q or beat==3 and arrive or 0
        pose(j.paw,18*(1-punch),11*(1-punch),-2.3+2.65*punch)
        local perk=beat==1 and hit(t,.12,.94) or punch
        pose(j.ear,0,-4*perk,1.8*wind-5*perk,1.03)
    elseif n==4 then
        local defend=beat==6 and ease(t,.08,.56) or arrive*.44
        pose(j.mech,-5*(1-arrive),2.4*wave,-.62*wave)
        pose(j.fist,-1,-1.7*defend,-1.3*defend,1.02)
        pose(j.pod,1.2*wave,5*sin(t*3),.68*wind)
        -- Follow the shoulder in world space without nesting the shield
        -- behind the independent rescue pod in the draw tree.
        local shield=j.shield
        local u,v=pin(j.mech,shield.x-15*defend,shield.y-7*defend)
        pose(shield,u-shield.x,v-shield.y,j.mech.node.angle-3.5*defend,1+.036*defend)
        pose(j.pier,0,.8*wave,.09*wave)
    elseif n==5 then
        local weld=beat==3 and ease(t,.24,Signals.weld) or .25*arrive
        local amount=beat<=3 and 1-weld or 0
        pose(j.left,-9*amount,-4*amount,-1.4*amount)
        pose(j.right,13*amount,8*amount,-1.9*amount)
        local d=self.fx("body")
        local x0,y0=pin(j.body,277,359,true)
        local x1,y1=pin(j.left,344,336)
        local x2,y2=pin(j.right,378,338)
        braid(d,x0,y0,x1,y1,6+amount*2,amount==0)
        braid(d,x2,y2,x1+24*amount,y1+13*amount,1.5-amount*3,amount==0)
    elseif n==6 then
        pose(j.dish,0,0,1.55*wave,1.05)
        pose(j.west,-1,1,.2*wind,1.02);pose(j.east,1,0,-.27*wind,1.018)
        pose(j.island,-2*wave,1,.3*wave,1.025);pose(j.mast,0,0,.68*wind)
    elseif n==7 then
        local seek=ease(t,.10,.69)
        pose(j.clock,0,0,t*12+seek*26,1.015)
        pose(j.dial,6-9*seek,2-4*seek,-1+seek)
        pose(j.key,0,0,4.7*wind)
    elseif n==8 then
        pose(j.rim,0,-1,0,1.014)
        pose(j.eye,0,-2*wave,.9*wave,1.045)
        pose(j.iris,5*wind,0,0,1.12)
        pose(j.beam,0,0,4*wave)
        pose(j.road,0,1.5*f,0,1.015)
    elseif n==9 then
        pose(j.grip,0,1.8*arrive,arrive*.77,1.012)
        pose(j.mane,0,0,wind*1.7,1.03)
    elseif n==10 then
        pose(j.titan,0,11*(1-arrive)+4*wave,0,1+.035*arrive)
        pose(j.fist1,-7*arrive,4*wave,-3*arrive,1.035+.09*arrive)
        pose(j.fist2,5*arrive,-6*wave,3*arrive,1.04+.07*arrive)
    elseif n==11 then
        pose(j.dish,0,0,-10*wave)
        pose(j.palm,0,-5*arrive,-4.3*arrive)
        pose(j.wave,0,-12-1.6*wind,0,1+.025*wind)
    elseif n==12 then
        local climb=78*(.55-f)+17*(1-arrive)
        pose(j.lift,-climb*.1,climb,.24*wave)
        pose(j.bridge,3,8*f,0,1.13)
        rigging(j,climb)
    elseif n==13 then
        local pull=beat>=5 and ease(t,.18,.61) or .28*arrive
        pose(j.lever,-2*pull,3*pull,-2*pull)
        pose(j.earring,0,0,4*wind)
    elseif n==14 then
        local rise=8*wave
        local open=6*(1-arrive)-2*wave
        pose(j.leftwing,0,rise,-open,1.055)
        pose(j.rightwing,0,rise,open,1.055)
        pose(j.keeper,0,rise,.36*wind)
        pose(j.hand,0,0,4*wave,1.035)
    elseif n==15 then
        pose(j.escort,-1,1.5*wave,.43*wind,1.07)
        pose(j.boat,2.5*wave,2*wind,.68*wind,1.035)
        pose(j.gull,1.5*wave,2*wind,1.2*wind,1.06)
        pose(j.wing,0,0,wind*2.1)
    elseif n==16 then
        local reply=beat==6 and q or hit(t,.3,.68)
        pose(j.toto,-7*reply,-5*reply+2*breath,1.53*reply)
        pose(j.tongue,-3*reply,0,2.7*reply,1.04)
        pose(j.paw,-3,3*wind,.88*wind)
    end
    lightCues(n,beat,t,f,self.fx)
end
return Cel
