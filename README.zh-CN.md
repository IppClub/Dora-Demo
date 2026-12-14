# Dora SSR 游戏示例

[![IppClub](https://img.shields.io/badge/I%2B%2B%E4%BF%B1%E4%B9%90%E9%83%A8-%E8%AE%A4%E8%AF%81-11A7E2?logo=data%3Aimage%2Fsvg%2Bxml%3Bcharset%3Dutf-8%3Bbase64%2CPHN2ZyB2aWV3Qm94PSIwIDAgMjg4IDI3NCIgeG1sbnM9Imh0dHA6Ly93d3cudzMub3JnLzIwMDAvc3ZnIiB4bWw6c3BhY2U9InByZXNlcnZlIiBzdHlsZT0iZmlsbC1ydWxlOmV2ZW5vZGQ7Y2xpcC1ydWxlOmV2ZW5vZGQ7c3Ryb2tlLWxpbmVqb2luOnJvdW5kO3N0cm9rZS1taXRlcmxpbWl0OjIiPjxwYXRoIGQ9Im0xNDYgMzEgNzIgNTVWMzFoLTcyWiIgc3R5bGU9ImZpbGw6I2Y2YTgwNjtmaWxsLXJ1bGU6bm9uemVybyIvPjxwYXRoIGQ9Im0xNjkgODYtMjMtNTUgNzIgNTVoLTQ5WiIgc3R5bGU9ImZpbGw6I2VmN2EwMDtmaWxsLXJ1bGU6bm9uemVybyIvPjxwYXRoIGQ9Ik0yNiAzMXY1NWg4MEw4MSAzMUgyNloiIHN0eWxlPSJmaWxsOiMwN2ExN2M7ZmlsbC1ydWxlOm5vbnplcm8iLz48cGF0aCBkPSJNMTA4IDkydjExMmwzMS00OC0zMS02NFoiIHN0eWxlPSJmaWxsOiNkZTAwNWQ7ZmlsbC1ydWxlOm5vbnplcm8iLz48cGF0aCBkPSJNMCAyNzR2LTUyaDk3bC0zMyA1MkgwWiIgc3R5bGU9ImZpbGw6I2Y2YTgwNjtmaWxsLXJ1bGU6bm9uemVybyIvPjxwYXRoIGQ9Im03NyAyNzQgNjctMTA3djEwN0g3N1oiIHN0eWxlPSJmaWxsOiNkZjI0MzM7ZmlsbC1ydWxlOm5vbnplcm8iLz48cGF0aCBkPSJNMTUyIDI3NGgyOWwtMjktNTN2NTNaIiBzdHlsZT0iZmlsbDojMzM0ODVkO2ZpbGwtcnVsZTpub256ZXJvIi8%2BPHBhdGggZD0iTTE5MSAyNzRoNzl2LTUySDE2N2wyNCA1MloiIHN0eWxlPSJmaWxsOiM0ZTI3NWE7ZmlsbC1ydWxlOm5vbnplcm8iLz48cGF0aCBkPSJNMjg4IDEwMGgtMTdWODVoLTEzdjE1aC0xN3YxM2gxN3YxNmgxM3YtMTZoMTd2LTEzWiIgc3R5bGU9ImZpbGw6I2M1MTgxZjtmaWxsLXJ1bGU6bm9uemVybyIvPjxwYXRoIGQ9Im0yNiA4NiA1Ni01NUgyNnY1NVoiIHN0eWxlPSJmaWxsOiMzMzQ4NWQ7ZmlsbC1ydWxlOm5vbnplcm8iLz48cGF0aCBkPSJNOTMgMzFoNDJsLTMwIDI5LTEyLTI5WiIgc3R5bGU9ImZpbGw6IzExYTdlMjtmaWxsLXJ1bGU6bm9uemVybyIvPjxwYXRoIGQ9Ik0xNTggMTc2Vjg2bC0zNCAxNCAzNCA3NloiIHN0eWxlPSJmaWxsOiMwMDU5OGU7ZmlsbC1ydWxlOm5vbnplcm8iLz48cGF0aCBkPSJtMTA2IDU5IDQxLTEtMTItMjgtMjkgMjlaIiBzdHlsZT0iZmlsbDojMDU3Y2I3O2ZpbGwtcnVsZTpub256ZXJvIi8%2BPHBhdGggZD0ibTEyNCAxMDAgMjItNDEgMTIgMjctMzQgMTRaIiBzdHlsZT0iZmlsbDojNGUyNzVhO2ZpbGwtcnVsZTpub256ZXJvIi8%2BPHBhdGggZD0ibTEwNiA2MCA0MS0xLTIzIDQxLTE4LTQwWiIgc3R5bGU9ImZpbGw6IzdiMTI4NTtmaWxsLXJ1bGU6bm9uemVybyIvPjxwYXRoIGQ9Im0xMDggMjA0IDMxLTQ4aC0zMXY0OFoiIHN0eWxlPSJmaWxsOiNiYTAwNzc7ZmlsbC1ydWxlOm5vbnplcm8iLz48cGF0aCBkPSJtNjUgMjc0IDMzLTUySDBsNjUgNTJaIiBzdHlsZT0iZmlsbDojZWY3YTAwO2ZpbGwtcnVsZTpub256ZXJvIi8%2BPHBhdGggZD0iTTc3IDI3NGg2N2wtNDAtNDUtMjcgNDVaIiBzdHlsZT0iZmlsbDojYTgxZTI0O2ZpbGwtcnVsZTpub256ZXJvIi8%2BPHBhdGggZD0iTTE2NyAyMjJoNThsLTM0IDUyLTI0LTUyWiIgc3R5bGU9ImZpbGw6IzExYTdlMjtmaWxsLXJ1bGU6bm9uemVybyIvPjxwYXRoIGQ9Im0yNzAgMjc0LTQ0LTUyLTM1IDUyaDc5WiIgc3R5bGU9ImZpbGw6IzA1N2NiNztmaWxsLXJ1bGU6bm9uemVybyIvPjxwYXRoIGQ9Ik0yNzUgNTVoLTU3VjBoMjV2MzFoMzJ2MjRaIiBzdHlsZT0iZmlsbDojZGUwMDVkO2ZpbGwtcnVsZTpub256ZXJvIi8%2BPHBhdGggZD0iTTE4NSAzMWg1N3Y1NWgtMjVWNTVoLTMyVjMxWiIgc3R5bGU9ImZpbGw6I2M1MTgxZjtmaWxsLXJ1bGU6bm9uemVybyIvPjwvc3ZnPg%3D%3D&labelColor=fff)](https://ippclub.org)

[English](README.md) | 中文

----

&emsp;&emsp;欢迎来到 **Dora SSR 游戏示例** 仓库！该仓库展示了使用 **Dora SSR** 开源游戏引擎创建的各种游戏示例。每个示例展示了 Dora SSR 的特定功能和技术，帮助开发者学习并探索其能力。

## 关于 Dora SSR

&emsp;&emsp;Dora SSR 是一个多功能的游戏引擎，专为在多平台上快速开发游戏而设计。Dora SSR 内置了易用的开发工具链，支持 Lua 及多种 Lua 转译语言（如 Teal、Yuescript 和 TypeScript）脚本编写。该引擎支持在移动设备、开源掌机等平台上直接进行游戏开发，是追求易用性与高效性的创作者的理想选择。

&emsp;&emsp;有关 Dora SSR 的更多详情，请访问 [Dora SSR 仓库](https://github.com/ippclub/Dora-SSR)。

## 示例内容

&emsp;&emsp;该仓库中的每个示例都突出了 Dora SSR 的不同功能。包括：

1. **精灵动画** – 展示基础动画控制与精灵处理。
2. **物理引擎** – 演示基于物理的交互和碰撞处理。
3. **NPC 行为** – 展现 AI 与 NPC 行为脚本编写。
4. **自定义控制** – 提供移动和桌面设备玩家输入实现的示例。
5. **解谜机制** – 使用 Dora SSR 的物理和脚本系统探索解谜设计与逻辑。

&emsp;&emsp;每个示例都按文件夹组织，包含源码、资源等文件。

- [水果 2048](Fruit%202048/README.md)：采用程序化水果插画的竖屏友好解谜游戏，支持滑动与键盘操作、合成动画和最高分存档。
- [奇怪的贪吃蛇](Strange%20Snake/README.md)：霓虹风格的贪吃蛇与打砖块融合玩法，使用挡板反弹蛇头追逐单个随机食物，支持鼠标、键盘和触控。
- [云际巡航](Cloud%20Cruise/README.md)：拖动升降、松手定高的惯性飞行游戏，包含独立运动的管道、封顶难度梯度与横竖屏布局。
- [越维](Signal%20Run/README.md)：一支 56 秒的可玩短片，从 TIC-80 卡带出发，穿过二维海港，飞进三维海峡。
- [钢铁风暴 · 第八个信号](Steel%20Tempest/README.md) 是一款 3D 机甲动作游戏，七位驾驶员在七章战役中接力出击，穿插动态漫画与局内升级。

## 快速开始

&emsp;&emsp;运行这些示例的步骤如下：

1. 克隆仓库：

   ```bash
   git clone https://github.com/ippclub/Dora-Demo.git
   cd Dora-Demo
   ```

2. 打开您想要探索的特定示例文件夹。

3. 通过 Web IDE 将示例项目文件夹上传到 Dora SSR 引擎中运行。

## 前置需求

- **Dora SSR 引擎**：确保已安装 Dora SSR。安装和设置指南请参考 [Dora SSR 文档](https://dora-ssr.net/zh-Hans)。
- 掌握 **Lua** 或支持的转译语言（Teal、Yuescript、TypeScript），用于在 Dora SSR 中编写脚本。

## 贡献

&emsp;&emsp;欢迎贡献您的代码，帮助我们丰富和扩展这个示例合集！

## 许可证

&emsp;&emsp;本项目采用 MIT 许可证。有关更多信息，请参见 [LICENSE](LICENSE) 文件。
