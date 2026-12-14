"""Bake the outdoor floodway's mid-distance cast shadows into its base color."""

import json
import math
import struct
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter


ROAD_HALF_WIDTH = 15.4
# Direction from the scene towards the corrected outdoor directional light.
SUN = np.array((-.643,.472,.604))
# Scoped to the two outdoor landmarks. Coordinates match World.lua.
ROCKS = (
    ("Cliff-A",108,-57,-17,1.59,3.6,4.8,100),
    ("Cliff-B",124,70,-16,2.6,4.5,2.2,-84),
    ("Cliff-B",259,-68,-16,2.6,3.6,3.5,80),
    ("Cliff-A",1830,-91,-28,2.3,6.4,4.4,77),
    ("Cliff-A",1980,72,-37,2.0,7.25,6.2,-102),
    ("Ridge",1877,72,-19,3.4,3.9,4.5,-78),
)


def centre(s):
    x = 70*(1-np.cos(s/215)) + 30*np.sin(s/121)
    height = 1.8*np.sin(s/123) + 9/(1+np.exp(-(s-1180)/58))
    slope = 70/215*np.sin(s/215) + 30/121*np.cos(s/121)
    return x,height,slope


def track_point(station, lateral, height):
    x,y,slope = centre(station)
    offset = lateral/np.hypot(1,slope)
    return np.stack((x+offset,y+height,-station+offset*slope),axis=-1)


def route_coordinates(x,z,start):
    station = start
    for _ in range(4):
        cx,_,slope = centre(station)
        curve = 70/215**2*np.cos(station/215)-30/121**2*np.sin(station/121)
        old_offset = x-cx
        station = station- (old_offset*slope-z-station) / (-1.0-slope*slope+old_offset*curve)
    cx,_,slope = centre(station)
    lateral = ((x-cx)+(z+station)*slope)/np.hypot(1,slope)
    return station,lateral


def project_rays(world):
    x,y,z = world.T
    station = -z
    for _ in range(5):
        _,deck_height,_ = centre(station)
        drop = np.maximum(0,y-deck_height)/SUN[1]
        station,lateral = route_coordinates(x-SUN[0]*drop,z-SUN[2]*drop,station)
    return np.stack((lateral,station),axis=-1),y-deck_height


def local_corners(x,y,z,width,height,depth):
    return np.array([(x+i*width*.5,y+j*height*.5,z+k*depth*.5)
                     for i in (-1,1) for j in (-1,1) for k in (-1,1)])


def placed(points, station, x=0, y=0, scale=(1,1,1), yaw=0):
    origin = track_point(station,x,y)
    _,_,slope = centre(station)
    angle = math.radians(yaw)-math.atan(slope)
    c,s = math.cos(angle),math.sin(angle)
    local = points*np.array(scale)
    return origin + local@np.array(((c,0,-s),(0,1,0),(s,0,c)))


def scan_positions(path):
    data = path.read_bytes()
    length = struct.unpack_from("<I",data,12)[0]
    document = json.loads(data[20:20+length])
    buffer = 28+length
    rows = []
    for mesh in document["meshes"]:
        for part in mesh["primitives"]:
            accessor = document["accessors"][part["attributes"]["POSITION"]]
            view = document["bufferViews"][accessor["bufferView"]]
            offset = buffer+view.get("byteOffset",0)+accessor.get("byteOffset",0)
            rows.append(np.ndarray((accessor["count"],3),"<f4",buffer=data,offset=offset,
                                   strides=(view.get("byteStride",12),4)).copy())
    return np.vstack(rows)


def hull(points):
    """Convex projection envelope for one solid caster."""
    vertices = sorted({tuple(point) for point in points})
    def chain(sequence):
        result = []
        for current in sequence:
            while len(result) >= 2:
                a,b = result[-2:]
                if (b[0]-a[0])*(current[1]-a[1]) > (b[1]-a[1])*(current[0]-a[0]):
                    break
                result.pop()
            result.append(current)
        return result
    return chain(vertices)[:-1]+chain(reversed(vertices))[:-1]


def silhouettes(scans):
    for s in (141,176,222):
        for side in (-1,1):
            x = side*(29 if s != 176 else 36)
            a,b,c = local_corners(x,12,-s,8,31,9).T
            yield track_point(-c,a,b), .75, .68
    for side in (-1,1):
        a,b,c = local_corners(side*22.8,8.9,-188,2.5,20,3.3).T
        yield track_point(-c,a,b), .86, .48
        a,b,c = local_corners(side*22.8,1.15,-188,2.8,2.3,3.65).T
        yield track_point(-c,a,b), .93, .27
    # Both separated truss chords, not a full opaque bridge rectangle.
    for y in (18.8,22.7):
        a,b,c = local_corners(0,y,-188,62,1.15,4.6).T
        yield track_point(-c,a,b), .76, .51
    for side in (-1,1):
        yield placed(local_corners(side*23,11,0,9,30,10),1920), .87, .66
        yield placed(local_corners(side*27.1,15,-.7,2.4,39,17),1920), .78, .72
        yield placed(local_corners(side*23,.9,0,9.2,1.8,10.15),1920), .98, .25
    yield placed(local_corners(0,21,0,48,12,11),1920), .83, .77

    cached = {}
    for asset,s,x,y,ax,ay,az,yaw in ROCKS:
        if asset not in cached:
            cached[asset] = scan_positions(scans/(asset+".glb"))
        yield placed(cached[asset],s,x,y,(ax,ay,az),yaw), .65, 1.40


def shadow_mask(scans,start,end):
    density = 8
    width = round(2*ROAD_HALF_WIDTH*density)
    height = round((end-start)*density)
    field = np.zeros((height,width),dtype=np.uint8)
    for world,opacity,softness in silhouettes(scans):
        projected,above_deck = project_rays(world)
        if above_deck.max() <= 0:
            continue
        # Box feet which penetrate the road project onto the receiving deck.
        # A scan can be deep below grade; only retain its exposed surface.
        points = projected if len(world)==8 else projected[above_deck>=-.25]
        if (len(points)<3 or points[:,0].min()>ROAD_HALF_WIDTH+softness
                or points[:,0].max()<-ROAD_HALF_WIDTH-softness):
            continue
        footprint = hull(points)
        top = max(0,math.floor((points[:,1].min()-start-3*softness)*density))
        bottom = min(height,math.ceil((points[:,1].max()-start+3*softness)*density))
        if top>=bottom:
            continue
        tile = Image.new("L",(width,bottom-top))
        polygon = [((x+ROAD_HALF_WIDTH)*density,(s-start)*density-top) for x,s in footprint]
        ImageDraw.Draw(tile).polygon(polygon,fill=round(255*opacity))
        soft = np.asarray(tile.filter(ImageFilter.GaussianBlur(softness*density)))
        field[top:bottom] = np.maximum(field[top:bottom],soft)
    return Image.fromarray(field)


def bake(art, start, end):
    """Compose the original aggregate albedo under the outdoor silhouettes."""
    maps = art/"Facility"/"Maps"
    width,height = 256,4096
    mask = shadow_mask(art/"Scans",start,end)
    shade = np.asarray(mask.resize((width,height),Image.Resampling.BILINEAR),dtype=np.float32)/255
    active = {
        index for index,s in enumerate(range(start,end,180))
        if shade[math.floor((s-start)*height/(end-start)):
                 math.ceil((s+180-start)*height/(end-start))].max()>.012
    }

    with Image.open(maps/"Runway-Base.jpg") as source:
        tile = np.asarray(source.convert("RGB").resize((128,32),Image.Resampling.LANCZOS),dtype=np.float32)/255
    x = ((np.arange(width,dtype=np.float32)+.5)/width*2-1)*ROAD_HALF_WIDTH
    s = start+(np.arange(height,dtype=np.float32)+.5)/height*(end-start)
    attenuation = np.array((.61,.55,.47),dtype=np.float32)
    pixels = np.empty((height,width,3),dtype=np.uint8)
    h,w,_ = tile.shape

    for first in range(0,height,256):
        sl = slice(first,first+256)
        u = (x[None,:]/5-s[sl,None]*.008)*w-.5
        v = (s[sl,None]/5+x[None,:]*.019)*h-.5
        iu,iv = np.floor(u).astype(int),np.floor(v).astype(int)
        fu,fv = (u-iu)[...,None],(v-iv)[...,None]
        upper = (1-fu)*tile[iv%h,iu%w]+fu*tile[iv%h,(iu+1)%w]
        lower = (1-fu)*tile[(iv+1)%h,iu%w]+fu*tile[(iv+1)%h,(iu+1)%w]
        base = upper*(1-fv)+lower*fv
        linear = np.where(base<.04045,base/12.92,((base+.055)/1.055)**2.4)
        shaded = linear*(1-shade[sl,:,None]*attenuation)
        display = np.where(shaded<.0031308,12.92*shaded,1.055*shaded**(1/2.4)-.055)
        pixels[sl] = np.uint8(np.clip(np.rint(display*255),0,255))
    atlas = maps/"Runway-ShadowedBase.jpg"
    Image.fromarray(pixels).save(atlas,quality=90,subsampling=0,optimize=True)
    return atlas,active,mask
