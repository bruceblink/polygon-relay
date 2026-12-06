# 多边形接力（Polygon Relay）

“多边形接力”是使用 Godot 和 GDScript 重制的 2D 物理平台游戏。项目英文标识为 Polygon Relay。项目参考 Ross Landgreen 和 n-gon 贡献者的浏览器游戏，保留原版训练关的世界坐标和默认控制，并按阶段对照手感、画面和流程。

## 运行

用 Godot 4.7.2 打开根目录的 `project.godot`，按 F5 启动项目。在标题页点击 **training**，可以从十五个训练关中选择一关。选关列表会随窗口大小调整列数，超出可见范围时显示滚动条和提示。按 Enter 可从 Walk 开始。

点击 **start** 或中央封面可以进入正式首关 `initial`。往右走到竖井下方，使用力场拾取开局补给。武器球会打开两张选枪卡，研究球提供重抽次数。正式路线已接入原创的 `reactor`、`subway` 和 `final`，其他随机地图仍在开发。

游戏默认以 1920 × 1080（1080p）窗口启动。独立窗口验收使用 `godot --path . --windowed`。

## 项目结构

- `game/main.tscn` 和 `game/main.gd` 是游戏入口。
- `game/campaign/` 存放正式路线、难度和敌人抽样规则。
- `game/levels/` 存放正式关和训练关，以及共用的场景组装、机关和关内物体。
- `game/player/` 存放角色控制和力场。`game/combat/` 存放武器、敌人、首领和弹体。
- `game/ui/` 存放标题、菜单、画面绘制脚本及界面资源。
- `tests/` 下的 `campaign/`、`combat/`、`training/` 和 `ui/` 按功能存放测试脚本。

## 本地构建

使用 `/Applications/Godot.app` 中的 Godot 4.7.2。先导入项目并检查脚本，再运行完整回归。

```bash
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --editor --import
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --quit-after 3
for test in tests/*/*.gd; do
  /Applications/Godot.app/Contents/MacOS/Godot --headless --path . --fixed-fps 60 --script "res://${test#./}"
done
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --export-pack "macOS Pack" build/PolygonRelay.pck
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --export-debug "macOS Debug" build/PolygonRelay.app
/Applications/Godot.app/Contents/MacOS/Godot --headless --main-pack build/PolygonRelay.pck --quit-after 3
```

Godot 4.7.2 标准导出模板已安装到 `~/Library/Application Support/Godot/export_templates/4.7.2.stable/`。模板包含 macOS、Windows、Linux、Web、Android 和 iOS。项目已启用 `rendering/textures/vram_compression/import_etc2_astc=true`，因此 macOS Universal 导出可以通过纹理格式检查。

当前可运行产物包括资源包 `build/PolygonRelay.pck` 和 macOS Universal Debug 应用 `build/PolygonRelay.app`。应用主程序同时包含 arm64 和 x86_64 架构。应用导出使用未签名的本地调试配置，分发前需要配置 Apple 签名和公证。

| 操作 | 默认按键 |
| --- | --- |
| 左右移动 | A / D 或左 / 右方向键 |
| 跳跃 | W 或上方向键 |
| 下蹲 | S 或下方向键 |
| 力场 | 空格或鼠标右键 |
| 开火 | 鼠标左键 |
| 暂停或继续 | P |
| 全屏切换 | O |
| 返回标题页 | Esc |

十五个训练关可连续游玩。Hold 教玩家用力场拾取和搬运方块，用方块压下按钮。Throw 教玩家用蓄力投掷和轨迹提示，将方块投到高台按钮。ThrowAt 需要用方块击败两只敌人后开门。Deflect 教玩家用力场挡住落弹并穿过通道。Heal 需要用力场吸取治疗球，生命值回满后开门。Fire 教玩家选择武器、开火并用敌人的残骸压下按钮。NailGun 从空钉枪开始，补弹后击败两只 Spinner 才能开门。ShotGun 使用霰弹枪清除三只 Hopper。SuperBall 使用可反弹的弹力球击败上层的 Spawner 和它们产生的小怪。MatterWave 使用能穿墙的自动波弧清除七只 Springer。Missile 需要将追踪导弹射入窄道，让 Springer 的残骸压下远处的按钮。Stack 教玩家用力场叠起方块，跳上高台并从出口返回标题。开发状态和后续计划见[重制历史记录（历史文档）](docs/01-godot-reimplementation.md)与[后续开发计划](docs/02-follow-up-development-plan.md)。

## 来源与许可证

本项目参考 [n-gon 固定基准](https://github.com/bruceblink/n-gon/tree/f6f42e8cb79e5b8c450b962c1ba990d5efba3f16)。训练地形、角色参数和鼠标示意图来自该版本。项目沿用 [GNU GPLv3](LICENSE)。
