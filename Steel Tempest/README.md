# 钢铁风暴 · 第八个信号 / Steel Tempest

![钢铁风暴](Image/banner.jpg)

七艘救生艇都报了平安，港口广播宣布全员撤离。多萝的耳机里却传来第八个信号。咚。咚咚。她请对方再敲一下。

[在线试玩](https://dora-ssr.net/zh-Hans/play/?game=steel-tempest) · [在 Studio 中改编](https://dora-ssr.net/zh-Hans/studio/?sample=steel-tempest)

用 Dora SSR 1.10.3 打开本目录的 `init.lua`，或在线试玩并点击画面获取焦点。游戏包含七章战役、一个尾声、七台可驾驶机甲和无尽生存模式。新存档默认为极限难度，初次游玩建议在机库按 H 切换到标准难度。

在机库按两次 Enter 进入第一章。按 S 跳过漫画，按 Enter 跳过出击演出。每波结束后用左右方向键选择升级，按 Enter 确认。按 C 可在机库试驾全部机甲，按 V 挑战无尽生存。

## Play

[Play online](https://dora-ssr.net/play/?game=steel-tempest) or open `init.lua` in Dora SSR 1.10.3. Seven lifeboats report in, but Dora hears an eighth signal. Switch mechs and choose upgrades between waves to keep the rescue going. The game text is in Chinese.

Click the game to focus it. Press H in the hangar to switch from Extreme to Standard. Press Enter twice to start the campaign, S to skip the comic and Enter to skip the launch. Use Left or Right and Enter to pick an upgrade between waves.

| 操作 / Action | 键盘 / Keyboard |
| --- | --- |
| 移动 / Move | WASD / Arrow keys |
| 连击、重击、无双 / Combo, heavy, special | Hold J, K, L |
| 冲刺 / Dash | Space |
| 切换机甲、援护 / Switch, assist | Q or E, F |
| 暂停、静音 / Pause, mute | P, M |

## 改编 / Remix

从 [STPilots.lua](STPilots.lua) 调整机甲的装甲、速度和冲刺冷却时间。[STPerks.lua](STPerks.lua) 定义局内升级，[STGame.lua](STGame.lua) 串联机库、漫画、战斗与结算。

Try changing a pilot's `hp`, `speed` or `dashCD` in [STPilots.lua](STPilots.lua). See [STPerks.lua](STPerks.lua) for upgrades and [STGame.lua](STGame.lua) for scene transitions.

[代码许可 / Code license](LICENSE.txt) · [素材说明 / Asset credits](ThirdPartyAssets.md)
