# 余烬航线 · Ember Run

Dora SSR 原生 3D 悬浮竞速演示。驾驶 Kestrel K-17 沿 1.92 公里的海岸泄洪设施航行，穿过引水栈道、水轮机检修廊和泄洪口。撞击会损伤船体，回收推进核心可以补能。结算根据回收数和船体状态评级。最快手动成绩保存在本机。

## 运行

使用支持 `Model3D`、`Camera3D`、`View3D` 和 `AudioBus` 的 Dora SSR 桌面版。在 Dora Web IDE 打开项目并运行 `init.lua`。也可在已启动 Dora 服务后运行以下命令。

```sh
Dora cli run -p "/path/to/Ember Run"
```

| 操作 | 按键 |
| --- | --- |
| 起飞或手动重赛 | Enter |
| 自动观演 | Tab |
| 转向 | A、D 或方向键 ←、→ |
| 推进 | Space 或 Shift |
| 空力制动 | S 或方向键 ↓ |
| 暂停或继续 | Esc |
| 重飞当前模式 | R |
| 开关雨线、水雾、速度粒子和镜头动效 | C |
| 静音或恢复声音 | M |
| 保存引擎画面截图 | F12 |

底部航道预览显示前方 210 米。青色菱形是推进核心，橙色横条是路障，白色箭头显示飞船横向位置。按住空力制动可减速并更快切换航线。贴边驾驶时，擦碰护栏会损伤船体并损失速度。

回收 1,696 米处的联锁核心会启动泄洪站。护栏信号把脉冲传到泄压轮，转子加速、两侧闸门外移，随后水帘倾泻到护栏外。手动驾驶沿用追尾机位，航道在联锁待机时也可通过。

## 实时场景与声音

新版从 Kestrel 发车区出发，经取水工架和溢流口进入发电机检修大厅。发车区的桁架、管线和钠灯与大厅的吊装设备使用独立模型。

- `Route.lua` 描述弯道和起伏。`World.lua` 管理场景剔除、HDR 环境光、阴影、灯光和雾。栈道、厂房与航标使用 glTF 模型。赛道以不重复的沿程贴图描述湿膜和排水积水。外场有两层远山及引水、增压和排风设施的轮廓。
- `WetDeck.lua` 和 `Shader/fs_wet_deck.sc` 将护栏灯和场景的镜面反射写进路面材质。`MirrorCapture.lua` 从赛道的局部积水平面捕获棚架、立柱和灯具。镜像通道使用轻量岩壁模型，并在视野中没有可采样积水时跳过捕获。深水保留结构的轮廓，浅湿区域和远处的反射更柔和。护栏灯及其漫射光斑固定在赛道上。
- `Cinematics.lua` 负责机位过渡。起飞镜头从侧后方接入追尾机位，自动观演会在开阔路段调度侧后方机位，越过终点后再转到车头侧面。推进时视野逐渐展开，手动驾驶保持连续的追尾镜头。
- `Soundscape.lua` 根据赛段连续混合三条同步配乐声部。高速气流随速度增强，推进有启动、持续喷流和卸压，制动使用反推气流。水流、检修风机、蒸汽和反应堆通过 3D 声源设置距离衰减和多普勒。检修廊内加入低通与混响，拾取、碰撞和冲线会短暂压低配乐。
- `Post.lua` 将 Camera3D 画面渲染到离屏目标，在 1/4 和 1/8 尺寸缓冲中计算泛光，并在原分辨率用近邻亮度抗锯齿后统一做色调映射，再合成仪表。
- `Hud.lua` 负责仪表和航道预览。`Flight.lua` 负责驾驶、收集、碰撞和结算。冲线日志记录在赛段内的平均及 p95 帧时（毫秒）。`Vfx.lua` 使用原生 `Trail3D` 与 `Particle3D` 绘制尾迹、雨、推进冲击环、火花和水雾。旧版引擎不支持相应接口时，保留静态离子喷焰，并回退到模型火花与 `Wake.lua` 的翼下喷溅。

## 素材与重建

- [第三方素材清单](ThirdPartyAssets.md) 包含 Poly Haven CC0 扫描模型、材质和 HDRI 的来源。
- `Production/mirror_scans.py` 使用 glTF Transform 生成镜像通道使用的轻量岩壁模型。
- `Production/relief.py` 生成泄压轮外环、闸门、滑轨和联锁信号。`Production/relief_water.py` 生成水帘模型和流动贴图。`ReliefStation.lua` 根据玩家的核心回收和航程推进演出。
- `Production/facility.py --finish-gate` 单独重建终点拱门和混凝土贴图。门后玄武岩台地沿用 `Production/skyline.py` 生成的远景网格。
- `Production/facility.py --road-shadows` 将引水桥墩、终点拱门和外侧岩壁的投影烘进路面底色。`Production/terrain_contacts.py` 按相同主光方向烘焙近坡接触阴影。
- `Production/vehicle_detail.py` 使用 Blender 生成 Kestrel K-17 的曲面机体、底色、法线、金属度与粗糙度贴图。`Production/facility.py`、`Production/dispatch.py`、`Production/service_deck.py` 和 `Production/skyline.py` 编译赛道、发车区、检修大厅与远景。`Production/spray.py` 生成翼下喷溅模型。环境天幕由内置 ImageGen 制作，使用的提示见 [CloudDeck.prompt.txt](Production/CloudDeck.prompt.txt)。
- `Production/soundscape.py` 使用 NumPy 和 SoundFile 生成 OGG 音乐与音效，环境混音包含两段 [CC0 实地录音](Production/AudioSources/CREDITS.md)。
- 游戏只加载随项目收录的素材。标题字体采用 Barlow Condensed，随附 [OFL 许可证](Art/OFL.txt)。项目代码沿用 Dora-Demo 的 [MIT 许可证](LICENSE.txt)。
