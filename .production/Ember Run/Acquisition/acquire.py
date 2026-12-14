"""Acquire, verify, and prepare the CC0 Poly Haven assets used in Ember Run.

Build-time dependencies are NumPy, Pillow, FFmpeg and glTF Transform CLI 4.3.
Use a separate cache directory for source payloads.
"""
import argparse
from concurrent.futures import ThreadPoolExecutor
from hashlib import md5
import json
from pathlib import Path
import struct
import subprocess
import sys
import tempfile
from urllib.request import Request, urlopen

import numpy as np

from prepare_light import prepare as prepare_light
from prepare_materials import prepare as prepare_materials

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from production_paths import ART_DIR, MATERIALS_DIR, PRODUCTION_DIR


USER_AGENT = "DoraSSR Ember Run CC0 asset acquisition"
SCANS = (
    ("coastal_cliff_01", "Cliff-A", "2k", 0.14, 0.003, True),
    ("coastal_cliff_02", "Cliff-B", "2k", 0.08, 0.0035, True),
    ("mountainside", "Ridge", "1k", 0.17, 0.0035, True),
    ("concrete_road_barrier", "Jersey", "1k", 0.14, 0.0035, False),
    ("utility_box_01", "Utility", "1k", None, None, False),
)
MATERIALS = (("concrete", "Pier"), ("asphalt_track", "Runway"), ("metal_plate", "Steel"), ("aerial_rocks_01", "Basalt"))
SKY = "industrial_sunset_puresky"


def fetch(url):
    with urlopen(Request(url, headers={"User-Agent": USER_AGENT}), timeout=60) as response:
        return response.read()


def record(name, cache):
    path = cache / f"{name}.json"
    if not path.exists():
        path.write_bytes(fetch(f"https://api.polyhaven.com/files/{name}"))
    return json.loads(path.read_bytes())


def download(entry, path):
    def valid(data):
        return len(data) == entry["size"] and md5(data, usedforsecurity=False).hexdigest() == entry["md5"]

    if path.exists() and valid(path.read_bytes()):
        return
    data = fetch(entry["url"])
    if not valid(data):
        raise ValueError(f"Poly Haven size or checksum differs for {path.name}")
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(data)


def repair_tangents(path):
    """Give UV-degenerate scan samples a deterministic orthogonal tangent."""
    glb = bytearray(path.read_bytes())
    json_size = struct.unpack_from("<I", glb, 12)[0]
    doc = json.loads(glb[20:20+json_size])
    binary_start = 28+json_size

    def attribute(index, components):
        accessor = doc["accessors"][index]
        view = doc["bufferViews"][accessor["bufferView"]]
        offset = binary_start + view.get("byteOffset", 0) + accessor.get("byteOffset", 0)
        return np.ndarray((accessor["count"], components), dtype="<f4", buffer=glb,
                          offset=offset, strides=(view.get("byteStride", 4*components), 4))

    for mesh in doc["meshes"]:
        for primitive in mesh["primitives"]:
            attr = primitive["attributes"]
            tangents = attribute(attr["TANGENT"], 4)
            degenerate = np.linalg.norm(tangents[:, :3], axis=1) < 1e-6
            normals = attribute(attr["NORMAL"], 3)[degenerate]
            if not len(normals):
                continue
            least_aligned = np.argmin(np.abs(normals), axis=1)
            basis_axes = np.eye(3)[least_aligned]
            fixed = np.cross(basis_axes, normals)
            tangents[degenerate, :3] = fixed / np.linalg.norm(fixed, axis=1)[:, None]
            tangents[degenerate, 3] = 1.0
    path.write_bytes(glb)


def acquire(cache, output, materials_output, tool, alternate_scans=None):
    cache.mkdir(parents=True, exist_ok=True)
    output.mkdir(parents=True, exist_ok=True)
    if alternate_scans is not None:
        alternate_scans.mkdir(parents=True, exist_ok=True)
    files = []
    for name, _, resolution, _, _, _ in SCANS:
        gltf = record(name, cache)["gltf"][resolution]["gltf"]
        files.append((gltf, cache / name / f"{name}.gltf"))
        files.extend((item, cache / name / target) for target, item in gltf["include"].items())
    for name, prefix in MATERIALS:
        spec = record(name, cache)
        for channel, suffix in (("Diffuse", "Base"), ("nor_gl", "Normal"), ("arm", "ORM")):
            files.append((spec[channel]["2k"]["jpg"], cache / "maps" / f"{prefix}-{suffix}.jpg"))
    source_sky = cache / f"{SKY}.hdr"
    files.append((record(SKY, cache)["hdri"]["2k"]["hdr"], source_sky))
    with ThreadPoolExecutor(max_workers=8) as pool:
        downloads = [pool.submit(download, entry, path) for entry, path in files]
        for future in downloads:
            future.result()
    with tempfile.TemporaryDirectory(prefix="ember-scans-") as tmp:
        for name, alias, _, ratio, error, keep_border in SCANS:
            source = cache / name / f"{name}.gltf"
            if ratio is not None:
                simplified = Path(tmp) / f"{name}.glb"
                args = [tool, "simplify", str(source), str(simplified),
                        "--ratio", str(ratio), "--error", str(error)]
                if keep_border:
                    args.extend(("--lock-border", "true"))
                subprocess.run(args, check=True)
                source = simplified
            directory = alternate_scans if alias == "Jersey" and alternate_scans is not None else output
            target = directory / f"{alias}.glb"
            subprocess.run([tool, "tangents", str(source), str(target)], check=True)
            repair_tangents(target)
    prepare_materials(cache / "maps", materials_output)
    prepare_light(source_sky, output / "StormLight.hdr")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("cache", type=Path, help="Download cache directory.")
    parser.add_argument("--gltf-transform", default="gltf-transform")
    parser.add_argument("--output", type=Path, help=f"Scan GLB and HDR output directory. Defaults to {ART_DIR / 'Scans'}.")
    parser.add_argument("--materials-output", type=Path,
                        help="Prepared map output directory. Defaults to the production Materials directory, or Materials within a custom --output.")
    args = parser.parse_args()
    output = args.output or ART_DIR / "Scans"
    materials_output = args.materials_output or (args.output / "Materials" if args.output else MATERIALS_DIR)
    alternate_scans = PRODUCTION_DIR / "Scans" if args.output is None else None
    acquire(args.cache, output, materials_output, args.gltf_transform, alternate_scans=alternate_scans)
