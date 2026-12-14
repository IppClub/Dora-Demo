# 第三方素材

海岸岩壁、工业设施道具、PBR 表面贴图和 HDR 光照均取自 Poly Haven 原始素材库。下面所列素材使用 CC0 1.0，Dora-Demo 仓库提供处理后的版本。[Poly Haven 素材许可](https://polyhaven.com/license) · [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/)

| 项目文件 | 原始素材与作者 | 处理 |
| --- | --- | --- |
| `Art/Scans/Cliff-A.glb` | [Coastal Cliff 01](https://polyhaven.com/a/coastal_cliff_01) · Rob Tuytel、Rico Cilliers | 2K PBR，64,652 个三角面 |
| `Art/Scans/Cliff-B.glb` | [Coastal Cliff 02](https://polyhaven.com/a/coastal_cliff_02) · Rob Tuytel | 2K PBR，75,460 个三角面 |
| `Art/Scans/Ridge.glb` | [Mountainside](https://polyhaven.com/a/mountainside) · Dario Barresi、Rico Cilliers | 1K PBR，26,090 个三角面 |
| `.production/Ember Run/Scans/Jersey.glb` | [Concrete Road Barrier](https://polyhaven.com/a/concrete_road_barrier) · Amal Kumar | 1K PBR，8,528 个三角面 |
| `Art/Scans/Utility.glb` | [Utility Box 01](https://polyhaven.com/a/utility_box_01) · James Ray Cock | 1K PBR，4,404 个三角面 |
| `Art/Scans/StormLight.hdr` | [Industrial Sunset (Pure Sky)](https://polyhaven.com/a/industrial_sunset_puresky) · Sergej Majboroda、Jarod Guest | 2048 × 1024 RGBE，补偿 Dora 环境加载器的颜色传递函数 |
| `.production/Ember Run/Materials/Pier-*` | [Concrete](https://polyhaven.com/a/concrete) · Rob Tuytel | 1536 × 1536，原材质覆盖 4 × 4 米 |
| `.production/Ember Run/Materials/Runway-*` | [Asphalt Track](https://polyhaven.com/a/asphalt_track) · Dimitrios Savva | 1536 × 1536，原材质覆盖 2 × 2 米。保留扫描的微观细节，积水由沿赛道摆放的独立网格表现 |
| `.production/Ember Run/Materials/Steel-*` | [Metal Plate](https://polyhaven.com/a/metal_plate) · Rob Tuytel | 1024 × 1024，原材质覆盖 0.5 × 0.5 米 |
| `.production/Ember Run/Materials/Basalt-*` | [Aerial Rocks 01](https://polyhaven.com/a/aerial_rocks_01) · Rob Tuytel | 1024 × 1024，岸坡连续地形 PBR |

扫描模型将基础色、切线空间法线、环境遮蔽及金属度和粗糙度贴图嵌入 GLB。地形减面保留扫描边界，全部模型在导出时生成 MikkTSpace 切线。独立表面纹理使用 sRGB 色图、OpenGL 法线、线性 ORM 贴图。ORM 的 R、G、B 分别存储环境遮蔽、粗糙度和金属度。

`.production/Ember Run/Acquisition/acquire.py` 获取官方文件，核对 Poly Haven 公布的文件大小与校验值，构建扫描 GLB、湿润路面和 HDR。重建使用 Python 3、NumPy、Pillow、FFmpeg 和 glTF Transform CLI 4.3。运行游戏直接加载已收录的素材。从 Dora-Demo 仓库根目录执行以下命令。

```sh
python3 -B ".production/Ember Run/Acquisition/acquire.py" /tmp/ember-run-polyhaven
```
