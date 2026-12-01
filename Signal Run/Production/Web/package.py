"""Build one offline HTML game with locally embedded Dora and TIC-80 runtimes."""
import argparse
import base64
import gzip
import hashlib
import json
from pathlib import Path


def read_asset(path):
    data = path.read_bytes()
    return gzip.decompress(data) if path.suffix == ".gz" else data


def compressed_record(data):
    return base64.b64encode(gzip.compress(data, mtime=0)).decode()


bundle = Path(__file__).resolve().parent
cli = argparse.ArgumentParser(description=__doc__)
cli.add_argument("--repo", type=Path, required=True, help="Dora SSR source checkout containing Assets/www/web-player")
cli.add_argument("--tic-dir", type=Path, required=True, help="three generated TIC runtime files")
cli.add_argument("--out", type=Path, required=True, help="destination HTML file")
cli.add_argument("--game", type=Path, default=bundle.parents[1], help="Signal Run project directory")
cli.add_argument("--poster", type=Path, default=bundle / "poster.jpg", help="16:9 JPEG start frame")
args = cli.parse_args()
root, source, tic = args.repo.resolve(), args.game.resolve(), args.tic_dir.resolve()
assets = root / "Assets/www/web-player"
runtime = json.loads(read_asset(assets / "runtime.json.gz"))
files = {"signal-tic-core.wasm": compressed_record((tic / "signal-tic-core.wasm").read_bytes())}
manifest_files = []
for name in ("dora-player-runtime.js", "dora-player-runtime.wasm", "dora-player-runtime.data",
             "dora-audio-mixer.wasm", "audio-worklet.js"):
    archive = assets / (name + ".gz")
    if hashlib.sha256(read_asset(archive)).hexdigest() != runtime["files"][name]["sha256"]:
        raise ValueError(f"Dora runtime integrity check failed for {name}")
    files[name] = base64.b64encode(archive.read_bytes()).decode()


def add_game(name, data):
    digest = hashlib.sha256(data).hexdigest()
    url = f"assets/{digest}/{name}"
    manifest_files.append(dict(path=name, url=url, sha256=digest, size=len(data), startup=True))
    files[url] = compressed_record(data)


for path in sorted(source.rglob("*")):
    rel = path.relative_to(source)
    if not path.is_file() or any(part.startswith(".") for part in rel.parts):
        continue
    if ((len(rel.parts) == 1 and path.suffix == ".lua") or
            rel.parts[0] in {"Art", "Audio", "Model", "Cartridge", "Shader"}):
        add_game(rel.as_posix(), path.read_bytes())
add_game("WebGroove.lua", (bundle / "WebGroove.lua").read_bytes())

license_names = ["LICENSE-Dora.txt", "LICENSES.3rdparty.md", "NOTICE.txt"]
licenses = "\n\n".join(read_asset(assets / (name if (assets / name).exists() else name + ".gz")).decode()
                       for name in license_names)
licenses += "\n\nNoto Emoji\n" + (root / "Assets/Font/NotoEmoji-OFL.txt").read_text()
licenses += "\n\nSarasa Mono SC 0.9.1\n" + (bundle / "Sarasa-OFL.txt").read_text()
template=read_asset(root/'Assets/www/export-player/index.html.gz').decode().replace('@DORA_GODOT@','false').replace('lang="en"','lang="zh-CN"').replace('<title>Dora SSR Web Player</title>','<title>越维 SIGNAL RUN · Jazz Hip-Hop · Dora SSR</title>')
# The in-engine title card acts as a motionless first frame until the player starts.
poster=args.poster
if not poster.is_file(): raise SystemExit('Generate poster.jpg first.')
poster_url='data:image/jpeg;base64,'+base64.b64encode(poster.read_bytes()).decode()
template=template.replace('src="dora-logo.png"','src="data:image/png;base64,'+base64.b64encode((assets/'dora-logo.png').read_bytes()).decode()+'"')
template=template.replace('</head>','''<style>
html,body{background:#112c31;color:#f4e5c8}canvas{touch-action:none;-webkit-user-select:none;user-select:none}#status{background:#112c31}
#cover{position:fixed;inset:0;z-index:2;background:#112c31;display:grid;place-items:center;touch-action:manipulation}
#poster{aspect-ratio:16/9;width:min(100vw,177.77778vh);position:relative;background: url("'''+poster_url+'''") center/cover no-repeat}
#controls{position:absolute;bottom:13%;left:4.5%;display:flex;align-items:center;gap:1em;font-family:system-ui,sans-serif;font-size:clamp(10px,1.3vw,18px);color:#f4e5c8}
#launch{appearance:none;border:1px solid #f4e5c8;color:#173337;background:#f4e5c8;padding:.7em 1.2em;font:600 1em system-ui,sans-serif;cursor:pointer}
#launch:focus-visible{outline:3px solid #ef653e;outline-offset:4px}#launch:disabled{opacity:.75;cursor:wait}
#hint{padding:.4em .5em;background:#112c31da} #progress-bar{background:#f16a46}
</style></head>''')
template=template.replace('<body>','<body><div id="cover"><div id="poster"><div id="controls"><button id="launch" type="button" disabled>正在载入…</button><span id="hint">建议开启声音</span></div></div></div>')
manifest=dict(format='dora-web-game',version=1,engineVersion=runtime['engineVersion'],profile='dora-preset',entry='init.lua',files=manifest_files)
pre='''<script type="application/json" id="resources">'''+json.dumps(files,separators=(',',':'))+'''</script>
<script type="application/json" id="game-manifest">'''+json.dumps(manifest,separators=(',',':'))+'''</script>
<script type="text/plain" id="engine-notices">'''+licenses.replace('</script','<\\/script')+'''</script>'''
code=(tic/'signal-tic-core.js').read_text()+'\n'+(tic/'signal-tic.js').read_text()+'\n'+(bundle/'tic-disk.js').read_text()+'\n'+(bundle/'boot.js').read_text()
template=template.replace('<script src="@DORA_LOADER@"></script>',pre+'\n<script>'+code+'</script>')
args.out.parent.mkdir(parents=True, exist_ok=True)
args.out.write_text(template)
print(f"{args.out}, {args.out.stat().st_size:,} bytes, {len(manifest_files)} game assets")
