# 离线网页版

在 Dora-Demo 的 `Signal Run` 工程目录执行以下两条命令。需要 Python 3 和已经激活的 Emscripten 工具链（命令行可执行 `emcc`）。`--repo` 指向包含匹配的 `Assets/www/web-player` 和原生依赖源码的 Dora SSR 检出目录。

```sh
python3 Production/Web/TIC/build.py --repo /path/to/Dora-SSR --out build/signalrun-tic
python3 Production/Web/package.py --repo /path/to/Dora-SSR --tic-dir build/signalrun-tic --out build/SignalRun.html
```

从单独的游戏源码包构建时，在解压后的工程根目录执行同样的命令。双击生成的 HTML，浏览器即可在本地运行全片。

同一份 `Cartridge/GrooveRider.tic` 在网页内嵌的 TIC-80 核心中逐帧执行。Dora 把当前帧和方向键写入内存文件，TIC-80 将原生 240×136 的 RGBA 画面传给 Dora 精灵纹理。像素开场的 CRT 着色、后续场景、音频、转场和键盘／触屏操作都由游戏工程控制。

打包器写入引擎和字体声明。TIC 构建脚本从本次使用的引擎源码复制 TIC-80、Lua、zlib 的授权文本。开场封面来自本作原生引擎导出的第 10 秒，可用 `--poster` 传入其他 16:9 JPEG。
