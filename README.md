# Polygon Relay

使用 Godot 和 GDScript 重制的 2D 物理平台游戏。参考 Ross Landgreen 和 n-gon 贡献者的浏览器游戏。本项目保留原版训练关的世界坐标和默认控制，按阶段对照手感、画面和流程。

## 运行

用 Godot 4.7.2 打开根目录的 `project.godot`，按 F5 启动项目。在标题页点击 **training**，可以选择 **Walk**、**Crouch**、**Jump**、**Hold** 或 **Throw**。在标题页按 Enter 可从 Walk 开始。

调试默认以窗口模式启动。独立窗口验收使用 `godot --path . --windowed`。

| 操作 | 默认按键 |
| --- | --- |
| 左右移动 | A / D 或左 / 右方向键 |
| 跳跃 | W 或上方向键 |
| 下蹲 | S 或下方向键 |
| 力场 | 空格或鼠标右键 |
| 暂停或继续 | P |
| 全屏切换 | O |
| 返回标题页 | Esc |

前五个训练关可连续游玩。Hold 训练使用力场瞄准、拾取和搬运方块，松开短按的力场键可将方块放到红色按钮上。Throw 训练使用蓄力投掷和轨迹提示，将方块投到高台按钮。其余训练、正式开局和战斗见[重制计划](docs/01-godot-reimplementation.md)。

## 来源与许可证

本项目参考 [n-gon 固定基准](https://github.com/bruceblink/n-gon/tree/f6f42e8cb79e5b8c450b962c1ba990d5efba3f16)。训练地形、角色参数和鼠标示意图来自该版本。项目沿用 [GNU GPLv3](LICENSE)。
