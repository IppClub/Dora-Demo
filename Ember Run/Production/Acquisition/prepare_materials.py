"""Prepare project-ready PBR channels from Poly Haven 2K texture files.

Input names match the acquisition manifest. Pillow and NumPy are build-time
dependencies. Art/Scans/Materials already contains the prepared maps.
"""
import argparse
from pathlib import Path

import numpy as np
from PIL import Image


def prepare(source, output, materials=(("Pier", 1536), ("Runway", 1536), ("Steel", 1024), ("Basalt", 1024))):
    output.mkdir(parents=True, exist_ok=True)
    for name, resolution in materials:
        images = {}
        for channel in ("Base", "Normal", "ORM"):
            path = source / f"{name}-{channel}.jpg"
            with Image.open(path) as image:
                images[channel] = np.asarray(
                    image.convert("RGB").resize((resolution, resolution), Image.Resampling.LANCZOS),
                    dtype=np.float32,
                ).copy()
        if name in ("Pier", "Runway", "Basalt"):
            images["ORM"][:, :, 2] = 0
        for channel, pixels in images.items():
            image = Image.fromarray(np.rint(np.clip(pixels, 0, 255)).astype(np.uint8))
            suffix = "png" if channel == "ORM" else "jpg"
            target = output / f"{name}-{channel}.{suffix}"
            if suffix == "jpg":
                image.save(target, quality=94, subsampling=0)
            else:
                image.save(target, optimize=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path, help="Directory containing downloaded source maps.")
    parser.add_argument("output", type=Path, nargs="?", default=Path(__file__).resolve().parents[2] / "Art/Scans/Materials")
    args = parser.parse_args()
    prepare(args.source, args.output)
