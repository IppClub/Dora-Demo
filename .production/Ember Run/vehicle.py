"""Build the original Kestrel K-17 vehicle with Blender 3.6.

From the repository root, run:
    blender -b --factory-startup --python ".production/Ember Run/vehicle.py"
Append `-- --preview /absolute/path.png` for a studio shot after GLB export.
Geometry uses Dora coordinates, with +Y up and +Z toward the exhaust.
"""

import math
from pathlib import Path
import sys

import bpy
import numpy as np
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from production_paths import ART_DIR as ART, PRODUCTION_DIR
TAU = 2 * math.pi
RNG = np.random.default_rng(217)


def blender(point):
    x, y, z = point
    return Vector((x, -z, y))


def paint_variation(size):
    """Periodic multiscale texture noise, so repeated UV charts have no seams."""
    def tile(n, m):
        lattice = RNG.random((n, m))
        x = np.arange(size) * m / size
        y = np.arange(size) * n / size
        ix, iy = x.astype(int), y.astype(int)
        fx, fy = x % 1, y % 1
        fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
        a = lattice[iy[:, None], ix] * (1 - fx) + lattice[iy[:, None], (ix+1) % m] * fx
        b = lattice[(iy[:, None]+1) % n, ix] * (1 - fx) + lattice[(iy[:, None]+1) % n, (ix+1) % m] * fx
        return a*(1-fy[:, None]) + b*fy[:, None]

    stain = .64 * tile(5, 9) + .23 * tile(19, 23) + .13 * tile(81, 119)
    chips = np.clip((tile(73, 63) + .25*tile(107, 111) - 1.08) * 11, 0, 1)
    streaks = np.clip((tile(95, 7) + .42*tile(71, 85) - 1.10)*3.1, 0, 1)
    brushing = .62*tile(257, 18) + .38*tile(233, 179)
    return stain, chips, streaks, brushing


def image(name, pixels, linear):
    h, w, _ = pixels.shape
    data = bpy.data.images.new(name, width=w, height=h, alpha=False)
    if linear:
        data.colorspace_settings.name = "Non-Color"
    rgba = np.ones((h, w, 4), dtype=np.float32)
    rgba[:, :, :3] = np.clip(pixels, 0, 1)
    data.pixels.foreach_set(rgba.reshape(-1))
    data.update()
    data.pack()
    return data


def solid(name, rgb, metallic=0., roughness=.5, emission=None, coat=0.):
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    shader = material.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*rgb, 1)
    shader.inputs["Metallic"].default_value = metallic
    shader.inputs["Roughness"].default_value = roughness
    coat_input = shader.inputs.get("Coat Weight") or shader.inputs.get("Clearcoat")
    coat_input.default_value = coat
    if emission:
        emission_input = shader.inputs.get("Emission Color") or shader.inputs.get("Emission")
        hue, gain = emission
        emission_input.default_value = (*hue, 1)
        shader.inputs["Emission Strength"].default_value = gain
    material.diffuse_color = (*rgb, 1)
    return material


def textured(name, rgb, grain, metal_range, rough_range, chipped, stain_gain=.20):
    stain, chips, streak, brush = grain
    shader = solid(name, rgb)
    nodes, links = shader.node_tree.nodes, shader.node_tree.links
    bsdf = nodes.get("Principled BSDF")

    # Color is authored in display-referred sRGB. Geometry carries the panel seams.
    dirt = (1 - stain_gain*(.54*stain + .29*streak + .17*brush))
    wear = chips * chipped
    color = dirt[:, :, None] * np.array(rgb)[None, None, :]
    worn = np.array([.26, .28, .29])
    color = color * (1 - wear[:, :, None]*.86) + worn * wear[:, :, None]*.86
    color_image = nodes.new("ShaderNodeTexImage")
    color_image.image = image(name + " · albedo", color, False)
    links.new(color_image.outputs["Color"], bsdf.inputs["Base Color"])

    roughness = np.interp(.61*stain + .22*brush + .17*streak, [0, 1], rough_range)
    metalness = np.interp(.84*chips + .16*stain, [0, 1], metal_range)
    mr = np.stack([np.ones(stain.shape), roughness, metalness], axis=-1)
    mr_image = nodes.new("ShaderNodeTexImage")
    mr_image.image = image(name + " · metal rough", mr, True)
    channel = nodes.new("ShaderNodeSeparateRGB")
    links.new(mr_image.outputs["Color"], channel.inputs["Image"])
    links.new(channel.outputs["G"], bsdf.inputs["Roughness"])
    links.new(channel.outputs["B"], bsdf.inputs["Metallic"])

    height = .19*stain + .42*brush - .25*chips - .14*streak
    du = 1.65*(np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1))
    dv = 1.65*(np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0))
    normals = np.stack([-du, -dv, np.ones(height.shape)], axis=-1)
    normals /= np.linalg.norm(normals, axis=-1, keepdims=True)
    normal_image = nodes.new("ShaderNodeTexImage")
    normal_image.image = image(name + " · normal", normals*.5 + .5, True)
    normal_map = nodes.new("ShaderNodeNormalMap")
    normal_map.inputs["Strength"].default_value = .38
    links.new(normal_image.outputs["Color"], normal_map.inputs["Color"])
    links.new(normal_map.outputs["Normal"], bsdf.inputs["Normal"])
    return shader


def materials():
    grain = paint_variation(512)
    return {
        "ivory": textured("Porcelain thermal armor", (.69, .708, .676), grain, (.02, .64), (.32, .73), .81, .32),
        "orange": textured("Vermilion rescue enamel", (.70, .176, .027), grain, (.01, .61), (.38, .76), .78, .29),
        "teal": textured("Petrol blue insignia", (.07, .25, .27), grain, (.03, .42), (.36, .70), .42),
        "carbon": textured("Carbon and ceramic belly", (.145, .156, .157), grain, (.0, .15), (.34, .61), .17),
        "titanium": textured("Brushed titanium edge", (.36, .39, .405), grain, (.65, .96), (.265, .53), .20),
        "dark": solid("Blackened nickel", (.019, .027, .031), .68, .45),
        "intake": solid("Recessed graphite", (.012, .016, .019), .06, .75),
        "copper": solid("Heat-stained Inconel", (.26, .105, .036), .76, .44),
        "glass": solid("Polarized deep blue canopy", (.011, .033, .049), .18, .17, coat=.65),
        "chrome": solid("Machined hydraulic rods", (.27, .31, .34), .93, .24),
        "stencil": solid("Fired deep-teal stencil", (.020, .070, .079), .03, .57),
        "stencil-white": solid("Fired white stencil", (.66, .69, .61), .0, .53),
        "thrust": solid("Azure reaction chamber", (.008, .14, .32), .3, .27, emission=((.025, .46, 1), 4.8)),
        "plasma": solid("Hot ion ring", (.12, .48, .66), .35, .21, emission=((.35, .83, 1), 7.2)),
        "signal": solid("Orange formation light", (.39, .05, .008), .08, .21, emission=((1, .14, .008), 3.5)),
        "nav": solid("White position light", (.42, .48, .46), .1, .2, emission=((.77, .92, 1), 3.)),
    }


def bevel(obj, radius, segments=2):
    if radius <= 0:
        return
    edge = obj.modifiers.new("Machined edge", "BEVEL")
    edge.width = radius
    edge.segments = segments
    edge.angle_limit = .25
    edge.harden_normals = True
    normal = obj.modifiers.new("Weighted face normals", "WEIGHTED_NORMAL")
    normal.keep_sharp = True
    obj.data.use_auto_smooth = True


def mesh(name, vertices, faces, mat, uvs=None, smooth=False):
    data = bpy.data.meshes.new(name)
    data.from_pydata([blender(p) for p in vertices], [], faces)
    data.update()
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    uv = data.uv_layers.new(name="Surface")
    for face in data.polygons:
        face.use_smooth = smooth
        axis = max(range(3), key=lambda i: abs(face.normal[i]))
        # Mapping in Blender coordinates makes the flat armor UVs independent from back/side bevels.
        if axis == 0:
            plane = (1, 2)
        elif axis == 1:
            plane = (0, 2)
        else:
            plane = (0, 1)
        for li in face.loop_indices:
            vi = data.loops[li].vertex_index
            uv.data[li].uv = uvs[vi] if uvs is not None else tuple(data.vertices[vi].co[i]*.46 for i in plane)
    return obj


def armor(name, outline, height, center, mat, radius=.035):
    """Extrude an x/z planform through a possibly cambered sheet."""
    levels = [
        [(x, center(x, z) + level * height/2, z) for x, z in outline]
        for level in (-1, 1)
    ]
    # In the x/z plane, clockwise ordering gives a +Y outside normal.
    area = sum(a[0]*b[1] - a[1]*b[0] for a, b in zip(outline, outline[1:]+outline[:1]))
    if area > 0:
        levels = [list(reversed(layer)) for layer in levels]
    n = len(outline)
    faces = [tuple(reversed(range(n))), tuple(range(n,2*n))]
    for i in range(n):
        j = (i+1) % n
        faces.append((i, j, j+n, i+n))
    node = mesh(name, levels[0]+levels[1], faces, mat)
    bevel(node, radius)
    return node


def loft(name, sections, material, segments=40, power=.84, angle=(-math.pi/2, 3*math.pi/2),
         cap=True, closed=None, flat_sides=False):
    """An indexed loft from an aft section toward the nose (+Z toward −Z)."""
    low, high = angle
    vertices, uvs, faces = [], [], []
    loop_count = segments+1
    for ring, (cx, cy, z, rx, ry) in enumerate(sections):
        for step in range(loop_count):
            a = low + (high-low)*step/segments
            c, s = math.cos(a), math.sin(a)
            vertices.append((cx + rx*math.copysign(abs(c)**power, c),
                             cy + ry*math.copysign(abs(s)**power, s), z))
            uvs.append((step/segments, ring/(len(sections)-1)))
            if ring > 0 and step > 0:
                q = ring*loop_count + step
                faces.append((q-loop_count-1, q-1, q, q-loop_count))
    n_sides = segments if abs(high-low-TAU) < 1e-6 else loop_count
    if cap:
        faces += [tuple(range(n_sides)), tuple(reversed(range(len(vertices)-loop_count, len(vertices)-loop_count+n_sides)))]
    if closed:
        indices = tuple(range(0,len(vertices),loop_count)) + tuple(reversed(range(loop_count-1,len(vertices),loop_count)))
        faces.append(indices)
    obj = mesh(name, vertices, faces, material, uvs, smooth=not flat_sides)
    if cap:
        uv = obj.data.uv_layers.active
        for face in obj.data.polygons[-(3 if closed else 2):]:
            face.use_smooth = False
            for li in face.loop_indices:
                point = obj.data.vertices[obj.data.loops[li].vertex_index].co
                uv.data[li].uv = (point.x*.58, point.z*.58)
    return obj


def box(name, xyz, dimensions, mat, radius=.028):
    x, y, z = xyz
    wx, wy, wz = [v/2 for v in dimensions]
    points = [(x-wx,z-wz),(x+wx,z-wz),(x+wx,z+wz),(x-wx,z+wz)]
    return armor(name, points, wy*2, lambda _, __: y, mat, radius)


def pipe(name, points, radius, mat, resolution=3):
    curve = bpy.data.curves.new(name, "CURVE")
    curve.dimensions = "3D"
    curve.resolution_u = 8
    curve.bevel_depth = radius
    curve.bevel_resolution = resolution
    curve.use_fill_caps = True
    spline = curve.splines.new("BEZIER")
    spline.bezier_points.add(len(points)-1)
    for pt, coords in zip(spline.bezier_points, points):
        pt.co = blender(coords)
        pt.handle_left_type = pt.handle_right_type = "AUTO"
    node = bpy.data.objects.new(name, curve)
    bpy.context.collection.objects.link(node)
    node.data.materials.append(mat)
    return node


def axis_cylinder(name, a, b, radius, mat, count=16, bevel_radius=.006):
    first, last = blender(a), blender(b)
    direction = last-first
    bpy.ops.mesh.primitive_cylinder_add(vertices=count, radius=radius, depth=direction.length, location=(first+last)/2)
    obj = bpy.context.active_object
    obj.name = name
    obj.rotation_euler = direction.to_track_quat("Z", "Y").to_euler()
    for face in obj.data.polygons:
        face.use_smooth = len(face.vertices) == 4
    obj.data.materials.append(mat)
    bevel(obj, bevel_radius, 2)
    return obj


def ring(name, x, y, profile, mat, angle=(0,TAU), segments=48):
    # Profile is a closed cross-section around the nozzle lip. Keep the UV seam
    # on the underside for the engine nacelles.
    sections = [(x, y, z, radius, radius) for z, radius in profile+[profile[0]]]
    return loft(name, sections, mat, segments=segments, angle=angle, cap=False, power=1.0)


def stencil(name, word, point, size, mat, rotation=0, face="top"):
    data = bpy.data.curves.new(name, "FONT")
    data.body, data.align_x, data.align_y, data.size = word, "CENTER", "CENTER", size
    data.resolution_u = 4
    font_path = ART / "BarlowCondensed-SemiBoldItalic.ttf"
    if font_path.exists():
        data.font = bpy.data.fonts.load(str(font_path), check_existing=True)
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    obj.location = blender(point)
    if face == "top":
        obj.rotation_euler.z = math.pi + rotation
    else:
        obj.rotation_euler.x = math.pi/2
    obj.data.materials.append(mat)
    return obj


def section_between(sections, distance):
    """A cross-section interpolated at a desired world-space Z station."""
    for aft, fore in zip(sections, sections[1:]):
        if aft[2] >= distance >= fore[2]:
            blend = (aft[2]-distance)/(aft[2]-fore[2])
            return tuple(x+(y-x)*blend for x,y in zip(aft,fore))
    raise ValueError(f"Station {distance} is off the loft")


def armor_joint(name, sections, z, mat, *, width=.036, raise_by=.007, power=.71, angle=(0,math.pi)):
    """A formed access seam following the compound shape rather than a planar decal."""
    joint = []
    for station in (z+width*.5,z,z-width*.5):
        cx,cy,_,rx,ry = section_between(sections, station)
        gap = raise_by + (.004 if station==z else 0)
        joint.append((cx,cy,station,rx+gap,ry+gap))
    loft(name,joint,mat,segments=28,power=power,angle=angle,cap=False)


def fairing_decals(sections, side, mat):
    foil = []
    for z in (1.56,1.51,.96,.92):
        cx,cy,_,rx,ry = section_between(sections,z)
        foil.append((cx,cy,z,rx+.016,ry+.014))
    # Petrol blue run number band over the inward nacelle shoulder.
    angles = (2.11,2.69) if side>0 else (.45,1.03)
    loft("Painted nacelle insignia field",foil,mat["teal"],segments=18,
         power=.78,angle=angles,cap=False)
    for z in (1.95,.53,-.61):
        armor_joint("Nacelle service division",sections,z,mat["dark"],width=.016,
                    raise_by=.005,power=.78,angle=(.21,math.pi-.21))


def make_hull(m):
    loft("Unibody · graphite pressure hull",
        [(0,-.12,2.18,.45,.34), (0,-.11,2.02,.70,.38), (0,-.095,1.35,.92,.43),
         (0,-.117,.22,1.09,.43), (0,-.10,-.75,.97,.40), (0,-.07,-2.0,.68,.27),
         (0,-.02,-3.0,.34,.14), (0,.015,-3.39,.14,.062), (0,.016,-3.48,.075,.032)],m["carbon"],power=.65)

    shell = [(0,.03,2.155,.50,.25), (0,.045,2.02,.66,.32), (0,.075,1.78,.70,.37),
             (0,.076,1.03,.91,.38), (0,.063,-.12,1.112,.40), (0,.064,-1.19,.914,.333),
             (0,.058,-2.07,.66,.233), (0,.075,-2.64,.463,.166), (0,.074,-3.19,.259,.091),
             (0,.035,-3.47,.095,.038)]
    loft("Molded ceramic upper skin",shell,m["ivory"],power=.71)
    for z in (-2.71,1.646,.913):
        armor_joint("Fuselage maintenance seal",shell,z,m["dark"],width=.023)
    for z in (-2.55,-2.42):
        armor_joint("Rescue nose livery",shell,z,m["orange"],width=.066,angle=(.31,math.pi-.31))
    # Structural spine separates the ceramic shell from the glazed blister.
    loft("Crown · cockpit seat and surround",
        [(0,.239,1.58,.19,.14),(0,.32,1.33,.40,.17), (0,.40,.757,.594,.202),
         (0,.42,.06,.605,.173),(0,.36,-.77,.53,.166), (0,.24,-1.43,.41,.135),
         (0,.154,-2.28,.19,.071),(0,.13,-2.47,.11,.026)],m["dark"],power=.8)
    cabin = [(0,.364,1.16,.315,.102),(0,.404,1.03,.406,.159),
             (0,.438,.79,.49,.247),(0,.461,.315,.515,.297),(0,.425,-.23,.50,.313),
             (0,.375,-.735,.438,.275),(0,.294,-1.165,.365,.223),
             (0,.219,-1.62,.275,.149),(0,.190,-1.961,.178,.046),(0,.174,-2.075,.145,.019)]
    loft("Double curvature canopy", cabin, m["glass"], segments=40, power=.90)

    for side in (-1, 1):
        pipe("Canopy lower trim",[(side*r*.99,c+.017,z) for _,c,z,r,_ in cabin],.022,m["titanium"])
        pipe("Cabin seal",[(side*r*.98,c+.01,z-.01) for _,c,z,r,_ in cabin],.009,m["dark"])
    for section in (1, 6, 8):
        _, y, z, rx, ry = cabin[section]
        arr = [(rx*math.cos(i*math.pi/12),y+ry*math.sin(i*math.pi/12),z+.009) for i in range(13)]
        pipe("Canopy arch",arr,.015 if section==6 else .012,m["titanium"],2)
    for side in (-1,1):
        for row in range(2):
            x = side*(.685 + row*.105)
            pipe("Eject access rail",[(x,.34,.46),(x*1.05,.40,.22),(x*1.04,.38,-.62),(x*.85,.32,-1.03)],.025,m["dark"])
        box("Trim fastener", (side*.32,.245,1.78),(.12,.08,.27),m["titanium"],.025)

    box("Tail equipment rail", (0,.06,1.953),(.77,.39,.57),m["carbon"],.078)
    box("Recessed tail service hatch", (0,.04,2.235),(.66,.232,.105),m["dark"],.045)
    for x in np.linspace(-.258,.258,7):
        box("Tail cooling grille", (float(x),.041,2.298),(.035,.132,.046),m["titanium"],.006)
    box("Rear amber marker lens", (0,.254,2.151),(.486,.060,.186),m["dark"],.025)
    for x in [-.173,-.086,0,.086,.173]:
        box("Rear marker array", (x,.257,2.251),(.060,.025,.023),m["signal"],.006)
    pipe("Split underbody keel",[(0,-.35,-2.64),(0,-.48,-.98),(0,-.55,.65),(0,-.48,1.59)],.079,m["dark"])
    for x in (-.197,.197):
        pipe("Nose elongated navigation slit",[(x,.160,-3.19),(x*1.5,.203,-2.86),(x*2.04,.205,-2.58)],.013,m["nav"],2)


def make_wing(side, m):
    outline = [(side*x,z) for x,z in [
        (.65,-1.59),(1.07,-1.254),(1.58,-.29),(2.385,.83),(2.77,1.78),
        (2.774,2.224),(2.548,2.337),(1.91,2.004),(1.22,1.41),(.64,1.994),(.51,1.57)
    ]]
    def center(x, z):
        return -.14-.115*(abs(x)-.8) + .032*z
    armor("Dihedral wing · load frame", outline, .186, center, m["titanium"], .048)
    shoulder = [(side*x,z) for x,z in [
        (.66,-1.40),(1.052,-1.145),(1.57,-.19),(2.24,.752),(2.60,1.46),(2.667,1.72),
        (2.60,2.111),(2.47,2.173),(1.82,1.83),(1.309,1.18),(.57,1.66)
    ]]
    armor("Main wing enamel",shoulder,.12,lambda x,z:center(x,z)+.10,m["ivory"], .034)
    nose = [(side*x,z) for x,z in [
        (1.679,-.014),(2.22,.739),(2.58,1.39),(2.66,1.731),(2.624,1.93),
        (2.44,1.84),(2.27,1.248),(1.97,.714),(1.6,.212)
    ]]
    armor("Scarlet leading edge",nose,.04,lambda x,z:center(x,z)+.163,m["orange"],.014)
    flap = [(side*x,z) for x,z in [(1.98,1.905),(2.226,1.568),(2.766,2.151),(2.674,2.3),(2.43,2.339)]]
    armor("Outboard slotted trim flap",flap,.095,lambda x,z:center(x,z)+.009,m["carbon"],.022)
    pipe("Roll-coupling linkage",[(side*2.43,center(2.43,1.462)+.03,1.461),
        (side*2.50,center(2.50,1.63)+.015,1.66),
        (side*2.657,center(2.657,2.02)-.01,2.018)],.029,m["dark"])
    for z in (.58,.89,1.161,1.47):
        x = 2.21 + .24*(z-.58)
        axis_cylinder("Wing fastener",(side*x,center(x,z)+.155,z), (side*x,center(x,z)+.181,z),.022,m["titanium"],12,.004)
    box("Wingtip position light base",(side*2.674,-.242,2.157),(.105,.076,.234),m["dark"],.020)
    box("Wingtip light", (side*2.683,-.228,2.272),(.081,.03,.031),m["nav"] if side>0 else m["signal"],.01)


def fin(side, m):
    # Raised swept stabilizer. The gold titanium rib carries the orange upper blade.
    profile = [(0.302,.81),(.43,1.02),(.958,1.67),(1.028,2.22),(.92,2.27),(.54,1.95),(.36,1.89)]
    n = len(profile)
    vertices = []
    for sheet in (-1.,1.):
        vertices.extend([(side*(1.87+.32*y) + .065*sheet,y,z) for y,z in profile])
    faces = [tuple(reversed(range(n))),tuple(range(n,n*2))]
    faces += [(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]
    obj = mesh("Swept titanium stabilizer",vertices,faces,m["titanium"])
    bevel(obj,.046)
    profile = [(.474,1.06),(.981,1.69),(1.061,2.20),(.958,2.25),(.692,1.95),(.469,1.83)]
    n = len(profile)
    vertices = []
    for sheet in (-1.,1.):
        vertices.extend([(side*(1.878+.32*y)+.08*sheet,y,z) for y,z in profile])
    faces = [tuple(reversed(range(n))),tuple(range(n,n*2))]
    faces += [(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]
    obj = mesh("Rescue orange fin cap",vertices,faces,m["orange"])
    bevel(obj,.036)
    pipe("Stabilizer outer signal",[(side*(2.23),1.013,2.102),(side*(2.231),1.029,2.18)],.020,m["signal"])


def engine(side, m):
    x, y = side*1.42, -.07
    shroud = [(x,y,2.55,.42,.434),(x,y,2.47,.482,.479),(x+side*.035,y,2.11,.558,.50),
              (x+side*.052,y,1.6,.566,.518),(x+side*.025,y,.82,.545,.475),
              (x+side*.015,y,.04,.488,.408),(x,y,-.65,.418,.362),
              (x-side*.081,y+.04,-1.22,.326,.252),(x-side*.131,y+.08,-1.47,.243,.195)]
    loft("Engine carbon head and shroud",shroud,m["carbon"],segments=36,power=.74,
         angle=(-math.pi*.65,math.pi*1.35),cap=False)
    cap = [(a,b+.075,c,d+.018,e+.041) for a,b,c,d,e in shroud[1:-1]]
    loft("Curved nacelle composite fairing",cap,m["ivory"],segments=30,power=.78,
         angle=(.19,math.pi-.19),cap=True,closed=True)
    fairing_decals(cap,side,m)
    stripe = [(a,b+.079,c,d+.025,e+.048) for a,b,c,d,e in shroud[2:-1]]
    segment = (.19,.74) if side>0 else (math.pi-.74,math.pi-.19)
    loft("Outboard accent anodized panel",stripe,m["orange"],segments=13,power=.78,angle=segment,cap=False)
    # Nacelle mounting frame is visible through the gap between pod and hull.
    for z in (.88,1.88):
        axis_cylinder("Shock-mount socket",(side*.68,-.218,z),(side*1.14,-.242,z+.06),.112,m["dark"],24,.017)
        axis_cylinder("Titanium engine isolator",(side*.66,-.218,z),(side*.84,-.224,z+.018),.135,m["titanium"],18,.018)
        axis_cylinder("Anodized isolator band",(side*.85,-.227,z+.024),(side*.93,-.23,z+.036),.118,m["copper"],18,.012)
    # Relief vents and insulated hydraulic lines on each nozzle flank.
    for offset in range(7):
        z = .48 + .139*offset
        cx, cy, _, rx, ry = section_between(cap,z)
        c, sn = math.cos(1.24),math.sin(1.24)
        xx, yy = cx+side*rx*(c**.78), cy+ry*(sn**.78)
        box("Recessed dorsal radiator rib",(xx,yy+.008,z),(.249,.024,.081),m["intake"],.010)
        box("Radiator bright metal lip",(xx+side*.013,yy+.022,z+.029),(.168,.017,.025),m["titanium"],.006)
    for direction in (-1,1):
        h = y-.291 if direction==-1 else y+.25
        xx = x+side*(.488 if direction==-1 else .376)
        pipe("Nacelle coolant return",[(xx-side*.18,h,-.71),(xx,h,.41),
             (xx+side*.065,h,1.03),(xx+side*.041,h,1.86),(xx-side*.055,h,2.17)],
             .029,m["copper"])
        for z in (.74,1.18,1.65):
            box("Pipe mounting lug",(xx,h,z),(.113,.084,.115),m["dark"],.016)

    # Real chamber depth, color from the emissive field through the nozzle.
    ring("Dark chamber sidewall",x,y,[(2.611,.323),(2.62,.371),(2.189,.34),(1.91,.274),(1.915,.239),(2.28,.267)],
         m["dark"])
    ring("Aft Inconel cowl",x,y,[(2.646,.324),(2.650,.393),(2.58,.448),(2.45,.462),(2.377,.400),(2.575,.332)],m["titanium"])
    ring("High-temperature exhaust ceramic",x,y,[(2.643,.300),(2.642,.339),(2.543,.349),(2.506,.31)],m["copper"])
    ring("Hot exhaust lip",x,y,[(2.622,.289),(2.622,.306),(2.589,.326),(2.568,.323),(2.576,.295)],
         m["plasma"])
    ring("Guided blue reaction field",x,y,[(2.575,.268),(2.577,.295),(2.372,.268),(2.394,.203)],m["thrust"])
    axis_cylinder("Deep occluded turbine face",(x,y,2.218),(x,y,2.250),.284,m["intake"],48)
    axis_cylinder("Inner ignition hub",(x,y,2.251),(x,y,2.382),.085,m["plasma"],32,.019)
    for step in range(24):
        theta = step*TAU/24
        direction = (math.cos(theta),math.sin(theta))
        if step%2==0:
            bolt_x, bolt_y = x+.374*direction[0], y+.374*direction[1]
            axis_cylinder("Exhaust titanium countersunk bolt",(bolt_x,bolt_y,2.638),(bolt_x,bolt_y,2.67),
                          .021,m["chrome"],10,.006)
        hair = theta+.23
        tip = (x+.250*direction[0],y+.250*direction[1],2.331)
        stub = (x+.084*math.cos(hair),y+.084*math.sin(hair),2.287)
        axis_cylinder("Swirled turbine stator",stub,tip,.015,m["titanium"],8,.002)

    face = -1.466
    ring("Front charged dust intake",x-side*.131, y+.083,[(face+.012,.185),(face+.012,.216),(face+.19,.228),
         (face+.231,.164)],m["dark"])
    for offset in range(-3,4):
        box("Intake grille slat",(x-side*.131+offset*.046,y+.085,face+.016),
            (.019,.262 if abs(offset)<2 else .190,.052),m["titanium"],.009)


def decals(m):
    plate = [(-.225,.688),(.225,.688),(.268,.731),(.268,1.235),
             (.225,1.278),(-.225,1.278),(-.268,1.235),(-.268,.731)]
    armor("Top rear livery plate",plate,.059,lambda x,z:.421,m["stencil"],0)
    stencil("Tail number print","K / 17",(0,.456,1.04),.183,m["stencil-white"])
    for side in (-1,1):
        # Bent high-contrast paint bars, visible from an above-rear chase camera.
        for i in range(3):
            shift = i*.142
            points = [(side*2.274,1.304+shift),(side*2.515,1.48+shift),
                      (side*2.466,1.53+shift),(side*2.235,1.352+shift)]
            armor("Flap caution paint",points,.013,
                  lambda x,z:-.14-.115*(abs(x)-.8)+.032*z+.169,
                  m["stencil"],.006)
        box("Nacelle service identifier panel",(side*1.456,.499,1.29),(.304,.046,.276),m["dark"],.019)
        stencil("Service tag","PORT" if side<0 else "STARBOARD",(side*1.456,.525,1.29),.080,m["stencil-white"])
        for j in range(2):
            box("Power status", (side*(1.35 + j*.084),.506,1.457),(.035,.022,.029),m["signal"],.006)
    stencil("Aft call sign","K E S T R E L",(0,.167,2.299),.095,m["stencil-white"],face="aft")


def export():
    bpy.ops.object.select_all(action="SELECT")
    last = next(obj for obj in bpy.context.selected_objects if obj.type=="MESH" and obj.name.startswith("Unibody"))
    bpy.context.view_layer.objects.active = last
    # Realize bevels/curves then collapse the mirrored detail into one multi-material mesh.
    bpy.ops.object.convert(target="MESH")
    bpy.ops.object.join()
    vehicle = bpy.context.active_object
    vehicle.name = "Kestrel K-17"
    triangles = vehicle.modifiers.new("Deliver stable tangent bases", "TRIANGULATE")
    triangles.keep_custom_normals = True
    bpy.ops.object.modifier_apply(modifier=triangles.name)
    bpy.ops.export_scene.gltf(filepath=str(PRODUCTION_DIR / "Kestrel-Hero.glb"),export_format="GLB",
                             use_selection=True,export_normals=True,export_tangents=True,
                             export_cameras=False,export_lights=False)
    print(f"[KESTREL] {len(vehicle.data.vertices):,} vertices, {len(vehicle.data.polygons):,} polygons")
    return vehicle


def preview(path):
    def look_at(obj, location, target):
        obj.location = blender(location)
        obj.rotation_euler = (blender(target)-obj.location).to_track_quat("-Z","Y").to_euler()
    world = bpy.context.scene.world
    world.use_nodes = True
    node = world.node_tree.nodes.get("Background")
    node.inputs["Color"].default_value = (.055,.088,.12,1)
    node.inputs["Strength"].default_value = .46
    bpy.ops.object.camera_add()
    camera = bpy.context.object
    look_at(camera, (6.85,4.4,9.9), (0.0,.02,.15))
    camera.data.lens = 58
    bpy.context.scene.camera = camera
    for kind, name, energy, size, color, at, target in [
        ("AREA","Cloud opening",2200,5.8,(.67,.82,1),(2,7,3),(0,0,0)),
        ("AREA","Furnace bounce",1380,4.8,(1,.39,.15),(-4,2.5,5),(0,0,0)),
        ("AREA","Fill",1450,4.,(.45,.75,1),(5,3,-5),(0,0,0)),
        ("AREA","Back rim",1810,3.,(1,.65,.34),(-1,5,-4),(0,0,0)),
    ]:
        data = bpy.data.lights.new(name,kind)
        data.energy, data.shape, data.size, data.color = energy,"DISK",size,color
        light = bpy.data.objects.new(name,data)
        bpy.context.collection.objects.link(light)
        look_at(light,at,target)
    bpy.ops.mesh.primitive_plane_add(size=200,location=(0,0,-.79))
    bpy.context.object.data.materials.append(solid("Dark runway",(.03,.043,.05),.19,.42))
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.eevee.use_gtao = True
    scene.eevee.gtao_distance = 3
    scene.eevee.use_bloom = True
    scene.eevee.bloom_threshold = 1.2
    scene.eevee.bloom_intensity = .034
    scene.view_settings.view_transform = "Filmic"
    scene.view_settings.look = "Medium High Contrast"
    scene.render.resolution_x,scene.render.resolution_y = 1280,780
    scene.render.resolution_percentage = 100
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


def main():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    mat = materials()
    make_hull(mat)
    for side in (-1,1):
        make_wing(side,mat)
        engine(side,mat)
        fin(side,mat)
    decals(mat)
    export()
    if "--preview" in sys.argv:
        preview(sys.argv[sys.argv.index("--preview")+1])


if __name__ == "__main__":
    main()
