"""Model the pressure ring's retractable relief leaves and counter-rotor."""

import math
import sys
from PIL import Image

sys.dont_write_bytecode = True
from facility import Mesh, OUT, mat, road


finish_colors = {
    "frame": (.253,.277,.287),
    "plate": (.55,.56,.51),
    "amber": (.52,.224,.048),
    "cyan": (.052,.18,.26),
}
emissive_uv = {"frame": .125, "plate": .125, "amber": .375, "cyan": .625}


def write_machinery(mesh, name, materials):
    # Batch the castings, zinc plates and indicator strips into one draw per
    # moving part. Preserve the repeated steel UVs and bank emission on UV1.
    batch = Mesh()
    vertices = batch.parts["machinery"]
    for finish, part in mesh.parts.items():
        attributes = (emissive_uv[finish],.5,*finish_colors[finish],1)
        vertices.extend(vertex+attributes for vertex in part)
    batch.write(name,materials,indexed=True)


def station_transform(station):
    x,y,z = road(station)
    edge_x,_,edge_z = road(station,1)
    right_x,right_z = edge_x-x,edge_z-z
    return lambda p: (x+right_x*p[0]-right_z*p[2],y+p[1],z+right_z*p[0]+right_x*p[2])


def build(shutter_only=False):
    texture_dir = OUT / "Maps"
    emissive = texture_dir / "Relief-Emissive.png"
    if not shutter_only:
        atlas = Image.new("RGB", (64,8))
        atlas.paste((223,140,65), (16,0,32,8))
        atlas.paste((134,215,255), (32,0,48,8))
        atlas.save(emissive)
    metal_maps = {
        "baseColorTexture": texture_dir / "Steel-Base.jpg",
        "normalTexture": texture_dir / "Steel-Normal.jpg",
        "metallicRoughnessTexture": texture_dir / "Steel-ORM.png",
        "occlusionTexture": texture_dir / "Steel-ORM.png",
    }
    finish_maps = {**metal_maps,"emissiveTexture": (emissive,1)}
    materials = {
        "machinery": mat("Hydraulic machinery", (1,1,1), .66,.52,finish_maps,emission=(1,1,1,2.3)),
    }
    shutter(materials)
    if not shutter_only:
        collar(materials)
        works(materials)
        signal()


def shutter(materials):
    mesh = Mesh()
    # Broad identity visible from the approach. Castings and teeth are solid
    # geometry, with a dark recess dividing upper and lower steel slabs.
    mesh.box("frame",0,8.5,0,8.0,16.8,1.90,.84)
    mesh.box("plate",0,8.55,.24,7.10,14.68,1.91,.65)
    mesh.box("frame",0,8.54,1.203,6.45,12.55,.21,.65)
    mesh.box("plate",0,9.0,1.335,4.85,10.0,.28,.49)
    shutter_indicator(mesh)
    for y in (2.76,3.35,3.94,13.1,13.69,14.28):
        mesh.box("frame",0,y,1.371,4.87,.36,.29,.13)
    for side in (-1,1):
        # Integral I-struts keep the vertical blade readable in silhouette.
        x = side*3.39
        mesh.box("plate",x,8.5,0,1.15,14.8,2.52,.19)
        mesh.box("frame",side*3.47,8.58,1.269,.83,11.9,.39,.15)
        for y in (1.80,15.16):
            mesh.box("plate",side*3.1,y,1.185,1.36,1.22,.68,.27)
        for y in (4.72,11.72):
            mesh.box("amber",side*2.71,y,1.51,.24,1.28,.06,.08)
        for x in (side*.9,side*1.62):
            mesh.tube("plate",(x,5.61,1.53),(x,5.61,1.547),.099,8)
            mesh.tube("plate",(x,12.25,1.49),(x,12.25,1.54),.099,8)
    # Rear assembly keeps the leaf fully three-dimensional in the flyby.
    for h in (2.23,7.26,12.52,15.01):
        mesh.box("plate",0,h,-1.13,6.80,.40,.72,.11)
    for q in (-1,1):
        mesh.box("amber",q*2.84,14.92,-1.48,.43,.57,.09,.14)
    write_machinery(mesh,"ReliefShutter",materials)


def shutter_indicator(mesh):
    """Tessellate the dark plaque and amber inlays together on one front."""
    width, chamfer, inset = 2.12, .43, 1.65
    bottom, top = 6.41, 11.29
    # Seat the back in the 1.475 m steel plate, keeping the full front
    # far enough from steel behind it for distant approach shots.
    front, back = 1.805, 1.45
    outline = [
        (-width+chamfer,bottom),(width-chamfer,bottom),(width,bottom+chamfer),
        (width,top-chamfer),(width-chamfer,top),(-width+chamfer,top),
        (-width,top-chamfer),(-width,bottom+chamfer),
    ]
    for a,b in zip(outline,outline[1:]+outline[:1]):
        mesh.face("frame",[(b[0],b[1],front),(a[0],a[1],front),
                          (a[0],a[1],back),(b[0],b[1],back)])
    mesh.face("frame",[(x,y,back) for x,y in reversed(outline)])

    # End caps between the chamfer and the span of the chevrons.
    right = [(inset,bottom),(width-chamfer,bottom),(width,bottom+chamfer),
             (width,top-chamfer),(width-chamfer,top),(inset,top)]
    mesh.face("frame",[(x,y,front) for x,y in right])
    mesh.face("frame",[(-x,y,front) for x,y in reversed(right)])

    # Each boundary stores its height at the ends of a chevron and at its tip.
    # Consecutive strips share exactly one boundary, with no overlaid faces.
    boundaries = [(bottom,bottom)]
    for y in (7.29,8.40,9.51):
        boundaries.extend(((y,y+.73),(y+.41,y+1.14)))
    boundaries.append((top,top))
    for index,(lower,upper) in enumerate(zip(boundaries,boundaries[1:])):
        key = "amber" if index%2 else "frame"
        ly,tip = lower
        uy,crest = upper
        mesh.face(key,[(-inset,ly,front),(0,tip,front),(0,crest,front),(-inset,uy,front)])
        mesh.face(key,[(0,tip,front),(inset,ly,front),(inset,uy,front),(0,crest,front)])


def collar(materials):
    mesh = Mesh()
    mesh.tube("frame",(0,0,1.12),(0,0,2.52),23.73,64,22.85)
    for i in range(16):
        angle = i*math.tau/16
        ux,uy = math.cos(angle),math.sin(angle)
        tx,ty = -uy,ux
        # Short luminous stator groups interrupt the silhouette around the ring.
        mesh.bar("cyan",(ux*23.26-tx*1.73,uy*23.26-ty*1.73,2.57),
                 (ux*23.26+tx*1.73,uy*23.26+ty*1.73,2.57),.215)
        for side in (-1,1):
            mesh.bar("frame",(ux*23.01+tx*side*1.90,uy*23.01+ty*side*1.90,2.64),
                     (ux*23.65+tx*side*1.9,uy*23.65+ty*side*1.9,2.65),.265)
    write_machinery(mesh,"ReliefCollar",materials)


def works(materials):
    # Match the sliding leaves at 1754 m and the curtain lips at 1782 m.
    mesh = Mesh(station_transform(1754))
    for side in (-1,1):
        # Leave a 16.1 m half-width and support the lower slide over the basin.
        middle, end = side*24.20, side*31.93
        mesh.box("frame",middle,-.64,0,16.20,1.12,3.65,.31)
        for z in (-.84,.84):
            mesh.box("frame",middle,.037,z,15.99,.083,.31,.023)
        for x in (side*17.1,side*25,end):
            mesh.box("frame",x,-4.44,0,1.08,7.95,2.15,.19)
        mesh.box("frame",end,8.9,-.54,1.38,19.85,3.14,.26)
        mesh.box("frame",middle,18.24,-.54,16.47,1.02,3.03,.24)
        for z in (-1.58,.47):
            mesh.bar("frame",(side*24.65,17.9,z),(side*31.70,10.7,z),.47)
            mesh.bar("frame",(side*18.09,-1.21,z),(side*25,-8.8,z),.46)
        for x in (side*16.47,side*18.29,side*22.55,side*27.21):
            mesh.box("frame",x,17.64,-.42,.93,.57,1.35,.16)
    mesh.transform = station_transform(1782)
    outlets(mesh)
    write_machinery(mesh,"ReliefWorks",materials)


def signal():
    mesh = Mesh()
    # A single emissive strip sends a command along each shoulder. Three
    # silhouettes on one primitive let the moving head read against the rails.
    mesh.box("signal",0,0,0,.34,.14,8.1,.045)
    mesh.box("signal",0,.022,-3.8,.56,.31,1.1,.065)
    mesh.box("signal",0,.015,-2.55,.43,.22,1.55,.045)
    mesh.write("ReliefSignal",{
        "signal":mat("Relief interlock signal",(.12,.075,.03),0,1,emission=(1,.48,.16,1.35),unlit=True),
    })


def outlets(mesh):
    for side in (-1,1):
        x = side*23.7
        mesh.box("frame",x,20.08,-.45,10.75,2.10,4.5,.52)
        mesh.box("plate",x,20.51,1.85,10.04,1.18,.8,.2)
        mesh.box("cyan",x,19.70,2.37,8.88,.18,.16,.05)
        mesh.box("frame",side*30.06,6.17,-1.25,2.19,27.9,4.2,.38)
        mesh.bar("frame",(side*30.06,14.1,-1.25),(side*25.55,19.2,-.80),.66)
        mesh.tube("frame",(side*28.15,21.45,-3.7),(side*28.15,21.45,1.6),.86,10)
        for offset in (-3.65,-1.82,0,1.82,3.65):
            mesh.box("plate",x+offset,20.52,2.13,.15,1.48,1.12,.06)


if __name__ == "__main__":
    build(shutter_only=sys.argv[1:] == ["--shutter-only"])
