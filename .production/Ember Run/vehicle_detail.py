"""Model the K-17 rescue interceptor in Blender 3.6.

From the repository root, run:
    blender -b --factory-startup --python ".production/Ember Run/vehicle_detail.py"
Append `-- --preview /absolute/path.png` for the lighting inspection.
"""
import json
import math
from pathlib import Path
import struct
import sys

import bpy
import numpy as np

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
import vehicle as v
from compact_glb_images import compact_glb_images


def palette():
    granularity = v.paint_variation(512)
    return {
        "pearl": v.textured("Salt-worn ivory ceramic", (.79, .773, .723), granularity, (.02,.41), (.29,.54), .58,.23),
        "primer": v.textured("Rescue vermilion", (.786,.225,.039), granularity, (.018,.39), (.33,.53), .55,.26),
        "navy": v.textured("Ablative midnight enamel", (.202,.255,.296), granularity, (.09,.27), (.32,.59), .22,.24),
        "alloy": v.textured("Milled titanium, pickled finish", (.445,.458,.452), granularity, (.52,.82), (.28,.50), .19,.14),
        "steel": v.solid("Engine castings",(.148,.164,.168),.66,.432),
        "bronze": v.solid("Heat stained nickel",(.23,.101,.043),.65,.467),
        "dark": v.solid("Intake and gasket rubber",(.014,.019,.023),.08,.69),
        "cyan": v.solid("Blue ion arc",(.015,.19,.405),.2,.3,emission=((.05,.49,1),2.55)),
        "spark": v.solid("Hot ion discharge",(.12,.32,.58),.2,.27,emission=((.43,.812,1),4.9)),
        "glass": v.solid("Polarized canopy glazing",(.023,.063,.097),.24,.19,coat=.71),
        "white": v.solid("Oxide white stencil",(.88,.85,.77),.01,.52),
        "ink": v.solid("Graphite stencil",(.027,.037,.049),.03,.49),
        "red": v.solid("Port landing pilot",(.411,.030,.013),.12,.27,emission=((1,.14,.057),2.8)),
        "white-lamp": v.solid("Landing and formation lamps",(.361,.47,.59),.15,.27,emission=((.63,.84,1),1.9)),
    }


def seam(path, where, materials, *, power, width=.026, angles=(.15,math.pi-.15)):
    v.armor_joint("Stepped panel seal",path,where,materials["dark"],power=power,
                  width=width,raise_by=.011,angle=angles)


def painted_band(path, start, end, angles, paint, power=.54):
    between = [start] + [item[2] for item in path if end<item[2]<start] + [end]
    profile = []
    for at in between:
        x, y, z, rx, ry = v.section_between(path,at)
        profile.append((x,y,z,rx+.020,ry+.015))
    return v.loft("Enamel livery field",profile,paint,segments=28,
                  power=power,angle=angles,cap=False)


def canted_quad(name, corners, mat, depth=.015):
    # Extrude textured surfaces in x/y/z, preserving the plane used for lettering.
    pts = [v.Vector(point) for point in corners]
    outward = (pts[1]-pts[0]).cross(pts[2]-pts[0]).normalized()
    vertices = [tuple(point + outward * layer) for layer in (0,depth) for point in pts]
    faces = [(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]
    return v.mesh(name,vertices,faces,mat)


def tail_text(name, word, point, size, material):
    return v.stencil(name, word, point, size, material, face="aft")


def fuselage(m):
    # A long chine and wedge keel make the pressure vessel read as an aircraft.
    lower = [
        (0,-.19,2.46,.58,.31),(0,-.20,2.38,.713,.31),(0,-.216,1.65,.83,.367),
        (0,-.219,.50,1.097,.382),(0,-.182,-.42,1.147,.36),
        (0,-.154,-1.31,.956,.317),(0,-.128,-2.34,.70,.253),
        (0,-.059,-3.25,.35,.139),(0,-.045,-3.61,.13,.084),
        (0,-.044,-3.66,.068,.048),
    ]
    v.loft("Pressure shell · faceted dark keel",lower,m["navy"],segments=64,power=.46)
    skin = [
        (0,.075,2.47,.58,.229),(0,.083,2.414,.687,.258),(0,.105,1.67,.775,.293),
        (0,.10,.892,1.004,.337),(0,.084,-.109,1.172,.351),(0,.073,-1.06,1.035,.332),
        (0,.083,-1.84,.93,.245),(0,.057,-2.52,.67,.20),(0,.044,-3.27,.367,.139),
        (0,.037,-3.65,.136,.083),
    ]
    v.loft("Bowed ivory carapace",skin,m["pearl"],segments=64,power=.47,
           angle=(math.pi*.047,math.pi*.953),closed=True)
    painted_band(skin,-2.30,-3.62,(.164,math.pi-.164),m["primer"],power=.47)
    for z in (1.714,.99,-1.84,-2.25):
        seam(skin,z,m,power=.47,width=.024)
    for side in (-1,1):
        pts = [(side*(.811 if i==1 else xx),yy,zz)
               for i,(xx,yy,zz) in enumerate([(.671,.105,2.31),(.83,.141,1.56),
                       (1.063,.164,.46),(1.163,.125,-.34),(1.048,.139,-1.242),
                       (.733,.10,-2.375),(.33,.071,-3.31)])]
        v.pipe("Knife-edge chine",pts,.050,m["alloy"],2)
        v.pipe("Inner graphite seal",[(x*.99,y-.05,z) for x,y,z in pts],.024,m["dark"],1)
    for side in (-1,1):
        v.pipe("Folded forward lamps",[(side*.398,.195,-2.96),(side*.493,.185,-2.765),
                                     (side*.580,.176,-2.595)],.024,m["white-lamp"],1)

    pedestal = [
        (0,.254,1.928,.348,.104),(0,.268,1.53,.465,.156),(0,.398,.83,.606,.191),
        (0,.439,.23,.631,.197),(0,.360,-.89,.544,.185),(0,.287,-1.55,.416,.137),
        (0,.245,-1.982,.256,.097),(0,.244,-2.232,.167,.05),
    ]
    v.loft("Canopy armor coaming",pedestal,m["navy"],segments=38,power=.53)
    glass = [
        (0,.36,1.37,.356,.12),(0,.415,1.207,.441,.179),(0,.481,.834,.528,.236),
        (0,.506,.19,.553,.276),(0,.457,-.45,.510,.278),
        (0,.344,-1.101,.435,.218),(0,.284,-1.704,.315,.132),(0,.248,-1.968,.193,.071),
    ]
    v.loft("Swept armored canopy · night blue",glass,m["glass"],segments=36,power=.74)
    for face in (1,5):
        _,y,z,dx,dy = glass[face]
        canopy_bar = [(dx*math.copysign(abs(math.cos(i*math.pi/18))**.74, math.cos(i*math.pi/18)),
                       y+dy*math.sin(i*math.pi/18)**.74,z+.008) for i in range(19)]
        v.pipe("Canopy laminate retainer",canopy_bar,.027 if face==1 else .017,m["alloy"],1)
    for side in (-1,1):
        v.pipe("Canopy retention lip",[(side*(a+.019),y+.022,z) for _,y,z,a,_ in glass],.025,m["steel"],1)
        v.pipe("Escape plate amber index",[(side*.654,.43,.76),(side*.655,.444,.63),(side*.66,.429,.54)],.020,m["primer"],1)

    # Aft equipment block holds a single, readable warm stripe across the rear.
    v.box("Aft equipment block",(0,-.045,2.404),(.986,.462,.209),m["alloy"],.050)
    v.box("Aft louver cutout",(0,-.058,2.520),(.752,.272,.065),m["dark"],.025)
    for offset in range(9):
        x = (offset-4)*.075
        rib = [(x-.021,-.165,2.535),(x+.007,-.157,2.542),
               (x+.025,.063,2.549),(x+.001,.092,2.535)]
        canted_quad("Recessed louver fin",rib,m["steel"],.032)
    v.box("Solid shield under rescue strip",(0,.180,2.490),(1.182,.195,.136),m["steel"],.035)
    canted_quad("Vermilion rescue ID bar",[
        (-.556,.114,2.561),(.557,.114,2.561),
        (.532,.235,2.561),(-.525,.235,2.561)],m["primer"],.012)
    tail_text("Rear call sign","K E S T R E L",(0,.177,2.579),.149,m["white"])
    for x in (-.581,.581):
        v.box("Position lens housing",(x,.069,2.448),(.152,.172,.128),m["navy"],.022)
        v.box("Position lenses",(x,.068,2.521),(.124,.038,.037),m["red"],.007)
    # Rescue motion spots are integral rather than hovering geometry.
    for side in (-1,1):
        v.pipe("Ventral radiator equipment spine",[(side*.431,-.445,-2.385),(side*.75,-.583,-.264),
               (side*.73,-.575,.67),(side*.56,-.438,1.86)],.072,m["steel"],2)


def swept_wing(side, m):
    def rx(points):
        return [(side*x,z) for x,z in points]
    def y(x,z):
        return -.096-.138*(abs(x)-.78)+.051*z
    wing = rx([(.70,-1.724),(1.04,-1.78),(1.195,-1.61),(2.358,.25),(2.788,1.1),
               (2.87,1.57),(2.711,2.228),(2.395,2.44),(2.168,2.326),
               (1.989,1.653),(1.624,1.236),(1.301,.992),(.58,1.57)])
    v.armor("Wide swept loadbearing strake",wing,.235,y,m["navy"],.045)
    leading_surface = rx([(.76,-1.54),(1.02,-1.60),(1.189,-1.41),(2.365,.41),
                          (2.708,1.05),(2.803,1.552),(2.66,2.102),(2.296,2.31),
                          (2.152,2.132),(1.87,1.342),(1.483,.90),(.728,1.417)])
    v.armor("Ceramic wing fairing",leading_surface,.107,lambda x,z:y(x,z)+.104,m["pearl"],.029)
    leading_stripe = rx([(1.096,-1.368),(1.20,-1.385),(2.418,.537),(2.67,1.052),
                         (2.756,1.546),(2.672,1.823),(2.521,1.406),(2.33,.868),(1.55,-.365)])
    v.armor("Crimson leading wear stripe",leading_stripe,.019,lambda x,z:y(x,z)+.164,m["primer"],.010)
    trim_flap = rx([(1.94,1.298),(2.113,1.272),(2.63,1.954),(2.583,2.247),
                    (2.387,2.386),(2.221,2.225),(2.092,1.72)])
    v.armor("Beveled flight trim flap",trim_flap,.127,lambda x,z:y(x,z)+.018,m["navy"],.023)
    for step in range(3):
        z = 1.392+.15*step
        points = rx([(2.39,z),(2.573,z+.08),(2.55,z+.142),(2.367,z+.060)])
        v.armor("Maintenance stripe",points,.014,lambda x,z:y(x,z)+.179,m["ink"],0)
    for z in (.55,1.07):
        x = 2.32+.316*(z-.55)
        v.axis_cylinder("Flight surface flush fastener",(side*x,y(x,z)+.144,z),
                       (side*x,y(x,z)+.175,z),.028,m["steel"],12,.004)
    v.box("Wingtip composite housing",(side*2.755,-.268,1.63),(.225,.184,.462),m["steel"],.041)
    v.box("Aft navigation pilot",(side*2.756,-.253,1.863),(.14,.040,.038),
          m["red"] if side<0 else m["white-lamp"],.010)


def tail_fin(side,m):
    points = [
        (.217,.78),(.403,.88),(.874,1.346),(1.111,1.869),(1.075,2.239),
        (.952,2.345),(.823,2.206),(.629,1.81),(.459,1.714),(.372,2.231),(.231,2.259),
    ]
    n = len(points)
    width = [.127,.124,.084,.062,.058,.055,.077,.108,.127,.136,.170]
    vertices = []
    for sign in (-1,1):
        vertices.extend([(side*(1.796 + .50*y) + sign*w*.5,y,z) for (y,z),w in zip(points,width)])
    faces = [tuple(reversed(range(n))),tuple(range(n,2*n))]
    faces.extend((i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n))
    fin = v.mesh("Canted swept stabilizer",vertices,faces,m["navy"])
    v.bevel(fin,.037,3)
    tip_points = [(.825,1.50),(1.107,1.871),(1.075,2.199),
                  (.92,2.277),(.75,2.056),(.736,1.755)]
    for surface in (-1,1):
        coordinates = [(side*(1.796+.50*y)+surface*.048,y,z) for y,z in tip_points]
        v.mesh("White fin livery",coordinates,[tuple(range(len(coordinates)))[::surface]],m["pearl"])
    v.pipe("Tail fin anchor",[(side*1.93,.222,1.364),(side*2.116,.335,1.372),
                              (side*2.207,.645,1.618)],.054,m["alloy"],1)
    v.pipe("Fin tip position light",[(side*2.308,1.023,2.207),(side*2.307,1.01,2.257)],
           .019,m["red"],1)


def aft_fascia(side,m):
    x, y = side*1.42, -.07
    # Radial cowling has open cutouts and angular metal faceplates.
    v.ring("Bead-blasted hexagonal nozzle collar",x,y,
           [(2.673,.351),(2.686,.410),(2.624,.475),(2.489,.511),(2.421,.467),(2.617,.367)],
           m["alloy"],segments=12)
    v.ring("Dark refractory nozzle cup",x,y,
           [(2.645,.303),(2.647,.352),(2.42,.366),(2.151,.275),(2.148,.238),(2.47,.268)],
           m["dark"],segments=30)
    for i in range(10):
        a = i*math.tau/10
        end = a+.461
        v.ring("Electrostatic azimuth cell",x,y,
               [(2.642,.292),(2.642,.308),(2.619,.313),(2.603,.289)],
               m["spark"] if i%5==0 else m["cyan"],angle=(a,end),segments=4)
    v.ring("Glowing inner ion throat",x,y,
           [(2.585,.243),(2.592,.268),(2.374,.240),(2.376,.197)],m["cyan"],segments=36)
    v.axis_cylinder("Cavity rear end and drive rotor",(x,y,2.185),(x,y,2.216),.233,m["dark"],36,.009)
    v.axis_cylinder("Stator bolt", (x,y,2.216),(x,y,2.437),.108,m["bronze"],26,.022)
    v.axis_cylinder("Arc pilot",(x,y,2.414),(x,y,2.449),.063,m["spark"],20,.014)
    for i in range(14):
        a = i*math.tau/14
        def p(r,phi,z):
            return (x+math.cos(phi)*r,y+math.sin(phi)*r,z)
        vertices = [p(.103,a+.31,2.289),p(.22,a-.09,2.328),
                    p(.237,a+.02,2.312),p(.104,a+.46,2.254)]
        canted_quad("Swirled internal turbine blade",vertices,m["alloy"],.015)
    for i in range(6):
        a = (i+.5)*math.tau/6
        bx,by = x+.402*math.cos(a), y+.402*math.sin(a)
        v.axis_cylinder("Nozzle perimeter captive bolt",(bx,by,2.659),
                        (bx,by,2.694),.037,m["steel"],10,.008)

    # Tilted plug shields break up the mirror-perfect powertrain.
    for layer in (0,1):
        k = side
        x0 = x+k*(.28+.106*layer)
        yy = y+.32-.108*layer
        v.box("Nozzle electronic pillow",(x0,yy,2.419),(.185,.132,.375),m["bronze"],.023)
        v.box("Tail interlock housing",(x0,yy,2.62),(.127,.086,.035),m["navy"],.01)
        if layer == 0:
            v.box("Pilot interlock indicator",(x0,yy,2.643),(.081,.036,.020),m["red"],.006)


def drive(side,m):
    x, y = side*1.42, -.07
    pod = [
        (x,y,2.535,.441,.462),(x,y,2.455,.535,.506),(x+side*.047,y,2.12,.574,.513),
        (x+side*.064,y,1.50,.604,.502),(x+side*.049,y,.86,.557,.459),
        (x+side*.031,y,.245,.507,.420),(x+side*.017,y,-.35,.461,.36),
        (x-side*.056,y+.024,-.978,.392,.296),(x-side*.131,y+.085,-1.513,.297,.22),
    ]
    v.loft("Armored drive case",pod,m["navy"],segments=32,power=.33,cap=False,angle=(-math.pi/2,3*math.pi/2))
    shield = [(cx,cy+.027,z,r+.033,h+.046) for cx,cy,z,r,h in pod[1:]]
    v.loft("Shaped replaceable shielding",shield,m["pearl"],segments=28,power=.33,
          angle=(.20,math.pi-.20),cap=True,closed=True)
    # Large vermilion saddle. Leave ivory engine crowns for the black unit marking.
    edge = (.20,.94) if side>0 else (math.pi-.94,math.pi-.20)
    painted_band(shield,2.29,-.64,edge,m["primer"],power=.33)
    for z in (1.934,.497,-.89):
        seam(shield,z,m,power=.33,width=.020,angles=(.21,math.pi-.21))
    # Paired struts bridge from keel into nacelle as real little pieces.
    for station in (.857,1.84):
        v.axis_cylinder("Port lifting actuator",(side*.69,-.249,station),
                        (side*1.081,-.224,station),.105,m["bronze"],20,.014)
        v.axis_cylinder("Port titanium isolator",(side*.75,-.249,station),
                        (side*.856,-.241,station),.134,m["alloy"],20,.011)
    for z in (.89,1.19,1.49):
        v.box("Exposed radiator cutout",(side*1.92,.045,z),(.184,.161,.181),m["dark"],.025)
        v.box("Intake bright louver",(side*2.011,.051,z),(.035,.037,.120),m["steel"],.008)
    v.pipe("Visible insulated return line",
           [(side*1.82,-.325,-.51),(side*1.959,-.381,.32),
            (side*2.029,-.361,1.22),(side*1.986,-.28,2.249)],.036,m["bronze"],2)
    view = -1.514
    h, xx = y+.082,x-side*.13
    v.ring("Axial induction lip",xx,h,[(view+.006,.187),(view+.003,.232),
           (view+.11,.266),(view+.183,.204)],m["steel"],segments=14)
    v.axis_cylinder("Axial induction shadow",(xx,h,view+.129),(xx,h,view+.152),.18,m["dark"],20)
    for offset in range(-2,3):
        v.box("Inlet slats",(xx+.061*offset,h,view+.04),(.025,.276,.055),m["steel"],.006)

    # The numbering is on purpose-built panels, clear of the metallic lip.
    if side > 0:
        v.box("Registration plate standoff",(x,.436,2.504),(.29,.169,.205),m["steel"],.022)
        canted_quad("Rescue unit number plate",[(x-.22,.359,2.615),(x+.226,.359,2.615),
                    (x+.198,.535,2.615),(x-.183,.535,2.615)],m["ink"],.018)
        tail_text("Large aft unit number","17",(x,.447,2.639),.235,m["white"])
    else:
        for i in range(3):
            line = x + i*.107-.145
            canted_quad("Rescue units hazard slat",[(line-.048,.312,2.502),(line+.031,.313,2.504),
                        (line+.081,.461,2.505),(line+.004,.465,2.501)],m["primer"],.018)
    # A planar inspection panel straddles the swept upper casing. It gives the
    # identifier a dedicated surface visible from a normal chase camera.
    corners = [(x-.242,.543,1.615),(x+.259,.543,1.616),
               (x+.229,.522,1.019),(x-.241,.522,1.016)]
    canted_quad("Inset top nacelle plate",corners,m["steel"],.017)
    v.box("Top nacelle plate backing",(x,.482,1.316),(.389,.087,.514),m["dark"],.025)
    stencil = v.stencil("Dorsal unit code","K-17" if side>0 else "SAR",(x,.555,1.317),.249,m["white"],rotation=math.pi)
    stencil.rotation_euler.x = -.035
    for dx in (-.199,.199):
        for z in (1.08,1.55):
            v.axis_cylinder("Flush inspection plate captive bolt",(x+dx,.528+(.027 if z>1.2 else 0),z),
                            (x+dx,.546+(.027 if z>1.2 else 0),z),.020,m["alloy"],12,.002)
    aft_fascia(side,m)


def patch_degenerate_tangents(path):
    """Fill occasional undefined tangents on UV-degenerate Blender bevel tips."""
    data = bytearray(path.read_bytes())
    json_size = struct.unpack_from("<I", data, 12)[0]
    gltf = json.loads(data[20:20+json_size])
    bin_offset = 28+json_size

    def vectors(accessor_index, components):
        accessor = gltf["accessors"][accessor_index]
        view = gltf["bufferViews"][accessor["bufferView"]]
        offset = bin_offset + view.get("byteOffset",0) + accessor.get("byteOffset",0)
        stride = view.get("byteStride", components*4)
        return np.ndarray((accessor["count"],components),dtype="<f4",
                          buffer=data,offset=offset,strides=(stride,4))

    for model in gltf["meshes"]:
        for primitive in model["primitives"]:
            attrs = primitive["attributes"]
            tangents = vectors(attrs["TANGENT"],4)
            missing = np.linalg.norm(tangents[:,:3],axis=1) < .5
            if not np.any(missing):
                continue
            normals = vectors(attrs["NORMAL"],3)[missing]
            axis = np.eye(3)[np.argmin(np.abs(normals),axis=1)]
            replacement = np.cross(normals,axis)
            tangents[missing,:3] = replacement / np.linalg.norm(replacement,axis=1,keepdims=True)
            tangents[missing,3] = 1.
    path.write_bytes(data)


def export_model():
    bpy.ops.object.select_all(action="SELECT")
    hull = next(o for o in bpy.context.selected_objects if o.name.startswith("Pressure shell"))
    bpy.context.view_layer.objects.active = hull
    bpy.ops.object.convert(target="MESH")
    bpy.ops.object.join()
    body = bpy.context.active_object
    body.name = "Kestrel · Water Rescue K-17"
    triangles = body.modifiers.new("Fixed tangent triangles","TRIANGULATE")
    triangles.keep_custom_normals = True
    bpy.ops.object.modifier_apply(modifier=triangles.name)
    path = v.ART / "Kestrel-Detail.glb"
    bpy.ops.export_scene.gltf(filepath=str(path),export_format="GLB",
                             use_selection=True,export_normals=True,export_tangents=True,
                             export_cameras=False,export_lights=False)
    patch_degenerate_tangents(path)
    compact_glb_images(path)
    print(f"[KESTREL] {len(body.data.vertices):,} vertices, {len(body.data.polygons):,} triangles")


def main():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    materials = palette()
    fuselage(materials)
    for side in (-1,1):
        swept_wing(side,materials)
        drive(side,materials)
        tail_fin(side,materials)
    export_model()
    if "--preview" in sys.argv:
        v.preview(sys.argv[sys.argv.index("--preview")+1])


if __name__ == "__main__":
    main()
