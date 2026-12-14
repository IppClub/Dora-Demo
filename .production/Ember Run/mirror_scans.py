"""Build reflection-only scan meshes using the installed glTF Transform CLI.

The original geometry, placement, and textures used by the main view stay
intact. The derivative files use the same CC0 Poly Haven sources.

* Cliff-A: Coastal Cliff 01, Rob Tuytel and Rico Cilliers
  https://polyhaven.com/a/coastal_cliff_01
* Cliff-B: Coastal Cliff 02, Rob Tuytel
  https://polyhaven.com/a/coastal_cliff_02
* Ridge: Mountainside, Dario Barresi and Rico Cilliers
  https://polyhaven.com/a/mountainside
"""
import argparse
import json
from pathlib import Path
import struct
import subprocess
import tempfile


from production_paths import ART_DIR

SCANS = ART_DIR / "Scans"
NAMES = ("Cliff-A", "Cliff-B", "Ridge")


def read_document(path):
    with path.open("rb") as stream:
        magic, version, _, length, chunk = struct.unpack("<4sIIII", stream.read(20))
        if magic != b"glTF" or version != 2 or chunk != 0x4E4F534A:
            raise ValueError(f"{path.name}: expected a glTF 2.0 binary")
        return json.loads(stream.read(length))


def triangles(document):
    return sum(document["accessors"][primitive["indices"]]["count"]//3
               for mesh in document["meshes"] for primitive in mesh["primitives"])


def verify(source, target):
    original = read_document(source)
    reduced = read_document(target)
    full_count, reduced_count = triangles(original), triangles(reduced)
    fraction = reduced_count/full_count
    if not 0.20 <= fraction <= 0.27:
        raise ValueError(f"{target.name}: expected 20–27% triangle ratio, got {fraction:.1%}")
    if len(reduced["images"]) != len(original["images"]) or any(
        "bufferView" not in image for image in reduced["images"]
    ):
        raise ValueError(f"{target.name}: PBR images must remain self-contained")
    if reduced["materials"] != original["materials"]:
        raise ValueError(f"{target.name}: original material parameters changed")
    print(f"{target.name}: {reduced_count:,} / {full_count:,} triangles ({fraction:.1%})")


def build(sources, output, gltf_transform):
    output.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix=".mirror-scans-", dir=output) as temporary:
        cache = Path(temporary)
        targets = []
        for name in NAMES:
            source = sources/f"{name}.glb"
            simplified = cache/f"{name}-reduced.glb"
            target = cache/f"{name}-Mirror.glb"
            subprocess.run([
                gltf_transform, "simplify", str(source), str(simplified),
                "--ratio", ".23", "--error", ".009", "--lock-border", "true",
            ], check=True)
            subprocess.run([
                gltf_transform, "resize", str(simplified), str(target),
                "--width", "1024", "--height", "1024", "--filter", "lanczos2",
            ], check=True)
            verify(source, target)
            subprocess.run([gltf_transform, "validate", str(target)], check=True)
            targets.append(target)
        size = sum(p.stat().st_size for p in targets)
        if size > 6_000_000:
            raise ValueError(f"Reflection scan bundle exceeds 6 MB ({size:,} bytes)")
        for target in targets:
            target.replace(output/target.name)
        print(f"Three reflection models: {size:,} bytes")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--sources", type=Path, default=SCANS)
    parser.add_argument("--output", type=Path, default=SCANS)
    parser.add_argument("--gltf-transform", default="gltf-transform")
    args = parser.parse_args()
    build(args.sources, args.output, args.gltf_transform)
