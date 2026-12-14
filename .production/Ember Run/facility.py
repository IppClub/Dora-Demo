"""Compile the curved floodway and its bespoke industrial structures to glTF.

Run after preparing the source maps in Materials/. All positions are metres, Y up, centreline toward -Z.
"""
import json
import math
import os
import random
import struct
import sys
from collections import defaultdict
from PIL import Image
import numpy as np

from production_paths import ART_DIR as ART, MATERIALS_DIR, PRODUCTION_DIR
OUT = ART / "Facility"
PRODUCTION_FACILITY = PRODUCTION_DIR / "Facility"
OUT.mkdir(exist_ok=True)

# Keep this analytic centreline in sync with Route.lua.
def road(s, x=0, y=0):
    centre = 70*(1-math.cos(s/215)) + 30*math.sin(s/121)
    height = 1.8*math.sin(s/123) + 9/(1+math.exp(-(s-1180)/58))
    slope = 70/215*math.sin(s/215) + 30/121*math.cos(s/121)
    inv = 1/math.hypot(1,slope)
    return (centre+inv*x, height+y, -s+inv*slope*x)


class Mesh:
    def __init__(self, transform=None):
        self.parts = defaultdict(list)
        self.transform = transform or (lambda p: p)

    def face(self, material, points, uv=None, normals=None, uv1=None):
        p = [self.transform(v) for v in points]
        if uv is None:
            uv = self.planar_uv(points)
        for i in range(1, len(p)-1):
            inds = [0,i,i+1]
            a,b,c = [np.array(p[j], dtype=float) for j in inds]
            normal = np.cross(b-a,c-a)
            norm = np.linalg.norm(normal)
            if norm < 1e-9:
                continue
            normal /= norm
            for j in inds:
                vertex = (*p[j],*(normals[j] if normals is not None else normal),*uv[j])
                if uv1 is not None:
                    vertex += (*uv1[j],)
                self.parts[material].append(vertex)

    def planar_uv(self, points):
        a,b,c = points[:3]
        n = np.cross(np.subtract(b,a),np.subtract(c,a))
        axis = np.argmax(np.abs(n))
        axes = [i for i in range(3) if i != axis]
        return [(p[axes[0]]/3.2,p[axes[1]]/3.2) for p in points]

    def box(self, mat, x,y,z,w,h,d, bevel=0):
        if bevel > 0:
            shape = [(-w/2+bevel,-h/2), (w/2-bevel,-h/2), (w/2,-h/2+bevel),
                     (w/2,h/2-bevel),(w/2-bevel,h/2),(-w/2+bevel,h/2),
                     (-w/2,h/2-bevel),(-w/2,-h/2+bevel)]
        else:
            shape = [(-w/2,-h/2),(w/2,-h/2),(w/2,h/2),(-w/2,h/2)]
        a = [(x+i,y+j,z+d/2) for i,j in shape]
        b = [(x+i,y+j,z-d/2) for i,j in shape]
        self.face(mat,a)
        self.face(mat,b[::-1])
        for i in range(len(a)):
            j = (i+1)%len(a)
            self.face(mat,[a[j],a[i],b[i],b[j]])

    def tube(self, mat, a, b, r, sides=12, rin=0):
        a,b = np.array(a, dtype=float),np.array(b, dtype=float)
        direction = b-a
        length = np.linalg.norm(direction)
        direction /= length
        ref = (0,0,1) if abs(direction[2]) < .8 else (0,1,0)
        ex = np.cross(direction,ref)
        ex /= np.linalg.norm(ex)
        ey = np.cross(direction,ex)
        def ring(origin, radius):
            return [tuple(origin + radius*(ex*math.cos(i*math.tau/sides)+ey*math.sin(i*math.tau/sides)))
                    for i in range(sides)]
        aa,bb = ring(a,r),ring(b,r)
        if rin:
            ai,bi = ring(a,rin),ring(b,rin)
        else:
            self.face(mat,aa[::-1])
            self.face(mat,bb)
        for i in range(sides):
            j = (i+1)%sides
            u,v = i*r*math.tau/sides/3.2,(i+1)*r*math.tau/sides/3.2
            self.face(mat,[aa[i],aa[j],bb[j],bb[i]],[(u,0),(v,0),(v,length/3.2),(u,length/3.2)])
            if rin:
                self.face(mat,[ai[j],ai[i],bi[i],bi[j]])
                self.face(mat,[aa[j],aa[i],ai[i],ai[j]])
                self.face(mat,[bb[i],bb[j],bi[j],bi[i]])

    def bar(self, mat, a, b, thickness):
        self.tube(mat,a,b,thickness,4)

    def add_section(self, index, section):
        for key, vertices in section.parts.items():
            self.parts[(index,key)].extend(vertices)

    def write(self, name, materials, image=None, indexed=False, directory=OUT):
        blob = bytearray()
        views,accessors,prims,mats,images,textures = [],[],[],[],[],[]
        known = {}
        def texture(path):
            if path not in known:
                uri = os.path.relpath(path,directory)
                if image is not None:
                    data = path.read_bytes()
                    views.append({"buffer":0,"byteOffset":len(blob),"byteLength":len(data)})
                    source = {"bufferView":len(views)-1,
                              "mimeType":"image/jpeg" if path.suffix==".jpg" else "image/png"}
                    blob.extend(data)
                    blob.extend(b"\0"*(-len(blob)%4))
                else:
                    source = {"uri":uri}
                known[path] = len(textures)
                atlas = path.name in ("Runway-Macro.png", "Runway-LampPools.png", "Runway-ShadowedBase.jpg")
                textures.append({"source":len(images),"sampler":1 if image is not None else (2 if atlas else 0)})
                images.append(source)
            return {"index":known[path]}

        required = set()
        slots = {}
        for group,verts in self.parts.items():
            key = group if isinstance(group,str) else group[1]
            if key not in slots:
                definition, maps = materials[key]
                mat = json.loads(json.dumps(definition))
                pbr = mat["pbrMetallicRoughness"]
                for field,path in maps.items():
                    if path:
                        target = pbr if field in ("baseColorTexture","metallicRoughnessTexture") else mat
                        if isinstance(path,tuple):
                            image_path, texcoord = path
                            target[field] = {**texture(image_path),"texCoord":texcoord}
                        else:
                            target[field] = texture(path)
                        if field == "normalTexture":
                            target[field]["scale"] = {"road":.48,"road_shaded":.48,"water":.40}.get(key,.82)
                required.update(mat.get("extensions",{}))
                slots[key] = len(mats)
                mats.append(mat)
            view = len(views)
            array = np.asarray(verts, dtype="<f4")
            if indexed:
                # Weld bit-identical vertex attributes within this primitive.
                # Keep the original triangle order and primitive culling bounds.
                _, first, index = np.unique(array.view("<u4"),axis=0,return_index=True,return_inverse=True)
                order = np.argsort(first)
                remap = np.empty_like(order)
                remap[order] = np.arange(len(order))
                array = array[first[order]]
                index = remap[index]
            components = array.shape[1]
            blob.extend(b"\0"*(-len(blob)%4))
            views.append({"buffer":0,"byteOffset":len(blob),"byteLength":array.nbytes,
                          "byteStride":components*4,"target":34962})
            blob.extend(array.tobytes())
            attributes = {}
            layout = [("POSITION",0,"VEC3"),("NORMAL",12,"VEC3"),("TEXCOORD_0",24,"VEC2")]
            if components>=10:
                layout.append(("TEXCOORD_1",32,"VEC2"))
            if components==14:
                layout.append(("COLOR_0",40,"VEC4"))
            for attr,offset,kind in layout:
                acc = {"bufferView":view,"byteOffset":offset,"count":len(array),
                       "type":kind,"componentType":5126}
                if attr == "POSITION":
                    acc.update(min=array[:,:3].min(axis=0).tolist(),max=array[:,:3].max(axis=0).tolist())
                attributes[attr] = len(accessors)
                accessors.append(acc)
            primitive = {"attributes":attributes,"material":slots[key]}
            if indexed:
                short = len(array) < 65536
                indices = index.astype("<u2" if short else "<u4")
                primitive["indices"] = len(accessors)
                accessors.append({"bufferView":len(views),"count":len(indices),
                                  "componentType":5123 if short else 5125,"type":"SCALAR"})
                views.append({"buffer":0,"byteOffset":len(blob),"byteLength":indices.nbytes,"target":34963})
                blob.extend(indices.tobytes())
            prims.append(primitive)
        blob.extend(b"\0"*(-len(blob)%4))
        doc = {"asset":{"version":"2.0","generator":"Ember Run Facility"},
               "scene":0,"scenes":[{"nodes":[0]}],"nodes":[{"mesh":0}],
               "meshes":[{"primitives":prims}],"materials":mats,
               "buffers":[{"byteLength":len(blob)}],"bufferViews":views,"accessors":accessors}
        if images:
            doc.update(textures=textures,images=images,samplers=[
                {"minFilter":9987,"magFilter":9729},
                {"minFilter":9729,"magFilter":9729,"wrapS":33071,"wrapT":33071},
                {"minFilter":9987,"magFilter":9729,"wrapS":33071,"wrapT":33071},
            ])
        if required:
            doc["extensionsUsed"] = sorted(required)
        js = json.dumps(doc,separators=(",",":")).encode()
        js += b" " * (-len(js)%4)
        out = directory / (name+".glb")
        out.write_bytes(struct.pack("<4sIIII",b"glTF",2,28+len(js)+len(blob),len(js),0x4e4f534a)
                        +js+struct.pack("<II",len(blob),0x004e4942)+blob)


def mat(name, color, metal, roughness, maps=None, emission=None, unlit=False, blend=False):
    value = {"name":name, "pbrMetallicRoughness":{
        "baseColorFactor":[*color,1],"metallicFactor":metal,"roughnessFactor":roughness}}
    if emission:
        value["emissiveFactor"] = emission[:3]
        if emission[3] != 1:
            value.setdefault("extensions",{})["KHR_materials_emissive_strength"] = {"emissiveStrength":emission[3]}
    if unlit:
        value.setdefault("extensions",{})["KHR_materials_unlit"] = {}
    if blend:
        value.update(alphaMode="BLEND",doubleSided=True)
    return value,maps or {}


def path_for(folder, name):
    for ext in ("jpg","png"):
        path = folder/(name+"."+ext)
        if path.exists():
            return path


def wet_asphalt_material(asphalt):
    # The green channel of the macro texture already stores physical roughness.
    return mat("Sealed runway / damp aggregate",(.67,.73,.76),0,1.0,asphalt,emission=(1,1,1,1))


def materials(rebuild_maps=True):
    scans = MATERIALS_DIR
    texture_dir = OUT/"Maps"
    texture_dir.mkdir(exist_ok=True)

    def game_map(name):
        directory = PRODUCTION_FACILITY if name == "Runway-ORM" else texture_dir
        if not rebuild_maps:
            derivative = path_for(directory,name)
            if derivative is None:
                raise FileNotFoundError(directory / name)
            return derivative
        source = path_for(scans,name)
        if source is None:
            raise FileNotFoundError(scans / name)
        derivative = directory / source.name
        with Image.open(source) as image:
            image.thumbnail((1024,1024),Image.Resampling.LANCZOS)
            if name == "Runway-ORM":
                values = np.array(image.convert("RGB"), dtype=np.float32)
                # Set the overall damp finish while retaining the scan's local variation.
                roughness = values[:,:,1]
                values[:,:,1] = 128 + .72*(roughness-roughness.mean())
                image = Image.fromarray(np.uint8(np.rint(np.clip(values,0,255))))
            elif name == "Runway-Base":
                values = np.array(image.convert("RGB"), dtype=np.float32)
                # Neutral aggregate leaves the blue-grey cast to the wet surface and sky.
                tone = np.array([46,44,42], dtype=np.float32)
                values = tone + .80*(values-values.mean(axis=(0,1)))
                image = Image.fromarray(np.uint8(np.rint(np.clip(values,0,255))))
            if derivative.suffix == ".jpg":
                image.save(derivative, quality=94, subsampling=0)
            else:
                image.save(derivative)
        return derivative
    def maps(name):
        base, normal, orm = [game_map(name+"-"+suffix) for suffix in ("Base","Normal","ORM")]
        return dict(baseColorTexture=base,normalTexture=normal,metallicRoughnessTexture=orm,
                    occlusionTexture=orm)
    asphalt = maps("Runway")
    asphalt["metallicRoughnessTexture"] = (OUT/"Runway-Macro.png", 1)
    asphalt["occlusionTexture"] = (OUT/"Runway-Macro.png", 1)
    asphalt["emissiveTexture"] = (OUT/"Runway-LampPools.png", 1)
    return {
        "road":wet_asphalt_material(asphalt),
        "concrete":mat("Cast-in-place concrete",(.83,.82,.74),.05,.79,maps("Pier")),
        "darker":mat("Water-marked prefabs",(.42,.46,.45),.06,.86,maps("Pier")),
        "rock":mat("Drowned basalt",(.79,.80,.75),.0,.87,maps("Basalt")),
        "steel":mat("Hot rolled steel",(.66,.72,.72),.88,.66,maps("Steel")),
        "black":mat("Phosphated steel",(.092,.123,.132),.74,.53,maps("Steel")),
        "copper":mat("Oxide primer / weathered zinc",(.48,.19,.081),.73,.68,maps("Steel")),
        "paint":mat("Traffic ochre",(.82,.52,.14),.0,.62),
        "stripe":mat("Titanium road paint",(.65,.71,.65),.0,.69),
        "water":mat("Wind-roughened seawater",(.028,.058,.063),.47,.42,
                    {"normalTexture":OUT/"Water-Normal.png"}),
        "amber":mat("Warm sodium tube",(.21,.11,.019),.03,.36,emission=(1,.49,.11,2.7)),
        "cool":mat("Industrial arc tube",(.17,.25,.30),.04,.40,emission=(.28,.75,1,1.9)),
        "red":mat("Aviation beacon",(.22,.012,.010),.0,.42,emission=(1,.055,.02,2.0)),
        "white":mat("Service floodlight",(.2,.2,.18),.0,.42,emission=(1,.91,.72,2.2)),
    }


def road_moisture(shadows):
    """Paint irregular drainage pools and the wet film directly into the unique deck UVs."""
    height,width = 4096,256
    rng = np.random.default_rng(11283)
    def field(shape):
        normal = rng.random(shape,dtype=np.float32)
        tile = Image.fromarray(normal)
        return np.clip(np.array(tile.resize((width,height),Image.Resampling.BICUBIC),dtype=np.float32),0,1)
    x = (np.arange(width)+.5)*30.8/width-15.4
    s = ROAD_START+(np.arange(height)+.5)*(ROAD_END-ROAD_START)/height
    transverse, longitudinal = np.meshgrid(x,s)
    broad = field((75,13))
    medium = field((262,37))
    drainage = np.exp(-((np.abs(transverse)-13.84)/1.7)**2)
    pools = np.zeros((height,width),dtype=np.float32)
    fringe = np.zeros_like(pools)

    def eased(value):
        t = np.clip(value,0,1)
        return t*t*(3-2*t)

    def paint(station, offset, reach, radius, tilt, depth):
        rows = slice(np.searchsorted(s,station-reach*1.68),np.searchsorted(s,station+reach*1.68))
        z = (s[rows,None]-station)/reach
        u = (x[None,:]-offset-tilt*z)/radius
        contour = u*u+z*z+.27*np.sin(2.9*z+1.7*u)+.18*np.sin(4.1*z-1.6*u)
        # Drainage and the local asphalt texture soften the shoreline unevenly.
        contour += .22*(medium[rows]-.5)+.13*(broad[rows]-.5)
        body = depth*eased((1.26-contour)/.88)
        shoulder = .32*depth*eased((1.93-contour)/1.43)
        pools[rows] = np.maximum(pools[rows],body)
        fringe[rows] = np.maximum(fringe[rows],shoulder)

    # The road crown drains toward the rails. Keep only occasional elongated
    # pools in that channel, with a shallow wet film between them.
    for side in (-1,1):
        station = ROAD_START+rng.uniform(0,14)
        while station < ROAD_END:
            paint(station,side*rng.uniform(13.60,14.55),rng.uniform(5.6,13.8),
                  rng.uniform(.55,1.19),rng.uniform(-.40,.40),rng.uniform(.60,.93))
            station += rng.uniform(15.0,38.0)
    # Depressions under the open-air dispatch trusses and bridges are
    # wide enough to show the reflected geometry from the normal chase camera.
    for station,offset,reach,radius,tilt in (
        (-5,0.3,18,5.2,-1.4), (32,-2.7,13,4.0,1.1), (163,2.8,16,5.1,-1.5),
        (181,-6.2,12,3.7,1.3), (592,.8,13,4.6,-1.4),
        (1193,2.3,18,5.3,-1.6), (1345,-1.0,17,5.1,1.8), (1745,.2,24.5,6.4,-1.2),
    ):
        paint(station,offset,reach,radius,tilt,.96)
    # Feather the approach to both portals while keeping the whole roofed
    # sector, including the service hall, free of standing water.
    outside = 1-eased((longitudinal-584)/25)+eased((longitudinal-1181)/25)
    pools *= outside
    fringe *= outside
    outdoor_film = .18*broad+.13*medium+drainage*(.29+.31*broad)
    indoor_film = np.minimum(.64*outdoor_film,.22)
    film = indoor_film+(outdoor_film-indoor_film)*outside
    wet = 1-(1-film)*(1-fringe)*(1-pools)
    channels=np.zeros((height,width,3),dtype=np.uint8)
    occlusion = 255-29*wet**1.2-39*pools**1.6
    # Soften the sky fill inside cast shadows using the existing occlusion
    # channel. Wetness, standing water and the live mirror use other channels.
    shade = np.asarray(shadows.resize((width,height),Image.Resampling.BILINEAR),dtype=np.float32)/255
    channels[:,:,0] = np.uint8(np.rint(occlusion*(1-.46*shade**1.25)))
    # Keep the uneven sheen painted by the non-repeating moisture fields.
    # The driest aggregate scatters light a little more than the damp patches.
    exposed = 1-eased((wet-.10)/.225)
    roughness = .586-.413*wet+.044*exposed
    channels[:,:,1] = np.uint8(np.rint(255*roughness))
    # The road is dielectric (metallic factor zero), leaving B available for
    # the coherent water surface independently of the material roughness.
    channels[:,:,2] = np.uint8(np.rint(255*pools))
    Image.fromarray(channels).save(OUT/"Runway-Macro.png")


ROAD_START, ROAD_END = -120, 2220
RAIL_LAMP_SPACING, RAIL_LAMP_X, RAIL_LAMP_Y = 8, 15.54, .43


def enclosed_tunnel(distance):
    return 610 <= distance < 1180 and not 824 <= distance < 944


def road_lamp_pools():
    """Stationary, texel-filtered light spill from the same fixtures as the rail mesh."""
    height, width = 4096, 128
    x = (np.arange(width)+.5)*30.8/width-15.4
    s = ROAD_START + (np.arange(height)+.5)*(ROAD_END-ROAD_START)/height
    deck = np.zeros((height,width,3), dtype=np.float32)
    for station in range(ROAD_START, ROAD_END, RAIL_LAMP_SPACING):
        rows = slice(np.searchsorted(s,station-5),np.searchsorted(s,station+5))
        station_falloff = np.exp(-((s[rows]-station)/1.6)**2)
        # The wall-mounted guide lamp sits just inside the guardrail. Its pool
        # extends inward over the asphalt rather than being centered in the lane.
        edge = np.abs(x) - (RAIL_LAMP_X-1.0)
        cross_falloff = np.exp(-(edge/1.25)**2)
        tint = (.005,.022,.039) if enclosed_tunnel(station) else (.052,.024,.007)
        deck[rows] += station_falloff[:,None,None]*cross_falloff[None,:,None]*np.array(tint)
    srgb = np.where(deck <= .0031308, 12.92*deck, 1.055*deck**(1/2.4)-.055)
    Image.fromarray(np.uint8(np.clip(np.rint(srgb*255),0,255))).save(OUT/"Runway-LampPools.png")


def optical_assets():
    y,x = np.mgrid[0:256,0:256]/256*math.tau
    heights = .033*np.sin(4*x+y)+.040*np.sin(3*x+8*y)+.021*np.sin(11*x-6*y)+.006*np.cos(17*x+23*y)
    dx = np.roll(heights,1,axis=1)-np.roll(heights,-1,axis=1)
    dy = np.roll(heights,1,axis=0)-np.roll(heights,-1,axis=0)
    normals = np.stack((dx*18,dy*18,np.ones_like(heights)),axis=-1)
    normals /= np.linalg.norm(normals,axis=-1,keepdims=True)
    Image.fromarray(np.uint8(127.5+normals*127.5)).save(OUT/"Water-Normal.png")

    y,x = np.mgrid[-1:1:256j,-1:1:256j]
    radial = x*x+y*y
    edge = np.maximum(0,1-radial)
    fog = np.exp(-6*y*y)*edge**1.1 * (.56+.18*np.sin(5*x+7*y)+.11*np.cos(19*x-11*y))
    flare = np.exp(-7*radial)*edge**2
    glare = np.exp(-45*y*y-2.8*x*x)*edge**3*.32 + flare*.7
    sprites = [
        ("Fog",(119,154,159),fog*.53),
        ("GoldGlare",(255,176,109),glare*.91),
        ("CyanGlare",(125,215,255),glare*.72),
        ("Shadow",(8,12,15),np.exp(-3.6*radial)*edge**2*.67),
        ("Shaft",(154,204,214),np.exp(-8*x*x)*edge**1.8*.31),
        ("Steam",(187,206,205),fog*.53),
    ]
    for name,rgb,opacity in sprites:
        pixels = np.empty((256,256,4),dtype=np.uint8)
        pixels[:,:,:3] = rgb
        pixels[:,:,3] = np.uint8(np.clip(opacity,0,1)*255)
        path = PRODUCTION_FACILITY / (name+".png")
        Image.fromarray(pixels).save(path)
        mesh=Mesh()
        if name=="Shadow":
            mesh.face(name,[(-.5,0,.5),(.5,0,.5),(.5,0,-.5),(-.5,0,-.5)],[(0,1),(1,1),(1,0),(0,0)])
        else:
            mesh.face(name,[(-.5,-.5,0),(.5,-.5,0),(.5,.5,0),(-.5,.5,0)],[(0,1),(1,1),(1,0),(0,0)])
        destination = PRODUCTION_FACILITY if name == "GoldGlare" else OUT
        mesh.write(name,{name:mat(name,(1,1,1),0,1,{"baseColorTexture":path},unlit=True,blend=True)},
                   image=True,directory=destination)


def guide(start,end):
    mesh = Mesh(lambda p: road(-p[2],p[0],p[1]))
    for s in range(start,end,4):
        in_tunnel = enclosed_tunnel(s)
        a,b=-s,-min(end,s+4)
        for left,right in [(-15.4,-8),(-8,0),(0,8),(8,15.4)]:
            corners = [(left,a),(right,a),(right,b),(left,b)]
            mesh.face("road",[(x,0,z) for x,z in corners],
                      [(x/5+z*.008,-z/5+x*.019) for x,z in corners],
                      uv1=[((x+15.4)/30.8,(-z-ROAD_START)/(ROAD_END-ROAD_START)) for x,z in corners])
        for side in (-1,1):
            mesh.box("concrete",side*16.2,-.49,(a+b)/2,1.65,1.06,a-b)
            mesh.box("black",side*15.8,.25,(a+b)/2,.42,.56,a-b)
            mesh.box("steel",side*16.6,1.01,(a+b)/2,.13,.16,a-b)
            mesh.box("steel",side*16.6,.67,(a+b)/2,.10,.12,a-b)
            if s%RAIL_LAMP_SPACING==0:
                mesh.box("steel",side*16.6,.62,a,.18,1.02,.23)
                mesh.box("paint",side*14.85,.015,(a+b)/2,.13,.03,a-b)
                mesh.box("cool" if in_tunnel else "amber",side*RAIL_LAMP_X,RAIL_LAMP_Y,a,.12,.14,.63)
            if s%12==0:
                mesh.box("stripe",side*4.5,.014,a,.104,.025,2.1)
            if in_tunnel:
                mesh.box("darker",side*19.1,6.25,(a+b)/2,1.3,13.8,a-b)
                mesh.box("concrete",side*16.9,12,(a+b)/2,4.7,1.4,a-b,.2)
        if in_tunnel:
            mesh.box("darker",0,13.8,(a+b)/2,38,1.04,a-b)
    for s in range(start+4,end,20):
        in_tunnel = enclosed_tunnel(s)
        z=-s
        for side in (-1,1):
            if not in_tunnel:
                mesh.box("concrete",side*16.6,-7,z,4.1,14,6.5,.6)
                mesh.box("darker",side*16.3,-2.25,z,6.3,1.98,8,.34)
                mesh.bar("black",(side*16.6,-12,z+2.2),(side*10,-1.3,z-5),.32)
            else:
                x=side*18.4
                mesh.box("concrete",x,5.8,z,1.15,11.6,2.6,.14)
                for y,r in ((2.1,.57),(3.39,.46),(9.3,.25)):
                    mesh.tube("copper" if y==2.1 else "black",(x,y,z+9.75),(x,y,z-9.75),r,10)
                    mesh.tube("steel",(x,y,z+2),(x,y,z+1.65),r*1.24,10)
                mesh.box("black",side*17.8,9.8,z,.54,.39,5.5,.07)
                mesh.box("cool",side*17.48,9.64,z,.085,.125,3.9)
                mesh.box("paint",side*18.31,.59,z,1.2,.09,2.1)
        if in_tunnel and s%40<20:
            mesh.box("steel",0,11.8,z,39,.78,1.4,.16)
            for x in (-12,12):
                mesh.box("white",x,11.38,z,3.75,.08,.28)
    return mesh


class FinishGateMesh(Mesh):
    """Map the piers and lintel through one unique, continuous elevation chart."""

    def face(self, material, points, uv=None, normals=None, uv1=None):
        if uv is None and material in ("concrete","darker"):
            a,b,c = points[:3]
            axis = int(np.argmax(np.abs(np.cross(np.subtract(b,a),np.subtract(c,a)))))
            if axis == 2:
                uv = [(.018 + .716*(x+30)/60, .022 + .956*(36-y)/42)
                      for x,y,z in points]
            elif axis == 0:
                uv = [(.764 + .216*(z+10)/20, .022 + .956*(36-y)/42)
                      for x,y,z in points]
            else:
                uv = [(.764 + .216*(z+10)/20, .022 + .956*(30-x)/60)
                      for x,y,z in points]
        super().face(material,points,uv,normals,uv1)


def finish_concrete_maps(folder):
    """Broad salt-weathering and wet-footing details in the finish elevation."""
    size = 1024
    rng = np.random.default_rng(192082)
    def field(rows, cols):
        values = rng.normal(0,1,(rows,cols)).astype(np.float32)
        return np.array(Image.fromarray(values).resize((size,size),Image.Resampling.BICUBIC))

    gy,gx = np.mgrid[0:size,0:size].astype(np.float32)
    u,v = (gx+.5)/size,(gy+.5)/size
    x = (u-.018)/.716*60-30
    y = 36-(v-.022)/.956*42
    macro = field(8,13)
    medium = field(22,32)
    pores = field(194,198)
    face = u < .75

    dark = np.zeros_like(x)
    deposits = np.zeros_like(x)
    for cx,cy,rx,ry,dense in [
        (-18,23,8.6,6.5,.50), (12,19.6,12,5.2,.44), (21.7,14,4.2,7,.40),
        (-22,9.7,3.2,5.3,.30), (2.8,24.4,7.1,2.1,.35), (27,4.2,4.5,4.7,.27),
    ]:
        boundary = ((x-cx)/rx)**2 + ((y-cy)/ry)**2 + .32*medium + .23*macro
        dark += dense*np.clip((1.20-boundary)*.82,0,1)
    for cx,cy,rx,ry in [(-5.0,23,8.6,2.6),(18,24.6,6.3,2.7),(-21.5,16.5,3.7,5.5),(24,10.8,2.4,7.4)]:
        boundary = ((x-cx)/rx)**2 + ((y-cy)/ry)**2 + .51*medium
        deposits += .64*np.clip(1-boundary,0,1)

    rain = np.zeros_like(x)
    iron = np.zeros_like(x)
    salts = np.zeros_like(x)
    contact = np.zeros_like(x)
    # The strongest patches originate at actual bracket bolts and the aerial
    # bases. Rust stays in the wet centre while mineral deposits mark its edge.
    for cx,cy,width,length,gain,rust,mineral in [
        (-26.0,22,.82,7.4,.91,.87,.14),(-23.0,15,.91,6.0,.87,.47,.87),
        (-20.0,9,.71,5.4,.86,.77,.30),(-25.1,9,.49,3.2,.49,.15,.52),
        (-23.0,3,.78,2.7,.67,.66,.29),
        (20.0,22,1.12,8.0,.75,.83,.43),(26.0,15,.78,7.1,.91,.92,.67),
        (23.0,9,.82,5.1,.80,.49,.85),(20.3,9,.67,3.7,.67,.40,.46),
        (23.0,3,.58,2.9,.63,.50,.26),
        (-13,26.78,.94,6.8,.64,.61,.64),(-8.8,25.1,1.12,5.3,.23,.08,.48),
        (13,26.78,.72,7.6,.65,.62,.36),(17.66,26.6,1.13,6.2,.39,.24,.33),
        (-10,17.5,.67,2.5,.49,.26,.43),(14.19,17.5,.76,2.8,.57,.25,.25),
    ]:
        drop = cy-y
        drift = .069*drop*np.sin(cx*.57) + .19*medium
        width_at_y = width*np.clip(.95+.11*drop,.65,1.83)
        offset = (x-cx-drift)/width_at_y
        fade = np.clip(1-drop/length,0,1)**1.14
        trace = fade*np.clip((drop+.13)*3.2,0,1)*np.clip(.84+.24*medium,.35,1.08)
        stream = np.exp(-offset**2)*trace
        rain += gain*stream
        iron += rust*stream*np.clip(.73+.25*medium,.23,1.15)
        salts += mineral*np.maximum(0,np.exp(-.42*offset**2)-.66*np.exp(-1.36*offset**2))*trace
        contact += .34*np.exp(-((x-cx)/(width+.54))**2-((drop-.13)/.45)**2)

    def window(lo,hi,coordinate,softness):
        return np.clip((coordinate-lo)/softness,0,1)*np.clip((hi-coordinate)/softness,0,1)

    # Three staggered cast lifts. Each profile has a shallow recess, a slightly
    # chalkier lip, and a broad tonality change across the pour rather than ink.
    joint = np.zeros_like(x)
    lip = np.zeros_like(x)
    cast = np.zeros_like(x)
    for d,span in [
        (y-12.7,window(-28.5,-18.6,x,.85)),
        (y-10.9,window(18.6,28.5,x,.85)),
        (y-20.5,window(-23.5,7.82,x,1.02)),
        (y-22.2,window(6.82,24.0,x,1.02)),
        (x-7.34,window(20.24,22.43,y,.35)),
    ]:
        d = d+.10*medium+.040*macro
        joint += span*np.exp(-(d/.44)**2)
        lip += span*np.exp(-((d-.48)/.35)**2)
        cast += span*(np.exp(-((d-1.36)/1.16)**2)-.65*np.exp(-((d+1.72)/1.61)**2))
    joint,lip = np.minimum(1,joint),np.minimum(1,lip)

    # Soft seams around the jambs and under the projecting black light bar.
    contact += .50*np.exp(-((y-16.52)/.75)**2)*np.clip((18.15-np.abs(x))*.53,0,1)
    contact += .33*np.exp(-((np.abs(x)-18.52)/.49)**2)*np.clip((21-y)*.29,0,1)
    contact += .20*np.exp(-((y-15.05)/1.2)**2)*np.exp(-((np.abs(x)-21.3)/3.3)**2)
    tide_level = 1.34 + .21*np.sin(x*.58) + .28*medium
    submerged = .73*np.clip((tide_level-y)*.82+.20,0,1)
    tide = np.exp(-((y-tide_level-.48)/.58)**2)*np.clip(.67+.30*medium,.05,1)
    grime = np.clip(dark + rain*.79 + submerged*.64,0,1.12)
    damp = np.clip(rain*.64+submerged+.19*dark,0,1)
    rust = np.clip(iron,0,.93)
    lime = np.clip(deposits+.81*salts,0,1)

    tone = np.array((133,134,126),dtype=np.float32)
    broad = np.clip(7.7*macro+3.4*medium+1.1*pores,-31,30)
    arch = (tone + broad[:,:,None] - grime[:,:,None]*np.array((39,34,27))
            - rust[:,:,None]*np.array((3,20,33))
            - contact[:,:,None]*np.array((12,12,11))
            + lime[:,:,None]*np.array((19,21,20))
            + tide[:,:,None]*np.array((7,8,5))
            - joint[:,:,None]*np.array((22,22,19))
            + lip[:,:,None]*np.array((11,11,8))
            + cast[:,:,None]*np.array((13,12,10)))
    return_tone = tone-4+broad[:,:,None]*.86-submerged[:,:,None]*np.array((11,13,10))
    albedo = np.where(face[:,:,None],arch,return_tone)

    rough = np.where(face,.76+.035*macro+.021*medium-.25*damp+.066*lime+.041*lip,
                     .785+.046*macro-.132*submerged)
    ao = np.where(face,.964-.21*contact-.076*joint-.040*dark,.958+.018*medium)
    orm = np.stack((np.clip(ao,.76,1),np.clip(rough,.49,.88),np.zeros_like(rough)),axis=-1)

    uneven = .09*medium + .11*pores + np.where(face,.15*lime-.13*dark-.28*joint+.087*lip,0)
    dy,dx = np.gradient(uneven)
    normal = np.stack((-1.3*dx,1.3*dy,np.ones_like(dx)),axis=-1)
    normal /= np.linalg.norm(normal,axis=-1,keepdims=True)

    def pixels(values):
        return np.uint8(np.clip(np.rint(values),0,255))
    Image.fromarray(pixels(albedo)).save(folder/"FinishConcrete-Base.jpg",quality=92,subsampling=0)
    Image.fromarray(pixels(orm*255)).save(folder/"FinishConcrete-ORM.png")
    Image.fromarray(pixels((normal*.5+.5)*255)).save(folder/"FinishConcrete-Normal.png")
    return dict(baseColorTexture=folder/"FinishConcrete-Base.jpg",
                normalTexture=folder/"FinishConcrete-Normal.png",
                metallicRoughnessTexture=folder/"FinishConcrete-ORM.png",
                occlusionTexture=folder/"FinishConcrete-ORM.png")


def finish_gate():
    folder = OUT/"Maps"
    folder.mkdir(exist_ok=True)
    concrete = finish_concrete_maps(folder)
    steel = dict(baseColorTexture=folder/"Steel-Base.jpg",normalTexture=folder/"Steel-Normal.jpg",
                 metallicRoughnessTexture=folder/"Steel-ORM.png",occlusionTexture=folder/"Steel-ORM.png")
    portal({
        "concrete":mat("Salt-aged finish arch concrete",(.83,.82,.78),0,1,concrete),
        "darker":mat("Weathered finish arch return",(.58,.60,.57),0,1,concrete),
        "black":mat("Dark finish lintel hardware",(.121,.150,.153),.74,.56,steel),
        "amber":mat("Warm sodium tube",(.21,.11,.019),.03,.36,emission=(1,.49,.11,2.7)),
        "steel":mat("Finish arch zinc rail",(.68,.70,.68),.87,.43,steel),
        "red":mat("Aviation beacon",(.22,.012,.010),.0,.42,emission=(1,.055,.02,2.0)),
    },finish=True)


def portal(mats, finish=False):
    m=FinishGateMesh() if finish else Mesh()
    for side in (-1,1):
        x=side*23
        m.box("concrete",x,11,0,9,30,10,.65)
        m.box("darker",x+side*4.1,15,-.7,2.4,39,17,.7)
        m.box("black",side*18.5,10,4.65,.69,21,1.8,.13)
        m.box("amber",side*18,10,5.6,.20,17,.12)
        for level in (3,9,15,22):
            m.box("steel",x,level,5.1,7.8,.4,1.9,.16)
            m.box("black",x,level+.58,5.9,7.4,.08,.12)
            for u in (-3,0,3):
                m.box("steel",x+u,level+.28,5.9,.07,.62,.07)
        m.box("red",x,27,4.5,.62,.45,.62)
    m.box("concrete",0,21,0,48,12,11,1.1)
    m.box("black",0,17.3,5.7,36,1.45,1.4,.14)
    for x in range(-16,17,4):
        m.box("amber",x,17.4,6.45,2.9,.18,.08)
    for x in (-13,13):
        m.tube("steel",(x,28,5.2),(x,42,5.2),.19,8)
        m.box("red",x,42.1,5.2,.34,.27,.34)
    m.write("FinishGate" if finish else "Floodgate",mats)


def yard(mats):
    m=Mesh()
    # Two riveted surge vessels with a trussed service bridge overhead.
    for side in (-1,1):
        x=side*33
        for z in (-19,11):
            m.box("concrete",x,-5,z,19,8,19,.7)
            m.tube("steel",(x,-1,z),(x,18,z),8.1,32)
            m.tube("copper",(x,11,z),(x,18.4,z),8.18,32)
            m.tube("black",(x,18.25,z),(x,18.61,z),8.45,32,7.92)
            m.tube("steel",(x,2,z),(x,2.27,z),8.33,32,7.7)
            for i in range(16):
                angle=i*math.tau/16
                ex,ez=x+8.17*math.cos(angle),z+8.17*math.sin(angle)
                m.tube("black",(ex,1,ez),(ex,17.5,ez),.13,6)
            m.tube("black",(x,18,z),(x,28,z),1.1,16)
            m.tube("steel",(x,28,z),(side*18,28,z),1.06,16)
            m.box("red",x,19.1,z+5.7,.48,.43,.52)
        m.box("concrete",side*19,8,-10,1.8,19,4.2,.25)
    for z in (-11,-8):
        for y in (16,19.6):
            m.bar("steel",(-35,y,z),(35,y,z),.30)
        for x in range(-34,34,4):
            m.bar("black",(x,16,z),(x+2,19.6,z),.19)
            m.bar("black",(x+2,19.6,z),(x+4,16,z),.19)
    for x in (-12,-6,0,6,12):
        m.box("white",x,15.8,-8.2,2.2,.10,.24)
    m.write("TurbineYard",mats)


def tower(mats):
    m=Mesh()
    m.box("darker",0,-3,0,14,5,14,.5)
    m.box("concrete",0,7,0,6.2,20,9,.55)
    m.box("black",0,12,4.52,5.1,4.3,.23,.18)
    m.box("copper",0,12,4.64,4.2,.42,.22)
    m.box("steel",0,17,0,7,1.2,10,.65)
    for x in (-2,2):
        m.tube("steel",(x,17,0),(x,28,0),.15,8)
        m.box("red",x,28,0,.35,.4,.35)
    for i in range(6):
        m.box("black",0,1.6+i*.8,4.55,3.4,.15,.27)
    m.write("RelayTower",mats)


def crown(mats):
    m=Mesh()
    core=Mesh()
    m.tube("black",(0,0,-3.1),(0,0,3.1),28.0,52,24.15)
    m.tube("steel",(0,0,-3.35),(0,0,3.42),27,52,25.58)
    m.tube("copper",(0,0,3.42),(0,0,3.72),26.10,52,25.62)
    m.tube("amber",(0,0,3.72),(0,0,3.80),25.67,52,25.50)
    core.tube("steel",(0,0,-1.8),(0,0,1.2),22.7,48,22.12)
    for i in range(40):
        q=i*math.tau/40
        ux,uy=math.cos(q),math.sin(q)
        m.bar("black",(ux*24.3,uy*24.3,3.63),(ux*27.5,uy*27.5,3.63),.30)
        if i%5==0:
            core.bar("cool",(ux*20.2,uy*20.2,1.45),(ux*22.6,uy*22.6,1.45),.31)
    for side in (-1,1):
        for z in (-7,7):
            m.bar("steel",(side*18,-20,z),(side*25,-6,z),1.4)
    m.write("PressureRing",mats)
    core.write("Rotor",mats)


def ocean(mats):
    m=Mesh()
    for x in range(-256,576,128):
        for z in range(-2176,192,128):
            m.face("water",[(x,-12,z+128),(x+128,-12,z+128),(x+128,-12,z),(x,-12,z)],
                   [(x/25,(z+128)/25),((x+128)/25,(z+128)/25),((x+128)/25,z/25),(x/25,z/25)])
    m.write("Basin",mats)


def launch_bay(mats):
    m=Mesh()
    for side in (-1,1):
        for z in (-25,-12,15):
            m.box("steel",side*18,6,z,1.05,13.2,1.25,.18)
            m.box("concrete",side*18,.27,z,2.3,.54,2.7,.25)
            m.box("black",side*17.9,8,z,1.35,1.16,1.35,.16)
            m.box("white",side*17.2,7.96,z,.13,.26,.43)
        m.tube("copper",(side*17.75,11.7,19),(side*17.75,11.7,-28),.39,16)
    for z in (-25,15):
        m.box("steel",0,12.4,z,38,1,1.35,.20)
        for x in (-14,-6,6,14):
            m.box("white",x,11.88,z,.92,.08,.52)
    m.write("LaunchBay",mats)


def geology(mats):
    # Broad joined contours back the hero photogrammetry faces, filling the
    # clipped edges and giving the reservoir a continuous catchment profile.
    def point(s,u,side):
        shore = 47 + 11*math.sin(s/85+side) + 7*math.cos(s/53+2*side)
        x = side*(shore+u)
        broad = 65 + 17*math.sin(s/106+2*side) + 16*math.cos(s/63+side)
        valley = max(0.2,min(1.0,(abs(s-1501) / 147)))
        rise = (1-math.exp(-u/74))**1.58*broad*valley
        undulate = (3.9*math.sin(s/17+u/20)+3.7*math.cos(s/31-u/12)
                     +2.1*math.sin(s/9+u/6))*(1-math.exp(-u/13))
        return np.array(road(s,x,-13+rise+undulate))
    terrain=Mesh()
    for index,(start,end) in enumerate(((-180,120),(120,370),(370,670),
                                        (1110,1390),(1390,1660),(1660,2070))):
        m=Mesh()
        for side in (-1,1):
            longitudinal=range(start,end+1,5)
            cross=range(0,241,6)
            def sample(s,u):
                p=point(s,u,side)
                along=point(s+.5,u,side)-point(s-.5,u,side)
                across=point(s,u+.5,side)-point(s,max(0,u-.5),side)
                normal=np.cross(across,along)*side
                normal/=np.linalg.norm(normal)
                return p,(p[0]/14,(s+p[1]*.71)/14),normal
            samples={(s,u):sample(s,u) for s in longitudinal for u in cross}
            for s in list(longitudinal)[:-1]:
                for u in list(cross)[:-1]:
                    order=[(s,u),(s,u+6),(s+5,u+6),(s+5,u)]
                    if side<0:
                        order.reverse()
                    rows=[samples[key] for key in order]
                    m.face("rock",[p for p,_,_ in rows],[uv for _,uv,_ in rows],
                           [n for _,_,n in rows])
        terrain.add_section(index,m)
    terrain.write("Catchment",mats,indexed=True)
    from terrain_contacts import TerrainContacts, bake_catchment

    bake_catchment(OUT/"Catchment.glb",TerrainContacts())


def sky():
    path = PRODUCTION_FACILITY / "CloudDeck.jpg"
    m=Mesh()
    n,maps = 72,20
    def sample(i,j):
        yaw = (i/n*2-1)*math.pi
        pitch = (j/maps*146-73)*math.pi/180
        r = 710
        p = (-r*math.sin(yaw)*math.cos(pitch),r*math.sin(pitch),-r*math.cos(yaw)*math.cos(pitch))
        v = min(.997,max(.003,.72-.80*math.degrees(pitch)/65))
        return p,(.5-.473*math.sin(yaw*.95),v)
    for i in range(n):
        for j in range(maps):
            corners=[sample(i,j),sample(i+1,j),sample(i+1,j+1),sample(i,j+1)]
            m.face("sky",[p for p,_ in corners],[uv for _,uv in corners])
    material,tex=mat("Far cloud deck",(1,1,1),0,1,{"baseColorTexture":path},unlit=True)
    material["doubleSided"]=True
    m.write("Sky",{"sky":(material,tex)},image=True)


def details(mats):
    m=Mesh()
    m.box("black",0,.43,0,6.6,.85,2.85,.12)
    m.box("steel",0,1.0,0,6.22,1.35,2.35,.27)
    m.box("copper",0,1.2,1.21,5.94,.92,.14,.10)
    m.box("black",0,1.29,1.33,5.82,.28,.12,.07)
    for side in (-1,1):
        x=side*2.76
        m.tube("steel",(x,0,0),(x,1.91,0),.37,10)
        m.tube("paint",(x,1.58,0),(x,1.84,0),.41,10)
        m.box("red",x,1.42,1.41,.25,.12,.08)
        for i in range(4):
            x=side*(.31+i*.61)
            m.bar("paint",(x,1.56,1.35),(x-.23,.91,1.35),.055)
    for x in (-1.9,0,1.9):
        m.box("red",x,1.3,1.43,1.05,.062,.04)
    m.write("Roadblock",mats)

    m=Mesh()
    m.tube("steel",(0,0,-.28),(0,0,.28),1.89,24,1.62)
    m.tube("cool",(0,0,.29),(0,0,.41),1.75,24,1.67)
    m.tube("black",(0,0,-.19),(0,0,.37),.84,12,.64)
    m.tube("white",(0,0,.38),(0,0,.44),.66,12,.55)
    m.tube("cool",(0,0,-.47),(0,0,.53),.42,12)
    for i in range(6):
        phase=i*math.tau/6
        ux,uy=math.cos(phase),math.sin(phase)
        m.bar("steel",(.76*ux,.76*uy,.02),(1.74*ux,1.74*uy,-.07),.079)
        m.box("paint",1.84*ux,1.84*uy,.34,.17,.17,.105)
    m.write("RecoveryCore",mats)

    v,u=np.mgrid[0:1:384j,-1:1:160j]
    width=.44+.41*v
    turbulence=.72+.16*np.sin(6*v+7*u)+.10*np.cos(23*v-9*u)
    opacity=np.exp(-5.6*(u/width)**2)*np.maximum(0,1-v)**1.6*turbulence
    heat=np.exp(-11*v)
    rgb=np.empty((384,160,4),dtype=np.uint8)
    rgb[:,:,0]=np.uint8(38+208*heat)
    rgb[:,:,1]=np.uint8(147+98*heat)
    rgb[:,:,2]=255
    rgb[:,:,3]=np.uint8(np.minimum(1,opacity)*241)
    trail=PRODUCTION_FACILITY / "IonTrail.png"
    Image.fromarray(rgb).save(trail)
    m=Mesh()
    for offset in (-1.42,1.42):
        for i in range(4):
            angle=i*math.pi/4
            x,y=math.cos(angle)*.56,math.sin(angle)*.56
            m.face("trail",[(offset-x,-.07-y,2.58),(offset+x,-.07+y,2.58),
                            (offset+x*1.5,-.07+y*1.5,7.8),(offset-x*1.5,-.07-y*1.5,7.8)],
                   [(0,0),(1,0),(1,1),(0,1)])
    m.write("IonTrail",{"trail":mat("Ion exhaust / hot core and turbulent falloff",(1,1,1),0,1,
                                    {"baseColorTexture":trail},unlit=True,blend=True)},image=True)

def main():
    optical_assets()
    road_lamp_pools()
    mats=materials()
    write_floodway(mats)
    portal(mats)
    finish_gate()
    yard(mats)
    tower(mats)
    crown(mats)
    ocean(mats)
    launch_bay(mats)
    details(mats)
    geology(mats)
    sky()


def write_floodway(mats, paving_only=False):
    from road_shadows import bake
    atlas, shaded_sections, shadows = bake(ART,ROAD_START,ROAD_END)
    road_moisture(shadows)
    paint, road_maps = mats["road"]
    mats = {**mats,"road_shaded":(paint,{**road_maps,"baseColorTexture":(atlas,1)})}
    paving, floodway = Mesh(), Mesh()
    for i,start in enumerate(range(ROAD_START,ROAD_END,180)):
        section = guide(start,start+180)
        key = "road_shaded" if i in shaded_sections else "road"
        paving.parts[(i,key)] = section.parts.pop("road")
        if not paving_only:
            floodway.add_section(i,section)
    paving.write("WetAsphalt",mats)
    if not paving_only:
        floodway.write("Floodway",mats)


def road_shadow_only():
    folder = OUT/"Maps"
    asphalt = dict(baseColorTexture=folder/"Runway-Base.jpg",normalTexture=folder/"Runway-Normal.jpg",
        metallicRoughnessTexture=(OUT/"Runway-Macro.png",1),occlusionTexture=(OUT/"Runway-Macro.png",1),
        emissiveTexture=(OUT/"Runway-LampPools.png",1))
    write_floodway({"road":wet_asphalt_material(asphalt)},paving_only=True)


if __name__ == "__main__":
    if sys.argv[1:] == ["--finish-gate"]:
        finish_gate()
    elif sys.argv[1:] == ["--road-shadows"]:
        road_shadow_only()
    elif sys.argv[1:] == ["--road-surface"]:
        write_floodway(materials(rebuild_maps=False))
    else:
        main()
