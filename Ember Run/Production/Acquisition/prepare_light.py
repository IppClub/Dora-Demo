"""Encode an HDRI for Dora's current equirectangular environment importer.

Dora's CPU IBL preparation applies an sRGB-to-linear transfer to all image
containers. Apply the inverse transfer before writing RGBE so the irradiance
and rough reflection sampling use the source's linear radiance. Retain the
unclipped source in the acquisition cache for any other rendering pipeline.
"""
import argparse
from pathlib import Path
import re
import struct
import subprocess

import numpy as np


def literal_packets(row):
    """Encode one scanline channel in Radiance's byte-oriented RLE."""
    size = len(row)
    packets = bytearray()
    start = pos = 0
    while pos < size:
        end = pos+1
        while end < size and end-pos < 127 and row[end] == row[pos]:
            end += 1
        if end-pos >= 4:
            if pos > start:
                packets.append(pos-start)
                packets.extend(row[start:pos])
            packets.extend((128+end-pos, row[pos]))
            start = pos = end
        else:
            pos += 1
            if pos-start == 128:
                packets.append(128)
                packets.extend(row[start:pos])
                start = pos
    if pos > start:
        packets.append(pos-start)
        packets.extend(row[start:pos])
    return packets


def prepare(source, output):
    with source.open("rb") as handle:
        header = handle.read(4096).split(b"\n\n", 1)[1]
        match = re.match(rb"-Y (\d+) \+X (\d+)\n", header)
        if not match:
            raise ValueError(f"Unsupported HDR image orientation: {source}")
        height, width = (int(part) for part in match.groups())
    raw = subprocess.check_output([
        "ffmpeg", "-hide_banner", "-loglevel", "error", "-i", str(source),
        "-frames:v", "1", "-pix_fmt", "gbrpf32le", "-f", "rawvideo", "-",
    ])
    rgba = np.frombuffer(raw, dtype="<f4").reshape(3, height, width)[[2, 0, 1]]
    rgb = rgba.transpose(1, 2, 0)
    corrected = np.where(rgb < 0.0031308, rgb*12.92, 1.055*np.maximum(rgb, 0)**(1/2.4)-0.055)
    maximum = corrected.max(axis=2)
    fraction, exponent = np.frexp(maximum)
    unit = np.divide(256*fraction, maximum, where=maximum > 0, out=np.zeros_like(maximum))
    rgbe = np.zeros((height, width, 4), dtype=np.uint8)
    rgbe[:, :, :3] = np.clip(corrected * unit[:, :, None], 0, 255).astype(np.uint8)
    rgbe[:, :, 3] = np.where(maximum > 0, exponent+128, 0)
    with output.open("wb") as target:
        target.write(b"#?RADIANCE\nFORMAT=32-bit_rle_rgbe\n\n")
        target.write(f"-Y {height} +X {width}\n".encode())
        scanline_start = struct.pack(">BBH", 2, 2, width)
        for scanline in rgbe:
            target.write(scanline_start)
            for channel in scanline.T:
                target.write(literal_packets(channel.tobytes()))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    prepare(args.source, args.output)
