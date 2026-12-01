"""Build Signal Run's browser TIC-80 device from a Dora SSR source checkout.

Requires Python 3.9+ and emcc on PATH. The generated JS accepts in-memory WASM
and cartridge bytes. The game uses its separately composed stereo soundtrack.
"""
import argparse
from concurrent.futures import ThreadPoolExecutor
import os
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory


def build(repo, output):
    here = Path(__file__).resolve().parent
    vendor = repo / "Source" / "3rdParty"
    tic = vendor / "tic80"
    lua = vendor / "Lua"
    zlib = vendor / "Zip" / "zlib"
    if not (tic / "tic.c").is_file():
        raise SystemExit(f"Cannot find the Dora TIC-80 sources under {vendor}")

    flags = ["-Oz", "-flto", "-std=gnu11", "-DNDEBUG",
             "-I" + str(vendor), "-I" + str(lua), "-I" + str(zlib)]
    sources = []
    for folder in (lua, zlib, tic, tic / "core", tic / "api"):
        sources.extend(sorted(folder.glob("*.c")))
    sources.append(here / "bridge.c")
    output.mkdir(parents=True, exist_ok=True)

    # Temporary objects belong to this compiler invocation, even for concurrent builds.
    with TemporaryDirectory(prefix="signal-tic-") as scratch:
        def compile_file(source):
            obj = Path(scratch) / (source.parent.name + "-" + source.name + ".o")
            registry = ["-include", str(here / "lua-only.h")] if source == tic / "script.c" else []
            subprocess.run(["emcc", *flags, *registry, "-c", str(source), "-o", str(obj)], check=True)
            return str(obj)

        with ThreadPoolExecutor(max_workers=min(8, os.cpu_count() or 1)) as pool:
            objects = list(pool.map(compile_file, sources))
        subprocess.run(["emcc", *flags, *objects, "--no-entry",
                        "-sMODULARIZE=1", "-sEXPORT_NAME=SignalTicModule",
                        "-sENVIRONMENT=web,worker,node", "-sFILESYSTEM=0",
                        "-sSUPPORT_LONGJMP=emscripten", "-sALLOW_MEMORY_GROWTH=1",
                        "-sINITIAL_MEMORY=16777216",
                        "-sEXPORTED_FUNCTIONS=_malloc,_free,_signal_open,_signal_draw,_signal_error,_signal_close",
                        "-sEXPORTED_RUNTIME_METHODS=HEAPU8,UTF8ToString",
                        "-o", str(output / "signal-tic-core.js")], check=True)

    # Keep the upstream notices in the single-file player when the JS is inlined.
    components = [("TIC-80", tic / "LICENSE"), ("Lua", lua / "LICENSE"), ("zlib", zlib / "LICENSE")]
    notices = "\n\n".join(name + "\n" + file.read_text() for name, file in components)
    notice_comment = "/*!\n" + notices.replace("*/", "* /") + "\n*/\n"
    api = (here / "signal-tic.js").read_text()
    (output / "signal-tic.js").write_text(notice_comment + api)
    print("Built signal-tic-core.js, signal-tic-core.wasm and signal-tic.js")


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--repo", type=Path, required=True, help="Dora SSR source checkout")
    cli.add_argument("--out", type=Path, required=True, help="destination for the three runtime files")
    args = cli.parse_args()
    build(args.repo.resolve(), args.out.resolve())
