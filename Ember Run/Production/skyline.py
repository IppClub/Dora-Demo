"""Build the layered reservoir skyline and distant hydroelectric buildings.

The near photogrammetry and track are authored elsewhere. These unlit forms use
baked terrain lighting and aerial perspective without adding live lights.
"""
from collections import defaultdict
import json
import math
from pathlib import Path
import struct

import numpy as np

from facility import road
from terrain_contacts import TerrainContacts


OUT = Path(__file__).resolve().parents[1] / "Art" / "Facility" / "Skyline.glb"
SUN = np.array((.39, .81, .43))
NEAR_PEAKS = {
    -1: [(-290,83,176),(78,53,120),(338,96,128),(601,135,148),(876,93,173),
         (1222,116,126),(1463,71,118),(1828,122,171),(2205,105,154),(2581,72,143)],
    1: [(-180,79,160),(158,113,156),(410,78,112),(645,114,142),(925,101,155),
        (1190,78,101),(1434,121,129),(1704,104,136),(1943,122,108),(2302,88,162)],
}
FAR_PEAKS = {
    -1: [(-322,118,190),(19,152,176),(345,134,138),(637,163,189),(886,141,162),
         (1212,174,194),(1504,136,142),(1838,162,205),(2182,137,178),(2519,145,190)],
    1: [(-195,138,214),(136,165,146),(444,136,176),(756,174,166),(1012,145,170),
        (1329,168,182),(1660,133,139),(1993,176,175),(2254,138,200),(2615,160,185)],
}


def display_color(color):
    """Invert the neutral tone mapper for the muted display-space palette."""
    rgb = np.clip(np.asarray(color)/255, 0, 1)
    linear = np.where(rgb < .04045, rgb / 12.92, ((rgb + .055) / 1.055) ** 2.4)
    low = float(linear.min())
    offset = math.sqrt(low/6.25)-low if low < .04 else .04
    return tuple(np.minimum(1,linear+offset))


class Skyline:
    def __init__(self):
        self.vertices = defaultdict(list)
        self.indices = defaultdict(list)

    def patch(self, part, rows):
        width = len(rows[0])
        first = len(self.vertices[part])
        self.vertices[part].extend(vertex for row in rows for vertex in row)
        for i in range(len(rows)-1):
            for j in range(width-1):
                a = first+i*width+j
                b,c,d = a+1,a+width+1,a+width
                if (i+j)%2:
                    self.indices[part].extend((a,b,d,b,c,d))
                else:
                    self.indices[part].extend((a,b,c,a,c,d))

    def polygon(self, part, polygon, color):
        a,b,c = [np.asarray(v) for v in polygon[:3]]
        normal = np.cross(b-a,c-a)
        length = float(np.linalg.norm(normal))
        if not length:
            raise ValueError(f"Degenerate face in {part}")
        normal /= length
        lit = max(0,float(normal @ SUN))
        shaded = display_color(np.asarray(color)*(0.76 + .19*lit) + 4)
        first = len(self.vertices[part])
        self.vertices[part].extend((*v,*normal,*shaded) for v in polygon)
        for i in range(1,len(polygon)-1):
            self.indices[part].extend((first,first+i,first+i+1))

    def box(self, part, center, size, color, bevel=0):
        x,y,z = center
        w,h,d = (v*.5 for v in size)
        if min(w,h,d) <= 0:
            raise ValueError("Building dimensions must be positive")
        offsets = [(-w,-d),(w,-d),(w,d),(-w,d)]
        if bevel:
            offsets = [(-w+bevel,-d),(w-bevel,-d),(w,-d+bevel),(w,d-bevel),
                       (w-bevel,d),(-w+bevel,d),(-w,d-bevel),(-w,-d+bevel)]
        a = [(x+dx,y-h,z+dz) for dx,dz in offsets]
        b = [(x+dx,y+h,z+dz) for dx,dz in offsets]
        self.polygon(part,a,color)
        self.polygon(part,b[::-1],color)
        for i in range(len(a)):
            j = (i+1)%len(a)
            self.polygon(part,(a[j],a[i],b[i],b[j]),color)

    def cylinder(self, part, x, z, profile, color, sides=12):
        rings = [[(x+r*math.cos(i*math.tau/sides),y,z+r*math.sin(i*math.tau/sides))
                  for i in range(sides)] for y,r in profile]
        self.polygon(part,rings[0],color)
        self.polygon(part,rings[-1][::-1],color)
        for a,b in zip(rings,rings[1:]):
            for i in range(sides):
                j = (i+1)%sides
                self.polygon(part,(a[i],b[i],b[j],a[j]),color)

    def truss(self, part, x0, x1, y, z, height, depth, steel):
        for side in (-1,1):
            zz = z+side*depth*.5
            for yy in (y,y+height):
                self.box(part,((x0+x1)*.5,yy,zz),(x1-x0,.44,.46),steel)
            count = max(3,round((x1-x0)/8))
            step = (x1-x0)/count
            for i in range(count):
                xx = x0+step*i
                r = .27
                dy = height if i%2==0 else -height
                yy = y if i%2==0 else y+height
                dy2 = r*step/math.hypot(step,dy)
                dx2 = -r*dy/math.hypot(step,dy)
                self.polygon(part,[(xx+dx2,yy+dy2,zz),(xx-dx2,yy-dy2,zz),
                                   (xx+step-dx2,yy+dy-dy2,zz),(xx+step+dx2,yy+dy+dy2,zz)],steel)
                self.box(part,(xx,y+height*.5,zz),(.32,height,.38),steel)

    def write(self, path):
        blob = bytearray()
        prims,views,accessors = [],[],[]
        def byte_view(data,target,stride=None):
            index = len(views)
            view = {"buffer":0,"byteOffset":len(blob),"byteLength":len(data),"target":target}
            if stride:
                view["byteStride"] = stride
            views.append(view)
            blob.extend(data)
            blob.extend(b"\0"*(-len(blob)%4))
            return index
        for part,verts in self.vertices.items():
            data = np.asarray(verts,dtype="<f4")
            count = len(data)
            vertex_view = byte_view(data.tobytes(),34962,stride=36)
            attributes = {}
            for offset,semantic in ((0,"POSITION"),(12,"NORMAL"),(24,"COLOR_0")):
                attrs = {"bufferView":vertex_view,"byteOffset":offset,"count":count,
                         "componentType":5126,"type":"VEC3"}
                if semantic == "POSITION":
                    attrs.update(min=data[:,:3].min(axis=0).tolist(),max=data[:,:3].max(axis=0).tolist())
                attributes[semantic] = len(accessors)
                accessors.append(attrs)
            indices = np.asarray(self.indices[part],dtype="<u2")
            if count > 65535 or int(indices.max()) >= count:
                raise ValueError(f"Too many vertices in {part}")
            index_view = byte_view(indices.tobytes(),34963)
            index_accessor = len(accessors)
            accessors.append({"bufferView":index_view,"count":len(indices),
                              "componentType":5123,"type":"SCALAR"})
            prims.append({"material":0,"attributes":attributes,"indices":index_accessor})
        doc = {"asset":{"version":"2.0","generator":"Ember Run skyline"},
               "scene":0,"scenes":[{"nodes":[0]}],"nodes":[{"mesh":0}],
               "meshes":[{"primitives":prims}],"buffers":[{"byteLength":len(blob)}],
               "bufferViews":views,"accessors":accessors,
               "extensionsUsed":["KHR_materials_unlit"],"materials":[{
                  "name":"Baked shaded atmospheric silhouette","doubleSided":True,
                  "extensions":{"KHR_materials_unlit":{}},
                  "pbrMetallicRoughness":{"metallicFactor":0,"roughnessFactor":1}}]}
        header = json.dumps(doc,separators=(",",":")).encode()
        header += b" "*(-len(header)%4)
        path.write_bytes(struct.pack("<4sIIII",b"glTF",2,28+len(header)+len(blob),len(header),0x4e4f534a)
                         +header+struct.pack("<II",len(blob),0x004e4942)+blob)


def crest(station, peaks):
    # Broad connected shoulders with different falloff to either side.
    ridges = []
    for index,(centre,height,span) in enumerate(peaks):
        d = station-centre
        skew = (1.16 if (d>0) == (index%3!=0) else .79)
        scaled = abs(d)/(span*skew)
        shoulder = height*math.exp(-(scaled**1.7))
        ridges.append(shoulder)
    return sum(v**3 for v in ridges)**(1/3)


def terrain_colors(rows, contacts=None):
    points = np.asarray(rows)
    if contacts is not None:
        shade = contacts.strength(points[:,:,:3].reshape(-1,3)).reshape(points.shape[:2])
        # Aerial perspective keeps this distant contact softer than the catchment.
        points[:,:,6:] *= (1-.58*shade[:,:,None]*np.array((1.0,.98,.88)))
    return [[(*v[:6],*display_color(v[6:])) for v in row] for row in points]


def terrain(mesh, contacts):
    # Parallel folded slopes carry overlapping shoulders. The varied crest
    # rows let scarp, secondary ledge and back ridge break each silhouette.
    bands = (
        (NEAR_PEAKS, ((93,.0),(123,.13),(150,.46),(171,.76),(187,.94),(207,1.0),
                      (229,.81),(253,.58),(282,.28),(329,.0)),
         np.array((43,53,53)), np.array((83,104,106)), 12),
        (FAR_PEAKS, ((235,.0),(281,.21),(315,.47),(346,.75),(369,.91),(397,1.0),
                     (429,.84),(465,.53),(514,.33),(593,.0)),
         np.array((61,72,73)), np.array((100,119,122)), 15),
    )
    for band,(peaks,profiles,base,mist,step) in enumerate(bands):
        for side in (-1,1):
            def sample(s,u,level):
                main = crest(s,peaks[side])
                # Flatten the exposed spillway's two backdrop peaks while
                # preserving the longer shelves either side of the works.
                relief = .74 - .075*math.exp(-((s-575)/220)**2)
                shear = .26*u+side*18
                cut = (
                    9.7*math.sin((s+shear)/24 + side*.62)
                    + 5.9*math.cos((s-.34*u)/13.4+side*1.8)
                    + 2.6*math.sin((s+.59*u)/8.5+side*.55)
                    + 4.8*math.sin(s/42-u/29)
                )
                foot = 1-math.exp(-max(0,u-profiles[0][0])/32)
                u += (12*math.sin(s/71+side*.8) + 7*math.cos(s/40+level*2+side*.3))*foot
                ledge = math.sin((s+.57*u)/29+side*.5)*(level*(1-level))*13
                floor = -22 + (main*relief + cut*.76)*level + ledge
                strata = (math.sin((s+.75*u)/17)*1.6 + math.cos(s/27-u/17)*2.7)*foot
                scar = strata * level**.73
                return np.array((road(s)[0]+side*u, floor+scar, -s))
            for start,end in ((-430,810),(810,1845),(1845,2680)):
                stations = np.linspace(start,end,math.ceil((end-start)/step)+1)
                rows = []
                for s in stations:
                    row = []
                    for index,(u,level) in enumerate(profiles):
                        p = sample(s,u,level)
                        along = sample(s+1,u,level)-sample(s-1,u,level)
                        u0,l0 = profiles[max(index-1,0)]
                        u1,l1 = profiles[min(index+1,len(profiles)-1)]
                        across = sample(s,u1,l1)-sample(s,u0,l0)
                        normal = np.cross(across,along)*side
                        normal /= np.linalg.norm(normal)
                        # Broad long-diagonal bands approximate exposed
                        # bedding and keep lit scree separate from gullies.
                        diffuse = max(0,float(normal @ SUN))
                        trough = max(0,-math.sin((s-.71*u)/31+.6*side))
                        strata = math.sin(p[1]/7.5+s/48-u/72)*.082
                        frost = math.cos(s/21.8+u/16.4)*.044
                        shade = .71 + .46*diffuse - .12*trough + strata + frost
                        haze = .31*math.exp(-max(0,p[1]+13)/35)
                        hue = np.array((4.0,1.3,-.9)) * diffuse
                        rgb = (base*shade+hue)*(1-haze) + mist*haze
                        row.append((*p,*normal,*rgb))
                    rows.append(row if side > 0 else row[::-1])
                mesh.patch(f"terrain-{band}-{start}",terrain_colors(rows,contacts if band == 0 else None))


def finish_terrace(mesh, contacts):
    # An outboard basalt bench ties the left scan to the hills beyond the
    # finish gate. The low inner toe leaves the continuing causeway in view.
    start, end = 2002, 2370
    profile = (
        (0,-24,.98), (6,-2,.97), (11,4,.86), (14,11,.66), (18,15,.79),
        (24,16,1.11), (33,18,1.11), (36,30,.69), (44,34,.81),
        (54,37,1.13), (70,35,1.04), (92,26,.99), (122,13,.96), (150,-24,.98),
    )
    base = np.array((74,78,73))
    mist = np.array((98,116,117))

    def feather(distance, width):
        t = float(np.clip(distance/width,0,1))
        return t*t*(3-2*t)

    def sample(s, across):
        inset, elevation, _ = profile[across]
        tip = 50 - 16*math.exp(-((s-2180)/130)**2) - 17*math.exp(-((s-2080)/96)**2)
        tip += 2.8*math.sin((s-2020)/35)
        channel = math.exp(-((s-2111-.44*inset)/29)**2)
        fracture = 3.1*math.sin((s-.9*inset)/17)*math.sin(min(1,inset/72)*math.pi)
        setback = tip + inset + channel*min(9,inset*.27) + fracture
        x,_,z = road(s,-setback)

        mass = feather(s-start,87)*feather(end-s,98)
        ribs = 3.9*math.sin((s+.82*inset)/22) + 2.4*math.sin((s-1.35*inset)/13)
        shoulder = 3.5*math.exp(-((s-2074)/52)**2)
        y = -24 + mass*(elevation+24)*(1-.23*channel)
        y += mass*(ribs+shoulder)*(elevation+24)/58
        return np.array((x,y,z))

    rows = []
    for station in np.linspace(start,end,24):
        row = []
        for i,(inset,_,bedding) in enumerate(profile):
            p = sample(station,i)
            along = sample(station+1,i) - sample(station-1,i)
            across = sample(station,min(len(profile)-1,i+1)) - sample(station,max(0,i-1))
            normal = np.cross(along,across)
            normal /= np.linalg.norm(normal)
            diffuse = max(0,float(normal @ SUN))
            bands = .051*math.cos(p[1]*.38+station/29+inset*.028)
            shade = bedding*(.75 + .33*diffuse + bands)
            haze = .19 + .32*math.exp(-max(0,p[1]+11)/25) + .08*feather(station-2160,170)
            rgb = (base*shade)*(1-haze) + mist*haze
            row.append((*p,*normal,*rgb))
        rows.append(row[::-1])
    mesh.patch("terrain-0-1845",terrain_colors(rows,contacts))


def workshop(mesh, station, offset, foundation, kind):
    part = "works"
    x = road(station)[0]+offset
    z = -station
    body = (62,81,84)
    steel = (45,65,69)
    roof = (42,63,68)
    apron = (69,87,91)
    lamps = (167,139,101)
    coal = (32,52,58)
    y = foundation
    width,height,depth = (49,18,36) if kind == "intake" else (39,14,30)
    mesh.box(part,(x,y-2.3,z),(width+13,12.4,depth+16),apron,2)
    mesh.box(part,(x,y+height/2,z),(width,height,depth),body,1.4)
    mesh.box(part,(x,y+height+.86,z),(width+1.9,1.72,depth+1.9),roof,1)
    for side in (-1,1):
        for i in range(5):
            xx = x+width*(i/5-.40)
            zz = z+side*(depth/2+.05)
            mesh.box(part,(xx,y+height*.74,zz),(width*.138,1.9,.12),coal)
            mesh.box(part,(xx,y+height*.74,zz+side*.09),(width*.119,1.30,.095),
                     lamps if (i+(side<0))%4==1 else steel)
        for i in range(4):
            zz = z+depth*(i/4-.375)
            xx = x+side*(width/2+.38)
            mesh.box(part,(xx,y+height*.52,zz),(.77,height*.96,1.17),apron,.15)
    # A continuous gantry and grouped stack silhouettes only extend away
    # from the flight path. Roof parapets and vents break up deep parallax.
    outer = 1 if offset > 0 else -1
    if kind == "intake":
        for i,r in enumerate((4.9,5.6,4.8)):
            tx,tz = x-outer*8+outer*i*12.2,z-25
            mesh.cylinder(part,tx,tz,[(y-2,r+.9),(y-.5,r+.9),(y+.1,r),
                         (y+15+i*2,r),(y+16+i*2,r*.88),(y+17+i*2,r*.72)],steel,14)
            mesh.cylinder(part,tx,tz,[(y+15+i*2,r*1.02),(y+15.35+i*2,r*1.02)],apron,14)
        mesh.box(part,(x+outer*15,y+28,z-5),(13,28,14),body,1.35)
        mesh.box(part,(x+outer*15,y+42.3,z-5),(14,.9,15),roof,.65)
        mesh.box(part,(x+outer*15,y+42.8,z-4.5),(.3,.11,.36),lamps)
    else:
        for i in range(2 if kind=="pressure" else 3):
            tx,tz = x-outer*10+outer*i*11,z-5-i*2.4
            lower = y+height
            upper = lower+18+3*i
            mesh.cylinder(part,tx,tz,[(lower,3.7),(lower+1,3.7),(lower+2,2.5),
                                     (upper-.75,2.1),(upper,2.15)],steel,14)
            mesh.cylinder(part,tx,tz,[(upper-.62,2.22),(upper,2.22),(upper+.28,2.10)],
                          (80,91,91),14)
            mesh.box(part,(tx,upper+.43,tz),(.23,.2,.23),lamps)
    bx0,bx1 = sorted((x+outer*(width*.5-3),x+outer*(width*.5+28)))
    bz = z-12
    mesh.truss(part,bx0,bx1,y+height*.61,bz,3.4,3.8,steel)
    far_x = x+outer*(width*.5+26)
    mesh.box(part,(far_x,y+height*.25,bz),(4.7,height*.76,4.3),apron,.45)
    mesh.box(part,(far_x,y+height*.72,bz),(5.1,.6,4.6),steel,.32)


def main():
    mesh = Skyline()
    contacts = TerrainContacts()
    terrain(mesh, contacts)
    finish_terrace(mesh, contacts)
    workshop(mesh, 425, -121, 9, "intake")
    workshop(mesh, 1310, 131, 14, "pressure")
    workshop(mesh, 1613, -139, 18, "exhaust")
    workshop(mesh, 2022, 156, 12, "intake")
    mesh.write(OUT)
    count = sum(len(values) for values in mesh.vertices.values())
    triangles = sum(len(values)//3 for values in mesh.indices.values())
    print(f"{OUT.name}: {count:,} vertices, {triangles:,} triangles, {len(mesh.vertices)} batches")


if __name__ == "__main__":
    main()
