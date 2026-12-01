"""Assemble Groove Rider into a standard TIC-80 cart. No SDK is required."""
from pathlib import Path
import struct

directory = Path(__file__).resolve().parents[1] / "Cartridge"
colors = "080d1b 14172b 28223f 473356 735077 b76b83 314c60 77819a e9513e f78066 5da6a4 98e0c0 f6a86a f8d28a b0aac6 fcead0"
def chunk(kind, data):
    return struct.pack("<BHB", kind, len(data), 0) + data

source = (directory / "Groove.lua").read_bytes()
palette = bytes.fromhex(colors)
(directory / "GrooveRider.tic").write_bytes(chunk(17,b"") + chunk(12,palette) + chunk(5,source))
