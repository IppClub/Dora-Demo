"""Build the hydroelectric overhaul gallery in curved-route local coordinates.

Place ServiceDeck.glb at Route.place(node, 884, 0, 0). Local x is cross-track,
positive z faces approaching pilots. Geometry and original signage are authored
here. Concrete and tread maps are the project's shared Poly Haven PBR sources.
"""
import argparse
import math
import random
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

import facility
from facility import Mesh, mat, road

ART = Path(__file__).resolve().parents[1] / "Art"
OUT = ART / "ServiceDeck"
FONT = ART / "BarlowCondensed-SemiBoldItalic.ttf"
STATION = 884
HALF_LENGTH = 58


def local_frame(station):
    x0, y0, z0 = road(station)
    slope = 70/215*math.sin(station/215) + 30/121*math.cos(station/121)
    inv = 1/math.hypot(slope, 1.0)

    def transform(point):
        x, y, z = point
        dx, dy, dz = road(station-z, x, y)
        dx, dz = dx-x0, dz-z0
        return inv*(dx+slope*dz), dy-y0, inv*(dz-slope*dx)

    return transform


def texture_set(name):
    folder = ART / "Facility" / "Maps"
    return {
        "baseColorTexture": folder / f"{name}-Base.jpg",
        "normalTexture": folder / f"{name}-Normal.jpg",
        "metallicRoughnessTexture": folder / f"{name}-ORM.png",
        "occlusionTexture": folder / f"{name}-ORM.png",
    }


def paint_atlas():
    rng = np.random.default_rng(47)
    source = Image.open(ART / "Scans" / "Materials" / "Pier-Base.jpg").convert("L")
    cast = np.asarray(source.resize((512, 512), Image.Resampling.LANCZOS), dtype=np.float32)
    broad = np.asarray(Image.fromarray(rng.integers(0, 255, (16, 16), dtype=np.uint8))
                       .resize((512, 512), Image.Resampling.BICUBIC), dtype=np.float32)
    height = (cast-np.mean(cast))*.14 + (broad-127)*.022 + rng.normal(0, .6, cast.shape)
    wear = np.clip((height-1.0)/22.0, 0, 1)
    grey = np.clip(173 + height*2.4 + wear*29, 106, 223)
    base = np.stack((grey*.98, grey, grey*1.03), axis=2)
    dx = (np.roll(height, -1, axis=1)-np.roll(height, 1, axis=1))*.02
    dy = (np.roll(height, 1, axis=0)-np.roll(height, -1, axis=0))*.02
    vectors = np.stack((-dx, -dy, np.ones_like(dx)), axis=2)
    vectors /= np.linalg.norm(vectors, axis=2, keepdims=True)
    orm = np.stack((np.clip(241+height, 216, 255),
                    np.clip(145+broad*.20-height*2.0, 99, 207),
                    np.clip(86+146*wear, 69, 232)), axis=2)
    Image.fromarray(np.uint8(base)).save(OUT/"Enamel-Base.jpg", quality=93, subsampling=0)
    Image.fromarray(np.uint8(127.5 + 127.5*vectors)).save(OUT/"Enamel-Normal.jpg", quality=95, subsampling=0)
    Image.fromarray(np.uint8(orm)).save(OUT/"Enamel-ORM.png", optimize=True)
    paths = {"baseColorTexture": OUT/"Enamel-Base.jpg",
             "normalTexture": OUT/"Enamel-Normal.jpg",
             "metallicRoughnessTexture": OUT/"Enamel-ORM.png"}
    paths["occlusionTexture"] = paths["metallicRoughnessTexture"]
    return paths


def stencil_atlas():
    width, height = 1024, 1024
    sheet = Image.new("RGB", (width, height), "#161c20")
    draw = ImageDraw.Draw(sheet)
    titles = (("S3", "OVERHAUL GALLERY", "AUTHORIZED MAINTENANCE"),
              ("G-02", "HYDRO GENERATOR", "COOLANT SUPPLY / RETURN"),
              ("T-04", "COOLING BANK", "THERMAL MONITORING"),
              ("06", "TRANSFER CRANE", "CLEAR WORKING ENVELOPE"),
              ("EAST", "CONTROL GALLERY", "AUTOMATED TRANSIT LANE"),
              ("BAY", "SERVICE ACCESS", "KEEP CLEAR"))
    ids = ("Hall", "Generator", "Transformer", "Crane", "Gallery", "Access")
    tiles = {}
    random_marks = random.Random(13)
    for i, (number, title, secondary) in enumerate(titles):
        x, y = (i%2)*512, (i//2)*336
        draw.rounded_rectangle((x+8,y+8,x+504,y+328),radius=13,fill="#233039",outline="#808987",width=3)
        accent = "#d4a24c" if i in (0,3,5) else "#86cec5"
        draw.rectangle((x+21,y+24,x+30,y+310),fill=accent)
        draw.text((x+53,y+23),number,font=ImageFont.truetype(str(FONT),135),fill="#ebead9")
        draw.text((x+57,y+188),title,font=ImageFont.truetype(str(FONT),43),fill="#e8e9db")
        draw.text((x+57,y+245),secondary,font=ImageFont.truetype(str(FONT),26),fill="#a4aeae")
        for point in ((x+476,y+34),(x+476,y+303)):
            draw.ellipse((point[0]-4,point[1]-4,point[0]+4,point[1]+4),fill="#929185")
        for _ in range(170):
            px, py = random_marks.randint(x+33,x+491), random_marks.randint(y+21,y+314)
            draw.line((px,py,px+random_marks.choice((0,1,2)),py),fill="#435050")
        tiles[ids[i]] = ((x+4)/width,(y+4)/height,(x+508)/width,(y+332)/height)
    sheet.save(OUT/"Wayfinding.jpg", quality=94, subsampling=0)
    return tiles


def materials():
    enamel = paint_atlas()
    concrete = texture_set("Pier")
    step = texture_set("Steel")
    return {
        "concrete": mat("Watermarked structural concrete",(.43,.49,.50),.0,.82,concrete),
        "junction": mat("Darker precast joints",(.23,.27,.28),.0,.83,concrete),
        "stripe": mat("Worn safety ochre",(.91,.54,.125),.8,.76,enamel),
        "cream": mat("Old ivory enamel",(.77,.71,.55),.61,.71,enamel),
        "teal": mat("Oxide green generator enamel",(.184,.35,.35),.81,.67,enamel),
        "blue": mat("Transformer slate enamel",(.26,.40,.47),.82,.65,enamel),
        "orange": mat("Safety orange enamel",(.8,.235,.072),.8,.70,enamel),
        "grey": mat("Steel tool casing",(.48,.52,.50),.9,.59,enamel),
        "tread": mat("Worn maintenance diamond plate",(.53,.57,.54),.9,.88,step),
        "alu": mat("Satin machined alloy",(.37,.41,.42),.89,.39),
        "steel": mat("Tempered oxidized steel",(.148,.176,.18),.87,.54),
        "black": mat("Blackened industrial chassis",(.045,.054,.058),.66,.68),
        "rubber": mat("Braided hydraulic jacket",(.025,.032,.032),.02,.79),
        "glaze": mat("Coffee brown ceramic feedthroughs",(.37,.18,.079),.0,.22),
        "window": mat("Frosted sightglass",(.13,.25,.25),.04,.34,emission=(.32,.57,.58,.42)),
        "cyan": mat("Cold gas-discharge lamps",(.18,.56,.69),.0,.46,emission=(.31,.80,1,2.3)),
        "lamp": mat("Task light lenses",(.75,.82,.82),.0,.42,emission=(.62,.9,1,2.4)),
        "amber": mat("Overhaul bay warning lamp",(.78,.26,.035),.0,.47,emission=(1,.48,.09,2.5)),
        "red": mat("Shutdown signal glass",(.69,.033,.02),.0,.37,emission=(1,.045,.016,1.65)),
        "sign": mat("Baked facility wayfinding",(.9,.9,.88),.0,.79,
                    {"baseColorTexture": OUT/"Wayfinding.jpg"},
                    emission=(.16,.20,.20,.15)),
    }


def plate(mesh, tile, center, width, height, facing="+z"):
    x,y,z = center
    half_w, half_h = width*.5, height*.5
    dx, dz = {"-x": (0,1), "+x": (0,-1), "+z": (1,0)}[facing]
    quad = [
        (x+u*half_w*dx,y+v*half_h,z+u*half_w*dz)
        for u,v in ((-1,-1),(1,-1),(1,1),(-1,1))
    ]
    u0,v0,u1,v1 = tile
    mesh.face("sign",quad,[(u0,v1),(u1,v1),(u1,v0),(u0,v0)])


def shell(mesh, material, x, z, profile, sides=32, cap=True):
    rings = []
    for y,radius in profile:
        rings.append([(x+radius*math.cos(i*math.tau/sides),y,z+radius*math.sin(i*math.tau/sides))
                      for i in range(sides)])
    for index,(a,b) in enumerate(zip(rings,rings[1:])):
        y0,r0 = profile[index]
        y1,r1 = profile[index+1]
        for i in range(sides):
            j = (i+1)%sides
            u,v = [(r0+r1)*.5*k*math.tau/sides/1.6 for k in (i,i+1)]
            mesh.face(material,[a[i],b[i],b[j],a[j]],[(u,y0/1.6),(u,y1/1.6),
                      (v,y1/1.6),(v,y0/1.6)])
    if cap:
        mesh.face(material,rings[0])
        mesh.face(material,rings[-1][::-1])


def walkway(mesh, side, y, z, length, outer=30.5, inside=18.1):
    cx = side*(inside+outer)*.5
    mesh.box("black",cx,y-.16,z,outer-inside,.42,length)
    mesh.box("tread",cx,y+.11,z,outer-inside,.13,length)
    inner = side*inside
    mesh.box("stripe",inner,y+.14,z,.22,.12,length)
    for height, thickness in ((.34,.12),(.96,.085),(1.54,.12)):
        mesh.box("steel",inner,y+height,z,.11,thickness,length)
    for offset in np.arange(-length*.5+1,length*.5,3.7):
        mesh.box("steel",inner,y+.79,z+offset,.13,1.55,.17)
        mesh.box("steel",inner,y+.13,z+offset,.27,.18,.31)
        mesh.bar("steel",(side*(inside+.45),y-.4,z+offset),
                 (side*outer,y-2.55,z+offset),.14)


def stair(mesh, side, z0, y0, levels=22):
    x = side*30
    for i in range(levels):
        y,z = y0+.29*i,z0+.47*i
        mesh.box("tread",x,y,z,2.22,.14,.50)
        if i in (0,levels-1):
            mesh.box("stripe",x,y+.071,z+.23,2.12,.012,.04)
    for offset in (-1.17,1.17):
        rail = x+offset
        for dy,r in ((-.22,.19),(.79,.052),(1.50,.056)):
            mesh.tube("steel",(rail,y0+dy,z0-.45),(rail,y0+dy+.29*(levels-1),z0+.47*levels),r,8)
        for i in range(0,levels,4):
            mesh.box("steel",rail,y0+.29*i+.67,z0+.47*i,.094,1.36,.11)


def hall(mesh, signs):
    for side in (-1,1):
        x=side*35.3
        mesh.box("concrete",x,5.9,0,2.4,14.5,HALF_LENGTH*2)
        mesh.box("junction",x,20.25,0,2.4,8.25,HALF_LENGTH*2)
        mesh.box("concrete",side*26,-.5,0,17.6,1.0,HALF_LENGTH*2)
        mesh.box("grey",side*33.2,18.0,0,.65,1.08,HALF_LENGTH*2)
        mesh.box("stripe",side*33.35,18.62,0,.31,.15,HALF_LENGTH*2)
        for z in range(-52,56,13):
            mesh.box("concrete",side*33.3,8.2,z,3.2,18.8,2.76,.20)
            mesh.box("grey",side*32.0,16.2,z,4.2,1.2,3.3,.19)
            mesh.box("steel",side*34.12,15.9,z-5.6,.26,3.2,8.55)
            for j in range(4):
                zz=z-9.3+j*2.1
                mesh.box("window",side*33.97,15.9,zz,.14,2.77,1.91)
                mesh.box("black",side*33.87,15.86,zz,.13,.065,1.93)
            mesh.box("junction",side*19.2,4.1,z,1.6,8.2,1.38,.19)
            mesh.box("stripe",side*18.31,1.03,z,.13,.96,1.17)
            mesh.box("steel",side*19.12,7.86,z,2.27,.34,2.24,.13)
            mesh.box("black",side*18.30,5.36,z,.55,.71,3.18,.14)
            mesh.box("lamp",side*17.98,5.27,z,.12,.18,2.68)
            mesh.box("rubber",side*18.73,4.16,z-.52,.085,1.85,.10)
        for z,length in ((-42,28),(4,35),(43,28)):
            walkway(mesh,side,8.34,z,length)
        stair(mesh,side,27,1.38)
        stair(mesh,side,-28,1.38)
        cable_x=side*29.6
        mesh.box("black",cable_x,12.22,0,1.4,.3,110)
        for offset in (-.52,-.28,-.05,.19,.44):
            mesh.tube("rubber",(cable_x+offset,12.56,54),(cable_x+offset,12.56,-54),.088,8)
        for z in range(-50,51,3):
            mesh.box("steel",cable_x,12.40,z,1.62,.11,.15)
        plate(mesh,signs["Gallery"],(side*19.1,10.86,38),4.2,2.3,"-x" if side>0 else "+x")
        plate(mesh,signs["Access"],(side*19.88,2.19,-44),2.5,1.5,"-x" if side>0 else "+x")

    for z in range(-52,56,13):
        mesh.bar("grey",(-35,18.9,z),(-19,22.7,z),.43)
        mesh.bar("grey",(-19,22.7,z),(0,24.1,z),.47)
        mesh.bar("grey",(0,24.1,z),(19,22.7,z),.47)
        mesh.bar("grey",(19,22.7,z),(35,18.9,z),.43)
        mesh.box("steel",0,21.9,z,67,.48,.59)
        for i in range(-30,30,6):
            mesh.bar("steel",(i,21.88,z),(i+6,24-abs(i+6)*.112,z),.14)
        for x in (-12,12):
            mesh.box("black",x,21.32,z,5.5,.38,.74,.13)
            mesh.box("lamp",x,21.1,z,5.02,.14,.48)
    for x in (-27,-18,-9,0,9,18,27):
        y=24.6-abs(x)*.09
        mesh.box("junction",x,y,0,9.66,1.3,115)
        mesh.box("steel",x,y-.73,0,.30,.27,115)

    for z in (-HALF_LENGTH,HALF_LENGTH):
        for side in (-1,1):
            mesh.box("concrete",side*28.9,8.0,z,17,16,1.45,.52)
            mesh.box("junction",side*23.6,17.98,z,11.8,4.6,1.45,.39)
        mesh.box("concrete",0,20.93,z,38,7.64,1.45,.39)
        mesh.box("grey",0,16.61,z+.81,39,.62,.38)
        mesh.box("lamp",0,16.39,z+.84,35,.12,.22)
    mesh.box("black",0,16.92,HALF_LENGTH+.91,8.4,2.92,.21,.15)
    plate(mesh,signs["Hall"],(0,16.92,HALF_LENGTH+1.035),5.9,2.7)


def generator(mesh, signs, x, z, variant):
    mesh.box("concrete",x,.38,z,10.9,.76,10.7,.45)
    mesh.box("black",x,.79,z,10.18,.20,9.6,.29)
    shell(mesh,"black",x,z,[(.9,4.46),(1.22,4.52),(1.68,4.48)],48)
    shell(mesh,"teal",x,z,[(1.53,4.18),(1.86,4.31),(4.82,4.28),(5.08,4.02),
                          (5.39,3.16),(5.87,2.35),(6.06,1.86)],48)
    shell(mesh,"alu",x,z,[(3.98,4.29),(4.04,4.36),(4.21,4.36),(4.26,4.29)],48)
    shell(mesh,"grey",x,z,[(5.95,1.87),(6.06,1.90),(6.80,1.90),(6.99,1.65)],32)
    shell(mesh,"black",x,z,[(6.93,1.41),(7.21,1.45),(7.45,1.22)],32)
    shell(mesh,"stripe",x,z,[(7.44,.79),(7.57,.79),(7.63,.68)],24)
    for index in range(16):
        a=index*math.tau/16
        dx,dz=math.cos(a),math.sin(a)
        mesh.tube("alu",(x+4.04*dx,4.99,z+4.04*dz),(x+4.04*dx,5.11,z+4.04*dz),.106,8)
        mesh.tube("steel",(x+4.32*dx,1.21,z+4.32*dz),(x+4.32*dx,1.38,z+4.32*dz),.099,8)
        mesh.bar("teal",(x+4.32*dx,1.72,z+4.32*dz),(x+4.30*dx,4.00,z+4.30*dz),.098)
    for dz,dark in ((-2.7,False),(2.72,True)):
        px,pz=x+3.42,z+dz
        py=4.7 if dark else 3.05
        elbow=(px+1.65,py,pz)
        mesh.tube("orange" if dark else "teal",(x+1.6,py,pz),elbow,.38,16)
        mesh.tube("orange" if dark else "teal",elbow,(elbow[0],.55,pz),.38,16)
        for yy in (1.10,py-.72):
            mesh.tube("alu",(elbow[0],yy-.09,pz),(elbow[0],yy+.09,pz),.54,16)
        mesh.box("black",elbow[0],.24,pz,1.20,.48,1.23,.11)
    mesh.box("cream",x+4.03,2.72,z,1.06,1.54,2.15,.13)
    mesh.box("black",x+4.59,2.96,z+.18,.083,.51,1.62,.08)
    for i in range(5):
        mesh.box("cyan" if i in (0,3) else "amber",x+4.65,2.95,z-.33+.25*i,.032,.15,.13)
    plate(mesh,signs["Generator"],(x+4.594,2.18,z),1.62,.65,"+x")
    if variant:
        mesh.box("cream",x-3.7,1.42,z-3.9,1.16,1.84,1.20,.13)
        mesh.box("black",x-3.7,1.72,z-3.245,.95,.42,.083,.08)
        mesh.box("amber",x-3.1,2.43,z-3.84,.15,.20,.15)


def transformer(mesh, signs, x, z, variant):
    mesh.box("concrete",x,.31,z,10.2,.64,11.12,.46)
    mesh.box("black",x,.88,z,9.55,.55,9.9,.25)
    mesh.box("blue",x,3.43,z,6.66,4.97,7.05,.28)
    mesh.box("black",x,5.86,z,7.46,.47,7.72,.14)
    mesh.box("blue",x,6.22,z,7.21,.40,7.44,.13)
    mesh.box("grey",x,6.51,z,4.15,.39,5.8,.14)
    for side in (-1,1):
        sx=x+side*3.23
        for i in range(16):
            mesh.box("blue",sx+side*.77,3.32,z-3.23+i*.43,1.54,4.02,.108)
        for y in (1.53,5.13):
            mesh.tube("grey",(sx+side*1.27,y,z+3.62),(sx+side*1.27,y,z-3.62),.22,12)
        for dz in (-2.22,0,2.22):
            centre=(sx+side*1.55,2.45,z+dz)
            a,b=(centre[0]-side*.17,centre[1],centre[2]),(centre[0]+side*.17,centre[1],centre[2])
            mesh.tube("black",a,b,.87,24)
            mesh.tube("alu",a,(b[0]+side*.09,b[1],b[2]),.83,24,.69)
            for limb in range(7):
                angle=limb*math.tau/7
                uy,uz=math.cos(angle),math.sin(angle)
                mesh.bar("grey",(b[0],b[1]+uy*.16,b[2]+uz*.16),
                         (b[0]+side*.08,b[1]+uy*.68,b[2]+uz*.68),.065)
            mesh.tube("alu",b,(b[0]+side*.11,b[1],b[2]),.17,12)
    for i in range(3):
        bx,bz=x+1.1,z-1.72+i*1.68
        h=9.14+.11*(i==1)
        mesh.tube("alu",(bx,6.63,bz),(bx,6.89,bz),.47,16)
        mesh.tube("glaze",(bx,6.83,bz),(bx,h,bz),.21,16)
        for yy in np.arange(7.01,h-.15,.23):
            shell(mesh,"glaze",bx,bz,[(yy,.23),(yy+.035,.45),(yy+.10,.44),(yy+.14,.23)],18)
        mesh.tube("alu",(bx,h-.06,bz),(bx,h+.21,bz),.27,16)
        mesh.tube("rubber",(bx,h+.13,bz),(bx+2,h+1.16,bz),.11,12)
        mesh.tube("rubber",(bx+2,h+1.16,bz),(x+6.27,11.72,bz),.105,12)
    mesh.box("cream",x-3.65,3.62,z+.6,1.15,2.0,2.39,.13)
    mesh.box("black",x-4.245,4.18,z+.6,.09,.57,1.90,.07)
    for i in range(4):
        mesh.box("cyan" if i<3 else "amber",x-4.306,4.17,z+.34+i*.20,.055,.15,.13)
    plate(mesh,signs["Transformer"],(x-4.27,3.35,z+.6),1.93,1.06,"-x")
    if variant:
        mesh.box("orange",x,5.14,z-3.59,2.20,.31,.20,.04)


def crane(mesh, signs):
    # The suspended rotor crosses the left flight lane above safe clearance.
    for z in (3.35,-3.9):
        mesh.box("stripe",0,18.9,z,68.0,1.46,.72,.14)
        for y in (18.27,19.54):
            mesh.box("stripe",0,y,z,68.2,.26,1.31,.08)
        for x in range(-31,32,4):
            mesh.box("black",x,18.88,z+.38,.11,1.22,.10)
            for y in (18.42,19.34):
                mesh.tube("steel",(x,y,z+.43),(x,y,z+.54),.078,8)
        for x in (-31.2,-23.8,22,32.2):
            mesh.box("black",x,18.53,z,2.1,1.58,1.77,.16)
            mesh.tube("alu",(x-.65,18.06,z+.80),(x-.65,18.06,z+1.05),.46,16)
            mesh.tube("alu",(x+.65,18.06,z+.80),(x+.65,18.06,z+1.05),.46,16)
        for x in (-13.8,0,13.8):
            mesh.box("black",x,17.93,z+.07,3.85,.41,.76,.14)
            mesh.box("amber",x,17.64,z+.07,3.30,.16,.53)
    rotor_x, rotor_z = -10.5, -.80
    mesh.box("orange",rotor_x,19.77,-.26,4.37,.82,8.12,.16)
    mesh.box("black",rotor_x,20.2,-.28,3.2,1.28,4.21,.22)
    for az in (-2.58,1.05):
        for dx in (-1.1,.74):
            mesh.tube("rubber",(rotor_x+dx,19.37,az),
                      (rotor_x+dx*1.41,17.35,az+(az+.7)*-.40),.088,8)
    mesh.box("stripe",rotor_x,17.33,rotor_z,2.84,.62,3.91,.20)
    mesh.tube("steel",(rotor_x,17.03,rotor_z),(rotor_x,16.30,rotor_z),.19,12)
    shell(mesh,"alu",rotor_x,rotor_z,[(13.79,3.53),(14.03,3.59),(14.28,3.51)],48,False)
    shell(mesh,"black",rotor_x,rotor_z,[(14.20,3.36),(15.29,3.40),(15.52,3.52),(15.74,3.46)],48,False)
    shell(mesh,"alu",rotor_x,rotor_z,[(15.66,3.40),(15.81,3.59),(16.01,3.52)],48,False)
    shell(mesh,"orange",rotor_x,rotor_z,[(15.41,3.44),(15.48,3.54),(15.55,3.54)],48,False)
    shell(mesh,"alu",rotor_x,rotor_z,[(13.54,.73),(13.79,1.20),(16.01,1.20),(16.28,.89)],32)
    for i in range(24):
        a=i*math.tau/24
        dx,dz=math.cos(a),math.sin(a)
        mesh.bar("alu",(rotor_x+1.12*dx,14.36,rotor_z+1.12*dz),
                 (rotor_x+3.43*math.cos(a+.15),15.18,rotor_z+3.43*math.sin(a+.15)),.27)
        mesh.tube("steel",(rotor_x+3.26*dx,15.94,rotor_z+3.26*dz),
                  (rotor_x+3.26*dx,16.08,rotor_z+3.26*dz),.094,7)
    mesh.box("black",0,18.88,3.83,7.73,1.71,.12,.09)
    plate(mesh,signs["Crane"],(0,18.88,3.907),4.77,1.53)


def build(station):
    OUT.mkdir(parents=True,exist_ok=True)
    facility.OUT=OUT
    signs=stencil_atlas()
    mats=materials()
    mesh=Mesh(local_frame(station))
    hall(mesh,signs)
    for z in (-38,33):
        generator(mesh,signs,-25.5,z,z>0)
    for z in (-38,-.69,36):
        transformer(mesh,signs,25.7,z,z<0)
    crane(mesh,signs)
    mesh.write("ServiceDeck",mats)


if __name__ == "__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--station",type=float,default=STATION)
    args=parser.parse_args()
    build(args.station)
