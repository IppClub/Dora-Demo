"""Share buffers between identical images in a single-buffer Blender GLB."""

import json
from pathlib import Path
import struct


def buffer_references(value):
    if isinstance(value, dict):
        if "bufferView" in value:
            yield value
        for name, child in value.items():
            if name not in ("extras", "bufferViews"):
                yield from buffer_references(child)
    elif isinstance(value, list):
        for child in value:
            yield from buffer_references(child)


def compact_glb_images(path: Path):
    data = path.read_bytes()
    magic, version, size = struct.unpack_from("<4sII", data)
    json_size, json_type = struct.unpack_from("<I4s", data, 12)
    bin_size, bin_type = struct.unpack_from("<I4s", data, 20 + json_size)
    binary = data[28 + json_size:]
    if ((magic, version, size) != (b"glTF", 2, len(data))
            or (json_type, bin_type, bin_size) != (b"JSON", b"BIN\0", len(binary))):
        raise ValueError("Expected a two-chunk glTF 2.0 binary")
    document = json.loads(data[20:20 + json_size])
    views = document["bufferViews"]
    buffers = document["buffers"]
    if len(buffers) != 1 or "uri" in buffers[0]:
        raise ValueError("Expected one embedded glTF buffer")

    def view_data(index):
        view = views[index]
        first = view.get("byteOffset", 0)
        end = first + view["byteLength"]
        if view["buffer"] != 0 or not (0 <= first < end <= len(binary)):
            raise ValueError(f"Invalid GLB buffer view {index}")
        return binary[first:end]

    images = [image for image in document["images"] if "bufferView" in image]
    image_ids = {id(image) for image in images}
    references = list(buffer_references(document))
    other_views = {ref["bufferView"] for ref in references if id(ref) not in image_ids}
    first_view = {}
    aliases = {}
    for image in images:
        index = image["bufferView"]
        if index in other_views:
            continue
        key = (image["mimeType"], view_data(index))
        original = first_view.setdefault(key, index)
        if original != index:
            aliases[index] = original
    if not aliases:
        return

    compact = bytearray()
    compact_views = []
    new_indexes = {}
    for index, view in enumerate(views):
        if index not in aliases:
            new_indexes[index] = len(compact_views)
            compact_views.append(dict(view, byteOffset=len(compact)))
            compact.extend(view_data(index))
            compact.extend(b"\0" * (-len(compact) % 4))
    for ref in references:
        index = ref["bufferView"]
        ref["bufferView"] = new_indexes[aliases.get(index, index)]
    document["bufferViews"] = compact_views
    buffers[0]["byteLength"] = len(compact)

    encoded = json.dumps(document, separators=(",", ":"), ensure_ascii=False).encode("utf-8")
    encoded += b" " * (-len(encoded) % 4)
    header = struct.pack("<4sII", b"glTF", 2, 28 + len(encoded) + len(compact))
    json_header = struct.pack("<I4s", len(encoded), b"JSON")
    bin_header = struct.pack("<I4s", len(compact), b"BIN\0")
    path.write_bytes(header + json_header + encoded + bin_header + compact)
