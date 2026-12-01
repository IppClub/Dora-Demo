# 越维 / SIGNAL RUN · Jazz Hip-Hop 版

《越维》是一支用多萝珍奇引擎（Dora SSR）制作的 56 秒可玩短片。第一道信号来自一台 TIC-80。驾驶像素飞船接住三枚音符，唱片的中心会打开，变成海港上空的机械透镜。接下来是一段二维三航道接力，最后跟随纸翼信使飞入三维海峡，把信号送到彼岸。

## 观看和驾驶

打开交付的单文件 HTML，点封面进入并启用声音。也可以在 Dora 中打开工程目录，或连接本地引擎后运行以下命令。

```sh
Dora cli run -p "/path/to/SignalRun"
```

全片可以自动驾驶。TIC-80 小游戏有独立的收集计数。飞船接住音符时，道具立即消失，收集点亮起一圈像素粒子。进入二维海港后可以继续观看，也可以接管信使。

| 阶段 | 时间 | 键盘 | 触摸 |
| --- | --- | --- | --- |
| TIC-80 唱片公路 | 0–8 秒 | ← → 或 A D 左右驾驶 | 按住画面左侧或右侧 |
| 片头透镜 | 8–12 秒 | | |
| 二维海港 | 12–28 秒 | ↑ ↓ 或 W S 换轨 | 点画面的上、中、下三段选航道 |
| 三维海峡 | 28–52 秒 | ← → 或 A D 转向，按住空格推进 | 按住并左右拖动 |
| 发射 | 50 秒 | 穿过终端时按住空格 | 穿过终端时持续按住画面 |
| 重播 | 片尾 | 随时按 R | 片尾出现重播提示后轻触 |

二维三枚信标在第 16、20、24 秒依次经过上、下、中轨。检查点的后半环先被船身遮住，前半环再掠过机翼。进入海峡后，持续向左或向右驾驶，镜头会缓缓随转，可以从不同角度观察拱门后的夕阳和水上反光。收集结果和最后一次发射是否成功都会显示在片尾。

## 场景和原声

- `Cartridge/GrooveRider.tic` 是 240×136、16 色的 TIC-80 卡带，可在 TIC-80 里单独打开。玩法及画面写在 `Cartridge/Groove.lua`，运行 `python3 Production/cartridge.py` 可重新打包。Dora 桌面版通过 `TIC80Node` 运行卡带，交付的离线网页内嵌 TIC-80 核心。
- `Timeline.lua` 保存全片段落和 90 BPM 拍长。`Film.lua` 安排镜头、字幕和转场，`Optics.lua` 绘制透镜。`Pilot.lua` 管理驾驶、信标和发射判定。
- `Relay.lua` 用 DrawNode 绘制二维港口。飞船爬升时抬头，下降时压低机头，进入平飞后回正。第 16 秒第一道门的鼓点切入侧面近景，跟完飞船俯冲穿过第二道门。第 24 秒第三道门的鼓点切回全景，前方的传送口随之入画。飞船在终点门里收小消失，门心绽开粒子。第 28 秒，光圈由二维海港过渡到三维海峡。日轮下缘的九道印刷纹从上到下逐渐加宽，柔化的边沿在缩小画面时仍然清晰。
- `Depth.lua` 用 Camera3D、带深度测试的 XYZ 网格和独立的 RenderTarget 绘制海峡。第 36、44、48 秒依次切换近跟、远景和终端近景。镜头沿海面推进，侧移跟飞，再升高拉远交代拱门和航线，最后俯近跟进终端。云层与日轮处在不同距离。拱门及底座在水线处裁切，再生成倒影。渲染时将天空、日轮、水面、倒影和前景分别标记，供光照着色器读取。
- `Shader/fs_signal.sc` 和 `Effects.lua` 提供三种后处理。开场用曲面玻璃、磷光扫描线和边缘轻微色差。二维海港用暖纸高光、蓝绿色油墨和固定纸纹。三维海峡用冷暖分色和柔和的高光过渡处理夕照。转向时，着色器根据视线与阳光的夹角、拱门后露出的日轮面积计算光晕。海面的每一点按世界坐标取波浪法线，随观察角度反射日光，形成铜金色的水路。`Shader/` 附带网页和 macOS Metal 使用的着色器二进制。
- `Audio/SignalRun.ogg` 是与影片等长的原创立体声原声。片头芯片旋律过渡到 Rhodes 电钢琴和拨弦低音。三维段由电钢琴领奏，铜管和颤音琴在句尾应答。音符与切镜鼓点保存在 `Production/ScoreEvents.lua`，Dora 使用自带的 GeneralUser GS SoundFont 渲染电钢琴、拨弦低音、颤音琴和小号。Lua 合成的鼓组和芯片声与这些音轨混合，再通过 Dora 的原生 Vorbis 编码器导出 OGG。

## 在 Dora 中生成原声

```sh
Dora cli run -p "/path/to/SignalRun" --entry Production/Score.lua
```

在包含 `Audio:encodeOgg` 的原生 Dora 构建中运行。生成结束后，日志会打印 Dora 可写目录中的 `SignalRun-Dora.ogg` 路径。将它复制为工程中的 `Audio/SignalRun.ogg`，即可用于游戏播放、离线网页打包和成片音轨。

单文件离线网页的重建步骤见 [网页打包说明](Production/Web/README.md)。

## 重新导出影片

在工程根目录创建可选的 `SignalRun-export.json`，指定已存在的父目录下的输出目录。默认输出到 Dora 可写目录中的 `SignalRun-frames`。整片默认为 1920×1080、60 fps、3360 帧。

```json
{"output":"/path/to/SignalRun-frames"}
```

调用 Dora 的离线取帧入口。输出目录出现 `complete.json` 后，用 FFmpeg 合入项目原声。

```sh
Dora cli run -p "/path/to/SignalRun" --entry Production/Export.lua
ffmpeg -framerate 60 -i "/path/to/SignalRun-frames/frame-%06d.png" \
  -i "/path/to/SignalRun/Audio/SignalRun.ogg" \
  -vf "scale=out_color_matrix=bt709:out_range=tv,format=yuv420p" \
  -c:v libx264 -crf 16 -tune animation -colorspace bt709 -color_trc bt709 -color_primaries bt709 \
  -c:a aac -b:a 256k -movflags +faststart "Signal Run - Jazz Hip-Hop.mp4"
```

可以用 `{"times":[2,8,15.97,28,38.24,50,54.5]}` 导出指定时刻的画面。帧号从零开始。片头及片尾主标题使用 Boldonse 和思源黑体字形，其他字幕使用引擎自带的更纱黑体。片尾标志来自 Dora SSR 引擎仓库的 `Assets/Image/logo.png`。
