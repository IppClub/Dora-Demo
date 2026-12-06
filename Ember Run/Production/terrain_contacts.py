"""Bake rock and pier contact shadows into Catchment's vertex colors.

Run after regenerating Catchment with facility.py. Skyline also uses the same
lookup, and both builds derive scan placement from the runtime world.
"""
import json
import math
from pathlib import Path
import re
import struct

import numpy as np

from facility import road


ROOT = Path(__file__).resolve().parents[1]
KEY = np.array((-.643, .472, .604))
SHEAR = KEY[[0, 2]] / KEY[1]
CELL = 2.5
TAPS = ((0,0), (-1,0), (1,0), (0,-1), (0,1), (-1,-1), (1,-1), (-1,1), (1,1))
FOOT_REACH = 12.0
FOOT_CELLS = math.ceil(FOOT_REACH/CELL)
MARKER = "emberRunTerrainContactColors"


def ease(t):
    t = np.clip(t,0,1)
    return t*t*(3-2*t)


def read_glb(path):
    data = path.read_bytes()
    length, kind = struct.unpack_from("<II",data,12)
    if data[:4] != b"glTF" or kind != 0x4e4f534a:
        raise ValueError(f"Expected a binary glTF: {path}")
    return json.loads(data[20:20+length]), data[28+length:]


def positions(document, data, primitive):
    accessor = document["accessors"][primitive["attributes"]["POSITION"]]
    view = document["bufferViews"][accessor["bufferView"]]
    if accessor["type"] != "VEC3" or accessor["componentType"] != 5126:
        raise ValueError("Expected float VEC3 positions")
    return np.ndarray((accessor["count"],3),dtype="<f4",buffer=data,
                      offset=view.get("byteOffset",0)+accessor.get("byteOffset",0),
                      strides=(view.get("byteStride",12),4))


def scan_placements():
    text = (ROOT/"World.lua").read_text()
    section = text.split("local scans = {",1)[1].split("local terrain,",1)[0]
    for name,values in re.findall(r'\{"(Cliff-A|Cliff-B|Ridge)",([^{}]+)\}',section):
        s,x,y,sx,sy,sz,yaw = map(float,values.split(","))
        yield name,s,x,y,(sx,sy,sz),yaw


def scan_vertices(name):
    document,data = read_glb(ROOT/"Art"/"Scans"/f"{name}.glb")
    if len(document["nodes"]) != 1 or set(document["nodes"][0])-{"name","mesh"}:
        raise ValueError(f"Expected a single baked scan mesh: {name}")
    prims = document["meshes"][document["nodes"][0]["mesh"]]["primitives"]
    return np.concatenate([positions(document,data,primitive) for primitive in prims])


def route_rotation(station,yaw=0):
    # Route.yaw is negative atan of the analytic centerline slope.
    slope = 70/215*math.sin(station/215) + 30/121*math.cos(station/121)
    angle = math.radians(yaw)-math.atan(slope)
    c,s = math.cos(angle),math.sin(angle)
    return np.array(((c,0,s),(0,1,0),(-s,0,c)))


class HeightField:
    """A local light-space splat grid with a small filtered sampling kernel."""

    def __init__(self,points,shear):
        self.shear = shear
        projected = self.project(points)
        margin = (FOOT_CELLS+1)*CELL
        self.origin = projected.min(axis=0)-margin
        address = np.floor((projected-self.origin)/CELL).astype(int)
        width,height = address.max(axis=0)+FOOT_CELLS+2
        self.top = np.full((width,height),-10000.0)
        self.bottom = np.full((width,height),10000.0)
        np.maximum.at(self.top,tuple(address.T),points[:,1])
        np.minimum.at(self.bottom,tuple(address.T),points[:,1])

    def project(self,points):
        return points[:,[0,2]] - points[:,1,None]*self.shear

    def contact(self,points):
        # Signed distance from the occupied cells retains the rock foot at the
        # catchment's coarser vertex spacing. An overhang well above the
        # receiver contributes a directional shadow only.
        coords = (self.project(points)-self.origin)/CELL
        valid = np.all((coords>=0)&(coords<np.array(self.top.shape)),axis=1)
        coords = coords[valid]
        x,z = np.floor(coords).astype(int).T
        height = points[valid,1]
        shade = np.zeros(len(height))
        span = range(-FOOT_CELLS,FOOT_CELLS+1)
        for dx in span:
            for dz in span:
                cell_x = np.clip(x+dx,0,self.top.shape[0]-1)
                cell_z = np.clip(z+dz,0,self.top.shape[1]-1)
                along = np.maximum(0,np.abs(x+dx+.5-coords[:,0])-.5)
                across = np.maximum(0,np.abs(z+dz+.5-coords[:,1])-.5)
                gap = CELL*np.hypot(along,across)
                lateral = 1-ease((gap-1.75)/(FOOT_REACH-1.75))
                ceiling = ease((self.top[cell_x,cell_z]-height+.3)/4)
                separation = self.bottom[cell_x,cell_z]-height
                anchored = ceiling*(1-ease((separation-2)/8))
                shade = np.maximum(shade,lateral*anchored)
        result = np.zeros(len(points))
        result[valid] = shade
        return result

    def cast(self,points):
        address = np.floor((self.project(points)-self.origin)/CELL).astype(int)
        valid = np.all((address>=1)&(address<np.array(self.top.shape)-1),axis=1)
        x,z = address[valid].T
        y = points[valid,1]
        mask = np.zeros(len(points))
        for dx,dz in TAPS:
            delta = self.top[x+dx,z+dz] - y
            sample = ease((delta-1)/5)*(1-ease((delta-19)/25))
            mask[valid] += sample
        return mask/len(TAPS)


def rectangle_gap(xz, half_size):
    return np.linalg.norm(np.maximum(np.abs(xz)-half_size,0),axis=1)


class PierContact:
    """Box footing contact and a soft shaft projection on the actual slope."""

    def __init__(self,station,lateral,foot,shaft,z=0):
        self.rotation = route_rotation(station)
        self.origin = np.array(road(station,lateral,0)) + self.rotation@np.array((0,0,z))
        self.shear = (self.rotation.T@KEY)[[0,2]] / KEY[1]
        self.foot = foot
        self.shaft = shaft

    def strength(self,points):
        local = (points-self.origin)@self.rotation
        xz,y = local[:,[0,2]],local[:,1]
        half_x,half_z,floor = self.foot
        distance = rectangle_gap(xz,(half_x,half_z))
        grounded = 1-ease((floor-y-1.5)/5.5)
        contact = .50*grounded*(1-ease((distance-2)/11))

        half_x,half_z,bottom,top = self.shaft
        start,end = np.maximum(0,bottom-y),np.maximum(0,top-y)
        rise = np.clip((-xz@self.shear)/(self.shear@self.shear),start,end)
        cast_gap = rectangle_gap(xz+rise[:,None]*self.shear,(half_x,half_z))
        decay = 1-.53*ease((rise-9)/31)
        shadow = .37*(1-ease((cast_gap-1.5)/7.0))*decay*ease((top-y)/4)
        return np.maximum(contact,shadow)


def architectural_piers():
    # Intake foundations and shafts from dispatch.py, and the finish portal
    # and outer buttresses from facility.py. Use model-space half extents.
    for side in (-1,1):
        for station,lateral in ((141,29),(176,36),(222,29)):
            yield PierContact(station,side*lateral,(6.5,6.5,-14.2),(4.0,4.5,-3.5,27.5))
        yield PierContact(188,side*22.8,(1.25,1.65,-1.1),(1.25,1.65,-1.1,18.9))
        yield PierContact(1920,side*23,(4.5,5,-4),(4.5,5,-4,26))
        yield PierContact(1920,side*27.1,(1.2,8.5,-4.5),(1.2,8.5,-4.5,34.5),z=-.7)


class TerrainContacts:
    def __init__(self):
        self.scans = []
        self.piers = tuple(architectural_piers())
        vertices = {}
        for name,station,x,y,scale,yaw in scan_placements():
            if name not in vertices:
                vertices[name] = scan_vertices(name)
            points = (vertices[name]*scale)@route_rotation(station,yaw).T + road(station,x,y)
            self.scans.append((HeightField(points,np.zeros(2)),HeightField(points,SHEAR)))
        if not self.scans:
            raise ValueError("No static cliff placements in World.lua")

    def strength(self,points):
        shade = np.zeros(len(points))
        for base,projected in self.scans:
            contact = base.contact(points)
            shadow = projected.cast(points)
            shade = np.maximum(shade,.54*contact+.24*shadow*(1-contact))
        for pier in self.piers:
            shade = np.maximum(shade,pier.strength(points))
        return shade


def bake_catchment(path,contacts):
    document,data = read_glb(path)
    blob = bytearray(data)
    extras = document["asset"].setdefault("extras",{})
    rebake = extras.get(MARKER,False)
    affected = 0
    peak = 0.0
    for primitive in document["meshes"][0]["primitives"]:
        points = positions(document,data,primitive)
        shade = contacts.strength(points)
        colors = np.full((len(points),4),255,dtype=np.uint8)
        colors[:,:3] = np.rint(255*(1-shade[:,None]*np.array((1.0,.98,.88))))
        affected += int(np.count_nonzero(np.any(colors[:,:3]<255,axis=1)))
        peak = max(peak,float(shade.max()))
        attributes = primitive["attributes"]
        if "COLOR_0" in attributes:
            accessor = document["accessors"][attributes["COLOR_0"]]
            if not rebake or accessor["type"]!="VEC4" or accessor["componentType"]!=5121:
                raise ValueError("Catchment already has another vertex color layer")
            view = document["bufferViews"][accessor["bufferView"]]
            offset = view["byteOffset"]
            blob[offset:offset+colors.nbytes] = colors.tobytes()
        else:
            offset = len(blob)
            attributes["COLOR_0"] = len(document["accessors"])
            document["accessors"].append({"bufferView":len(document["bufferViews"]),
                "componentType":5121,"count":len(colors),"type":"VEC4","normalized":True})
            document["bufferViews"].append({"buffer":0,"byteOffset":offset,
                "byteLength":colors.nbytes,"target":34962})
            blob.extend(colors.tobytes())
    extras[MARKER] = True
    document["buffers"][0]["byteLength"] = len(blob)
    header = json.dumps(document,separators=(",",":")).encode()
    header += b" "*(-len(header)%4)
    staging = path.with_suffix(".tmp")
    staging.write_bytes(struct.pack("<4sIIII",b"glTF",2,28+len(header)+len(blob),
                                    len(header),0x4e4f534a)
                        +header+struct.pack("<II",len(blob),0x004e4942)+blob)
    staging.replace(path)
    print(f"{path.name}: {affected:,} vertex colors adjusted, peak {peak:.1%} linear attenuation")


if __name__ == "__main__":
    bake_catchment(ROOT/"Art"/"Facility"/"Catchment.glb",TerrainContacts())
