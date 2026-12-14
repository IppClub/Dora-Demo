"""Build the dispatch canopy and its yard equipment for Ember Run."""

import math
from PIL import Image, ImageDraw, ImageFilter, ImageFont
import numpy as np
from facility import ART, OUT, PRODUCTION_FACILITY, Mesh, mat, materials, road

FONT = ART/"BarlowCondensed-SemiBoldItalic.ttf"


def stencilled_panels(mats):
    """Painted aluminum signage with edge wear baked into its base color."""
    layouts = {
        "dispatch": (512,192,("KESTREL", "DISPATCH BAY / 04"), (88,125,132)),
        "landing": (512,192,("FLOODWAY", "LAUNCH CORRIDOR"), (101,107,109)),
        "voltage": (384,256,("HIGH VOLTAGE", "AUTHORIZED SERVICE ONLY"), (127,86,43)),
    }
    for key,(width,height,lines,paint) in layouts.items():
        image = Image.new("RGB",(width,height),paint)
        draw = ImageDraw.Draw(image)
        draw.rectangle((7,7,width-8,height-8),fill=(28,38,42),outline=(181,174,140),width=3)
        draw.rectangle((19,21,25,height-22),fill=(199,112,44))
        draw.text((41,13),lines[0],font=ImageFont.truetype(str(FONT),height//2),fill=(218,214,191))
        draw.text((43,height*.64),lines[1],font=ImageFont.truetype(str(FONT),height//5),fill=(172,174,161))
        # Scuffs change paint at the edges and screw positions.
        for x in (13,width-15):
            for y in (13,height-15):
                draw.ellipse((x-3,y-3,x+3,y+3),fill=(181,171,142))
        path = OUT/(key.capitalize()+"Sign.png")
        image.save(path)
        mats[key] = mat(key,(.88,.88,.88),.08,.56,{"baseColorTexture":path})


def deck_markings(mats):
    """Worn in-world floor paint. The inlet numbers identify actual service openings."""
    rng = np.random.default_rng(42007)
    texture = Image.new("RGBA",(480,640))
    draw = ImageDraw.Draw(texture)
    draw.rectangle((14,13,465,626),outline=(194,159,102,205),width=14)
    draw.line((37,111,443,111),fill=(183,156,114,184),width=8)
    draw.text((46,20),"RESCUE",font=ImageFont.truetype(str(FONT),76),fill=(201,198,179,206))
    draw.text((48,127),"04",font=ImageFont.truetype(str(FONT),318),fill=(204,199,178,192))
    draw.polygon(((233,476),(320,566),(273,566),(273,601),(190,601),(190,566),(145,566)),
                 fill=(191,158,101,200))
    alpha = np.array(texture.getchannel("A"),dtype=np.float32)
    # Random fine aggregate opens holes in the paint, with broad scuffing in traffic lanes.
    grain = rng.random(alpha.shape)
    wear = np.array(Image.fromarray(rng.random((15,11),dtype=np.float32)).resize(
        texture.size,Image.Resampling.BICUBIC))
    alpha *= np.clip(.18+.85*grain+.38*wear,0,1)
    texture.putalpha(Image.fromarray(np.uint8(alpha)))
    path=OUT/"DispatchPaint.png"
    texture.save(path)
    mats["deck_marking"] = mat("Worn dispatch lane pigment",(1,1,1),0,.77,
                                {"baseColorTexture":path},blend=True)


def x_panel(mesh,key,x,y,s,w,h,side):
    a,b=-s+w/2,-s-w/2
    points=[(x,y-h/2,a),(x,y-h/2,b),(x,y+h/2,b),(x,y+h/2,a)]
    if side < 0:
        points.reverse()
        uv=[(0,0),(1,0),(1,1),(0,1)]
    else:
        uv=[(1,1),(0,1),(0,0),(1,0)]
    mesh.face(key,points,uv)


def canopy(mats):
    mesh = Mesh(lambda p: road(-p[2],p[0],p[1]))
    for side in (-1,1):
        x=side*19.3
        # Foundation benches and catwalks integrated with the floodway's rails.
        mesh.box("concrete",x,-2.8,-8,7.4,5.6,79,.56)
        mesh.box("black",side*18.2,.55,-6,4.2,.65,73,.13)
        mesh.box("steel",side*17.05,.92,-6,.10,.11,73)
        mesh.box("steel",side*17.05,1.42,-6,.12,.13,73)
        for s in range(-39,34,3):
            mesh.box("steel",side*17.05,1.16,-s,.10,1.06,.13)
        for s in (-31,-15,7,27):
            mesh.box("concrete",side*20.1,1.9,-s,4.6,4.6,4.3,.31)
            mesh.box("darker",side*20.1,2.9,-s,4.85,.36,4.55,.13)
            mesh.box("steel",x,6.65,-s,1.31,10.6,1.64,.22)
            mesh.box("black",x,9.15,-s,1.66,1.55,2.1,.24)
            mesh.bar("steel",(x,6.5,-s),(side*14.9,10.25,-s),.20)
            mesh.box("copper",side*18.59,4.22,-s,.10,1.5,.86)
            mesh.box("white",side*18.40,7.48,-s,.09,.2,.54)
        # Long bundled steam and electrical services.
        for y,r,material in ((2.15,.46,"copper"),(3.01,.42,"steel"),(9.65,.26,"black"),(10.32,.40,"black")):
            for s in range(-36,41,4):
                mesh.tube(material,(x,y,-s),(x,y,-s-4),r,12)
                if s%8==4:
                    mesh.tube("steel",(x,y,-s-.19),(x,y,-s-.51),r*1.14,12)
        for s in (-21,2,19):
            mesh.box("darker",side*23.4,3.1,-s,4.5,7.01,8.2,.43)
            mesh.box("black",side*21.01,3.08,-s,.29,6.35,7.54,.10)
            for n in range(8):
                mesh.box("steel",side*20.84,2.18+n*.49,-s,.22,.15,5.2)
            mesh.box("red",side*20.54,6.46,-s+.82,.12,.15,.24)
            mesh.box("amber",side*20.54,6.46,-s-.82,.12,.15,.24)
            if s!=19:
                x_panel(mesh,"voltage",side*20.66,4.35,s,2.6,1.22,-side)
        # Low side canopy catches wet highlights without closing the sky off.
        for s in range(-33,34,4):
            mesh.box("darker",side*21.7,11.37,-s,10.75,.24,4.0)
            mesh.box("steel",side*16.42,11.22,-s,.4,.53,4.0,.14)
        for s in (-16,0,16):
            mesh.box("black",side*17.1,10.89,-s,.58,.39,4.15,.09)
            mesh.box("amber",side*17.1,10.64,-s,.19,.08,3.52)
            mesh.box("white",side*16.2,9.78,-s,.1,.21,1.05)

    for s in (-31,-15,7,27):
        for y in (10.7,12.22):
            mesh.bar("steel",(-19.4,y,-s),(19.4,y,-s),.28)
        for x in range(-18,18,3):
            mesh.bar("steel",(x,10.7,-s),(x+1.5,12.22,-s),.14)
            mesh.bar("black",(x+1.5,12.22,-s),(x+3,10.7,-s),.13)
        for x in (-12,-6,0,6,12):
            mesh.box("black",x,10.50,-s,1.16,.42,.66,.11)
            mesh.box("white",x,10.25,-s,.86,.11,.28)

    # The face of the dispatch cantilever occupies the near right side of shot.
    mesh.box("black",10.2,7.96,-14.1,7.10,2.65,.84,.24)
    mesh.face("dispatch",[(6.85,6.84,-13.66),(13.55,6.84,-13.66),
                           (13.55,9.10,-13.66),(6.85,9.10,-13.66)],[(0,1),(1,1),(1,0),(0,0)])
    for x in (7.1,13.25):
        mesh.tube("steel",(x,9.18,-14.12),(x,10.66,-14.12),.09,8)
    for s in (-9,24):
        for x in (-7.35,7.35):
            mesh.box("paint",x,.023,-s,.20,.026,4.2)
            mesh.box("black",x,.033,-s,.065,.021,3.83)
    for x,s in ((-9.1,11.5),(9.1,29.7)):
        z=-s
        mesh.face("deck_marking",[(x-2.76,.026,z+4.45),(x+2.76,.026,z+4.45),
                                  (x+2.76,.026,z-4.45),(x-2.76,.026,z-4.45)],
                 [(0,1),(1,1),(1,0),(0,0)])
    mesh.write("Dispatch",mats)


def intake_footing(mesh, x, station):
    material = "darker"
    top = .2
    footing = Mesh()
    footing.box(material,x,-7,-station,13,14.4,13,1.1)
    vertices = footing.parts[material]
    for i in range(0,len(vertices),3):
        triangle = vertices[i:i+3]
        if any(not math.isclose(v[1],top) for v in triangle):
            mesh.face(material,[v[:3] for v in triangle],[v[6:8] for v in triangle],
                      uv1=[(1,0)]*3)

    # The inner edge tucks just underneath the pier. The existing bevel and
    # rim stay fully lit as the tight contact under the pier softens outward.
    rings = []
    for half_x,half_z,light in ((3.94,4.44,.43),(4.64,5.43,.83),(5.4,6.5,1)):
        rect = [(x-half_x,top,-station+half_z),(x+half_x,top,-station+half_z),
                (x+half_x,top,-station-half_z),(x-half_x,top,-station-half_z)]
        rings.append((rect,light))
    for (inner,dark),(outer,light) in zip(rings,rings[1:]):
        for i in range(4):
            j = (i+1)%4
            mesh.face(material,[outer[i],outer[j],inner[j],inner[i]],
                      uv=[(p[0]/3.2,p[2]/3.2) for p in (outer[i],outer[j],inner[j],inner[i])],
                      uv1=[(light,0),(light,0),(dark,0),(dark,0)])


def intake_zinc_base(source):
    """Retain the steel scan's weathering under a pale, cool zinc coating."""
    size = 512
    padding = 64
    with Image.open(source) as image:
        scan = image.convert("L").resize((size,size),Image.Resampling.LANCZOS)
    padded = Image.fromarray(np.pad(np.asarray(scan),padding,mode="wrap"))
    region = (padding,padding,padding+size,padding+size)
    fine = np.asarray(padded.filter(ImageFilter.GaussianBlur(2)).crop(region),dtype=np.float32)
    broad = np.asarray(padded.filter(ImageFilter.GaussianBlur(19)).crop(region),dtype=np.float32)
    middle = np.median(broad)
    patina = np.clip((middle-fine-7)/26,0,1)
    zinc = 134+1.50*(broad-middle)+.55*(fine-broad)+.20*(np.asarray(scan)-fine)-25*patina**1.4
    rgb = np.stack((zinc-5+5*patina,zinc,zinc+4-7*patina),axis=-1)
    path = OUT/"Maps"/"IntakeZinc-Base.jpg"
    Image.fromarray(np.rint(np.clip(rgb,72,166)).astype(np.uint8)).save(
        path,quality=88,subsampling=0,optimize=True)
    return path


def intake(mats):
    mesh=Mesh(lambda p:road(-p[2],p[0],p[1]))
    # A coastal travelling gantry and twin screened intake towers.
    for side in (-1,1):
        for s in (141,176,222):
            x=side*(29 if s!=176 else 36)
            intake_footing(mesh,x,s)
            mesh.box("concrete",x,12,-s,8,31,9,.72)
            mesh.box("black",x,11.6,-s+4.61,6.85,19.8,.46,.33)
            for n in range(15):
                mesh.box("steel",x,3.11+n*1.16,-s+4.96,6.7,.11,.27)
            mesh.box("copper",x,24,-s,9.3,.65,10.67,.18)
            mesh.box("red",x,28,-s,.44,.49,.47)
        x=side*28
        mesh.tube("steel",(x,19,-142),(x,19,-219),1.15,16)
        mesh.tube("copper",(x,17,-142),(x,17,-219),.43,12)
    z=-188
    for y in (18.8,22.7):
        for dz in (-1.9,1.9):
            mesh.bar("steel",(-31,y,z+dz),(31,y,z+dz),.46)
    for x in range(-30,30,5):
        for dz in (-1.9,1.9):
            mesh.bar("copper",(x,18.8,z+dz),(x+2.5,22.7,z+dz),.25)
            mesh.bar("steel",(x+2.5,22.7,z+dz),(x+5,18.8,z+dz),.25)
        mesh.bar("black",(x,18.8,z-1.9),(x,18.8,z+1.9),.18)
    for side in (-1,1):
        x=side*22.8
        mesh.box("steel",x,8.9,z,2.5,20.0,3.3,.30)
        mesh.bar("black",(x,2.7,z),(side*30,18.5,z),.38)
        mesh.box("copper",x,7.9,z+1.72,1.9,.8,.19)
    mesh.box("black",0,18.65,z+2,7.3,2.55,.53,.18)
    mesh.face("landing",[(-3.4,17.52,z+2.29),(3.4,17.52,z+2.29),
                        (3.4,19.78,z+2.29),(-3.4,19.78,z+2.29)],[(0,1),(1,1),(1,0),(0,0)])
    for x in (-14,-7,0,7,14):
        mesh.box("amber",x,18.28,z,1.27,.09,.32)
    mesh.parts["darker"] = [(*v[:8],0,0,v[8],v[8],v[8],1) for v in mesh.parts["darker"]]
    _, steel_maps = mats["steel"]
    zinc_maps = {**steel_maps,"baseColorTexture":intake_zinc_base(steel_maps["baseColorTexture"])}
    galvanized = mat("Weathered galvanized bridge steel",(1,1,1),.93,.48,zinc_maps)
    mesh.write("IntakeBridge",{**mats,"steel":galvanized})


def overflow(mats):
    """Spillway apron and a backlit sheet of falling water."""
    support=Mesh(lambda p:road(-p[2],p[0],p[1]))
    for side in (-1,1):
        x=33+side*5.25
        support.box("darker",x,7,-253,2.5,30,5.8,.28)
        support.box("concrete",x,22.8,-253,3.0,2.0,6.5,.22)
    support.box("darker",33,10.2,-255.8,11.15,29,.57,.22)
    support.box("concrete",33,23.4,-253,12.3,1.76,6.1,.38)
    support.box("steel",33,22.13,-249.95,10.5,.25,.79,.09)
    for x in (28.5,30,33,36,37.5):
        support.box("black",x,24.65,-252.28,.46,.54,.73,.055)
    support.write("OverflowApron",mats)
    width,height=256,768
    v,u=np.mgrid[0:1:complex(height),-1:1:complex(width)]
    rng=np.random.default_rng(88416)
    filament = rng.random(width)
    flow = filament[None,:]
    texture = np.zeros((height,width,4),dtype=np.uint8)
    body = np.clip(1-np.abs(u+(.045*v)*np.sin(14*v)),0,1)
    foam = np.clip(.53+.27*flow+.14*np.sin(133*u+7*v)+.12*np.sin(53*u-18*v),0,1)
    spread = np.clip(.58+.53*v,0,1)
    feather = np.minimum(1,body*body*(2.6+2.0*v))
    down = 1-np.clip((v-.86)*7.1,0,1)
    texture[:,:,0]=np.uint8(130+53*foam)
    texture[:,:,1]=np.uint8(154+52*foam)
    texture[:,:,2]=np.uint8(159+49*foam)
    texture[:,:,3]=np.uint8(188*foam*spread*feather*down)
    path=PRODUCTION_FACILITY / "Overflow.png"
    Image.fromarray(texture).save(path)
    m=Mesh()
    m.face("fall",[(-.50,-.5,0),(.50,-.5,0),(.46,.5,0),(-.46,.5,0)],
           [(0,1),(1,1),(1,0),(0,0)])
    m.write("Overflow",{"fall":mat("Aerated overflow water",(1,1,1),0,1,{"baseColorTexture":path},
                                            unlit=True,blend=True)},image=True)


def main():
    mats=materials()
    stencilled_panels(mats)
    deck_markings(mats)
    canopy(mats)
    intake(mats)
    overflow(mats)


if __name__=="__main__":
    main()
