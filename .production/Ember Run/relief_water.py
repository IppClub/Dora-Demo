"""Build a pressure-release water curtain and its seamless downflow cycle.

The curved body and aerated crest share one transparent primitive and texture.
Twelve mipmapped DDS atlases animate the flow. The GLB embeds the first frame
as a complete still fallback.
"""
import math
from pathlib import Path
import struct
from tempfile import TemporaryDirectory

import numpy as np
from PIL import Image

from facility import Mesh, mat


from production_paths import ART_DIR

OUT = ART_DIR / "Facility" / "ReliefWater"
WIDTH, BODY_HEIGHT, CREST_HEIGHT = 128, 256, 64
BODY_TOP, CREST_TOP, ATLAS_HEIGHT = 16, 304, 384
FRAMES = 12


def ease(value):
    t = np.clip(value, 0, 1)
    return t*t*(3-2*t)


def periodic_field(grid, x, t):
    rows, cols = grid.shape
    px = np.clip(x, 0, 1)*(cols-1)
    pt = (t%1)*rows
    x0, t0 = px.astype(int), pt.astype(int)
    xx, tt = ease(px-x0), ease(pt-t0)
    x1,t1 = np.minimum(x0+1, cols-1), (t0+1)%rows
    first = (1-xx)*grid[t0,x0] + xx*grid[t0,x1]
    second = (1-xx)*grid[t1,x0] + xx*grid[t1,x1]
    return (1-tt)*first + tt*second


def rgba(color, alpha):
    values = np.empty((*alpha.shape,4), dtype=np.uint8)
    values[:,:,:3] = np.uint8(np.rint(np.clip(color,0,255)))
    values[:,:,3] = np.uint8(np.rint(255*np.clip(alpha,0,1)))
    return Image.fromarray(values, "RGBA")


def compose_atlas(body, crest, divisor):
    """Keep separate image filters and wrapped borders through the first five mip levels."""
    width, height = WIDTH//divisor, ATLAS_HEIGHT//divisor
    atlas = Image.new("RGBA", (width, height))
    for source, origin in ((body, BODY_TOP), (crest, CREST_TOP)):
        top = origin//divisor
        guard = min(BODY_TOP, ATLAS_HEIGHT-CREST_TOP-CREST_HEIGHT)//divisor
        tile = source if divisor == 1 else source.resize(
            (width, source.height//divisor), Image.Resampling.LANCZOS)
        atlas.paste(tile, (0, top))
        # Match the original repeat sampling on both V edges of each tile.
        atlas.paste(tile.crop((0, tile.height-guard, width, tile.height)), (0, top-guard))
        atlas.paste(tile.crop((0, 0, width, guard)), (0, top+tile.height))
    return atlas


def dds(mips, path):
    """Write straight-alpha BGRA8 with a full mip chain."""
    width, height = mips[0].size
    levels = len(mips)
    flags = 0x2100F  # Caps, dimensions, width*4 pitch, format, mip count.
    format_words = (32,0x41,0,32,0x00FF0000,0x0000FF00,0x000000FF,0xFF000000)
    caps = 0x401008  # Texture, mipmap and complex flags.
    header = (124,flags,height,width,width*4,0,levels,*([0]*11),*format_words,caps,0,0,0,0)
    with path.open("wb") as output:
        output.write(b"DDS " + struct.pack("<31I",*header))
        for mip in mips:
            output.write(mip.tobytes("raw","BGRA"))


def frames(rest_path):
    rng = np.random.default_rng(62037)
    streams = rng.uniform(0,1,(12,11))
    folds = rng.uniform(0,1,(16,7))
    foam_sources = rng.uniform(.12,1,(12,17))
    tint_ice = np.array((90,156,176))
    tint_foam = np.array((222,239,244))
    v,u = np.mgrid[0:1:complex(CREST_HEIGHT),0:1:complex(WIDTH)]
    x = u*2-1
    bubbles = periodic_field(foam_sources,u,.75*v+.08*np.sin(5*x))
    streaks = periodic_field(streams,u,v*.22+.30)
    white = .54+.25*bubbles+.10*streaks
    volume = tint_ice+(tint_foam-tint_ice)*white[:,:,None]
    alpha = ease((1-np.abs(x))/.26)*(.66+.17*bubbles)
    alpha *= ease(v/.25)*(1-.36*ease((v-.50)/.50))
    crest = rgba(volume,alpha)

    v,u = np.mgrid[0:1:complex(BODY_HEIGHT),0:1:complex(WIDTH)]
    x = u*2-1
    # Travel coordinate: the flow accelerates, stretching the cells as they fall.
    travel = (np.sqrt(.15+v)-math.sqrt(.15))/(math.sqrt(1.15)-math.sqrt(.15))
    bulk = np.exp(-(.73*x)**4)
    jag = .026*np.sin(12*v+1.3) + .021*np.sin(25*v-2.1) + .042*np.sin(4.6*v-.2)
    feather = ease((1-np.abs(x+jag))/.23)
    toe = 1-ease((v-.88)/.119)
    top_boil = np.exp(-(v/.108)**1.6)
    bottom_boil = np.exp(-((v-.825)/.085)**2)
    for index in range(FRAMES):
        cycle = index/FRAMES
        phase = travel*1.58 - cycle
        cells = periodic_field(streams,u+.040*np.sin(11*v+4*u),phase+.065*np.sin(8*u))
        long = periodic_field(folds,u+.049*np.sin(8*v-2*u),.60*travel-2*cycle+.17*u)
        breaks = periodic_field(foam_sources,u+.019*np.sin(15*v),2.16*travel-cycle-.35*u)
        whitewater = ease((.58*cells+.27*long+.15*breaks-.275)/.61)
        front = .19 + .42*whitewater + .27*top_boil + .12*bottom_boil*breaks
        volume = tint_ice+(tint_foam-tint_ice)*front[:,:,None]
        alpha = bulk*feather*toe*(.24+.34*whitewater+.34*top_boil+.12*bottom_boil)
        body = rgba(volume,alpha)
        mips = [compose_atlas(body, crest, 1<<level) for level in range(5)]
        for level in range(5, ATLAS_HEIGHT.bit_length()):
            size = (max(1, WIDTH>>level), max(1, ATLAS_HEIGHT>>level))
            mips.append(mips[4].resize(size, Image.Resampling.LANCZOS))
        dds(mips,OUT/f"Flow-{index:02d}.dds")
        if index == 0:
            mips[0].save(rest_path,optimize=True)


def geometry(rest_path):
    mesh = Mesh()
    columns = 12

    def row(v, height, z, width):
        points = []
        for i in range(columns+1):
            u=i/columns
            x=u*2-1
            # Broad linked corrugations produce real depth as the camera moves.
            baffle = .15*math.sin(3.5*math.pi*x+2.35*v) + .072*math.cos(6.8*x-5.8*v)
            sweep = .22*math.sin(2.3*v+1.7)-.34*v
            points.append(((x*width+sweep,
                            height+.11*math.sin(8*x+3*v)*(1-.40*v),
                            z+baffle+.21*x*x),(u,v)))
        return points

    def surface(rows, image_top, image_height):
        for top,bottom in zip(rows,rows[1:]):
            for i in range(columns):
                contour = (bottom[i],bottom[i+1],top[i+1],top[i])
                uv = [(u,(image_top+v*image_height)/ATLAS_HEIGHT) for _,(u,v) in contour]
                mesh.face("water",[p for p,_ in contour],uv)

    # Both sets of faces share their edge exactly. The crest comes over a
    # short ogee curved lip rather than floating against a plain vertical quad.
    body = []
    for i in range(17):
        v=i/16
        body.append(row(v,22.25*(1-v),1.10+v*.38-.25*math.sin(v*math.pi),
                        4.05+.30*v+.19*math.sin(v*math.pi)))
    surface(body,BODY_TOP,BODY_HEIGHT)

    lip = [
        row(0,24.18,-1.32,3.91),
        row(.24,24.26,-.66,3.95),
        row(.50,24.12,.13,4.0),
        row(.74,23.43,.77,4.02),
        [(p,(uv[0],1)) for p,uv in body[0]],
    ]
    surface(lip,CREST_TOP,CREST_HEIGHT)
    materials = {
        "water": mat("Pressure relief water",(1,1,1),0,1,
                     {"baseColorTexture":rest_path},unlit=True,blend=True),
    }
    mesh.write("ReliefWater",materials,image=rest_path,indexed=True)


def main():
    OUT.mkdir(parents=True,exist_ok=True)
    with TemporaryDirectory() as temporary:
        rest_path = Path(temporary)/"Still.png"
        frames(rest_path)
        geometry(rest_path)


if __name__ == "__main__":
    main()
