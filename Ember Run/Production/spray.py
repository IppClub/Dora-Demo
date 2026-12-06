"""Build the instanced wet-deck pressure fan used by Wake.lua."""

import json
import math
from pathlib import Path
import random
import struct
import zlib

OUT = Path(__file__).resolve().parents[1] / "Art" / "SlipSpray.glb"
RNG = random.Random(461)


def streak_image():
    """Small streak mask, with a tail and a soft cross-section."""
    pixels = bytearray()
    w, h = 96, 24
    for iy in range(h):
        pixels.append(0)
        v = abs(2 * (iy + .5) / h - 1)
        for ix in range(w):
            u = (ix + .5) / w
            tail = math.sin(math.pi*u)**1.4 * (.37 + .63*u)
            width = .26 + .30*u
            rim = (1-v)**1.7 * math.exp(-((v/width)**2) * 1.45)
            grain = .7 + .18 * math.sin(u*62 + v*2.9) + .12*RNG.random()
            pixels.extend((255, 255, 255, round(239*grain*tail*rim)))

    def chunk(name, payload):
        return struct.pack(">I", len(payload)) + name + payload + struct.pack(">I", zlib.crc32(name+payload))
    header = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR",header) + chunk(b"IDAT",zlib.compress(pixels,9)) + chunk(b"IEND",b"")


def build():
    positions, uvs, colors = [], [], []
    # Two crossing textured quads per droplet. The plume sits across X and
    # trails toward +Z, close to the asphalt. Lua mirrors it for the port wing.
    for i in range(30):
        haze = i < 7
        z = RNG.uniform(.02, 1.95)
        x = .35*z + RNG.uniform(.01, .99)
        y = RNG.uniform(.018, .32 if haze else .51)
        length = RNG.uniform(1.2, 2.9) if haze else RNG.uniform(.35, 1.30)
        width = RNG.uniform(.27, .55) if haze else RNG.uniform(.026, .066)
        lift = RNG.uniform(.20, .55) if haze else RNG.uniform(.08, .34)
        alpha = RNG.uniform(.10,.18) if haze else RNG.uniform(.35,.8)
        cx, cy, cz = x+.51*length, y+lift, z+length
        lateral_axes = [(width*.30, 0, -width*.14),(.05*width,.38*width,0)]
        for dx,dy,dz in lateral_axes:
            a = (x-dx*.5, y-dy*.5, z-dz*.5)
            b = (x+dx*.5, y+dy*.5, z+dz*.5)
            c = (cx+dx,cy+dy,cz+dz)
            d = (cx-dx,cy-dy,cz-dz)
            positions += [a,b,c,a,c,d]
            uvs += [(1,0),(1,1),(0,1),(1,0),(0,1),(0,0)]
            colors += [(.88,.94,1,alpha)]*6

    storage, views, accessors = bytearray(), [], []

    def view(data, target=None):
        if len(storage) % 4:
            storage.extend(b"\0" * (-len(storage) % 4))
        index = len(views)
        result = {"buffer":0, "byteOffset":len(storage), "byteLength":len(data)}
        if target is not None:
            result["target"] = target
        views.append(result)
        storage.extend(data)
        return index

    for sequence, kind in [(positions,"VEC3"),(uvs,"VEC2"),(colors,"VEC4")]:
        values = [value for vertex in sequence for value in vertex]
        attribute = {"bufferView":view(struct.pack(f"<{len(values)}f",*values),34962),
                     "componentType":5126, "count":len(sequence), "type":kind}
        if sequence is positions:
            attribute["min"] = list(map(min, zip(*positions)))
            attribute["max"] = list(map(max, zip(*positions)))
        accessors.append(attribute)
    image = view(streak_image())
    storage.extend(b"\0" * (-len(storage) % 4))
    gltf = {
        "asset":{"version":"2.0","generator":"Ember Run / wet-deck wake"},
        "extensionsUsed":["KHR_materials_unlit"],
        "scene":0,
        "scenes":[{"nodes":[0]}],
        "nodes":[{"mesh":0}],
        "meshes":[{"primitives":[{"attributes":{"POSITION":0,"TEXCOORD_0":1,"COLOR_0":2},"material":0}]}],
        "materials":[{"name":"Translucent wet-deck fan","alphaMode":"BLEND","doubleSided":True,
            "extensions":{"KHR_materials_unlit":{}},
            "pbrMetallicRoughness":{"baseColorTexture":{"index":0},"metallicFactor":0,"roughnessFactor":1}}],
        "images":[{"bufferView":image,"mimeType":"image/png"}],
        "samplers":[{"magFilter":9729,"minFilter":9729,"wrapS":33071,"wrapT":33071}],
        "textures":[{"source":0,"sampler":0}],
        "buffers":[{"byteLength":len(storage)}],
        "bufferViews":views,
        "accessors":accessors,
    }
    header = json.dumps(gltf,separators=(",",":")).encode()
    header += b" " * (-len(header) % 4)
    chunks = struct.pack("<I4s",len(header),b"JSON") + header
    chunks += struct.pack("<I4s",len(storage),b"BIN\0") + storage
    OUT.write_bytes(struct.pack("<4sII",b"glTF",2,12+len(chunks)) + chunks)


if __name__ == "__main__":
    build()
