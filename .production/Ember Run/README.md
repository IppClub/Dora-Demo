# Ember Run 素材重建

[Dora-Demo 仓库根目录](../../)下的 `Ember Run` 包含游戏可直接加载的资源。本目录包含制作脚本、处理过的源贴图和原始录音。脚本根据自身路径定位游戏目录，并将生成结果写入 `Ember Run/Art` 或 `Ember Run/Audio`。

从 Dora-Demo 仓库根目录运行以下命令可重新获取扫描模型、环境光和源贴图。请先安装 Python 3、NumPy、Pillow、FFmpeg 和 glTF Transform CLI 4.3。

```sh
python3 -B ".production/Ember Run/Acquisition/acquire.py" /tmp/ember-run-polyhaven
python3 -B ".production/Ember Run/mirror_scans.py"
```

- `facility.py`、`dispatch.py`、`service_deck.py` 和 `skyline.py` 分别编译赛道、发车区、检修大厅与远景。可用 `facility.py --finish-gate` 单独重建终点拱门和混凝土贴图。
- `facility.py --road-shadows` 将引水桥墩、终点拱门和外侧岩壁的阴影烘进路面底色。`terrain_contacts.py` 按相同主光方向烘焙近坡接触阴影。
- `relief.py` 生成泄压轮外环、闸门、滑轨和联锁信号，`relief_water.py` 生成水帘模型和动画贴图。
- `spray.py` 生成翼下喷溅模型。`Facility/` 保存雾、尾焰等嵌入 GLB 前的贴图和备用眩光模型。环境天幕使用了 [CloudDeck.prompt.txt](CloudDeck.prompt.txt) 中的图像生成提示。`Scans/Jersey.glb` 是备用混凝土路障扫描。
- `soundscape.py` 使用 NumPy 和 SoundFile 生成 OGG 配乐与音效。原始录音和许可见 [实地录音署名](AudioSources/CREDITS.md)。

使用 Blender 3.6 重建 Kestrel K-17 机体和贴图。`vehicle.py` 将备用展示模型 `Kestrel-Hero.glb` 输出到制作目录，可用 `-- --preview /绝对路径.png` 渲染预览。`vehicle_detail.py` 生成游戏实际加载的 `Ember Run/Art/Kestrel-Detail.glb`。

```sh
blender -b --factory-startup --python ".production/Ember Run/vehicle.py"
blender -b --factory-startup --python ".production/Ember Run/vehicle_detail.py"
```

[游戏说明](../../Ember%20Run/README.md) · [第三方素材来源](../../Ember%20Run/ThirdPartyAssets.md)
