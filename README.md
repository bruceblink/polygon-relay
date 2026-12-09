# 多边形接力（Polygon Relay）

“多边形接力”是使用 Godot 和 GDScript 重制的 2D 物理平台游戏。项目英文标识为 Polygon Relay。项目参考 Ross Landgreen 和 n-gon 贡献者的浏览器游戏，保留原版训练关的世界坐标和默认控制，并按阶段对照手感、画面和流程。本项目仅用于学习、技术研究和交流，继续采用 GPLv3，不作为闭源商业产品开发；对外分享时遵守适用许可证，保留来源与对应源码。

## 运行

用 Godot 4.7.2 打开根目录的 `project.godot`，按 F5 启动项目。在标题页点击 **training**，可以从十五个训练关中选择一关。选关列表会随窗口大小调整列数，超出可见范围时显示滚动条和提示。按 Enter 可从 Walk 开始。

点击 **start** 或中央封面可以进入正式首关 `initial`。往右走到竖井下方，使用力场拾取开局补给。武器球会打开两张选枪卡，研究球提供重抽次数。当前可玩路线暂时仅使用已接入的 11 张常规关和 4 张专用关，缺失目的地不进入实际路线。终局清除现有首领并完成出口充能后结算。这些是阶段性可玩保障，不是原版最终行为。随原版地图和终局机制逐项完成并通过验收，继续恢复原版路线、分支及胜利逻辑。完整实机通关仍须验证。

游戏默认以 1920 × 1080（1080p）窗口启动。独立窗口验收使用 `godot --path . --windowed`。

## 开发进度与 TODO

**当前阶段：第一阶段 · 原版对齐（继续开发）。** 以 n-gon 固定基准为对照，继续完善关卡、敌种、武器、力场、科技、剧情与交互。此前的阶段性收尾功能和 55 项回归成果继续保留；不将可玩性验收等同于原版一致性验收。后续执行以 [02 后续开发计划](docs/02-follow-up-development-plan.md) 与本清单为准，[03 阶段性可玩版本记录](docs/03-research-closeout.md) 仅保留历史验收证据。

- [x] 收尾路线仅使用已注册地图；512 个固定种子与路线生命周期通过 [PR #35 CI](https://github.com/bruceblink/polygon-relay/actions/runs/48272745917)。
- [x] 终局首领门禁、单次胜利结算及返回标题通过同一 CI。
- [x] 收尾功能 PR #35 的 55 项回归全部通过并已合并（主线提交 [bd681c7189ec3161f185ffd62abd5ccc0c2f2b6c](https://github.com/bruceblink/polygon-relay/commit/bd681c7189ec3161f185ffd62abd5ccc0c2f2b6c)）。
- [x] 三平台导出、对应源码包与 SHA256 校验全部通过 [PR #36 Release build](https://github.com/bruceblink/polygon-relay/actions/runs/48273260086)，构建包已生成并保存在私有 CI Artifact；同一 PR 的 55 项回归通过并已合并。
- [ ] 完整正常输入实机通关（不能以直接切关的生命周期测试替代）。
- [ ] 研究版来源与第三方许可证核查、归档完成。
- [ ] 逐项补齐缺失地图与原版后段分支；随着地图注册更新可用地图池，并在全部目的地可用后恢复原版种子路线和分支抽样行为，验证原版对照样本。
- [ ] 对照原版终局首领、胜利条件、结算、低击杀路线及剧情；将阶段性结算替换为经验证的原版行为。

以下为持续维护的原版对齐开发进度；已完成项保留，未完成项继续推进。

- 最近一次游戏基线核对：2026 年 12 月 8 日，游戏提交 [9548a10](https://github.com/bruceblink/polygon-relay/commit/9548a101650115bbc9afdbf89d14b35c3082fe82)，进度记录提交 [9dffad23](https://github.com/bruceblink/polygon-relay/commit/9dffad23bd616bc72d3910fd962f98e5acc64c0e)。
- 训练关：15/15 已接入。
- 正式地图：15/29 已接入（常规关 11/22，专用关 4/7；专用关中含 0/3 后段分支）。
- 正式武器：6/12 已进入选枪池。
- 正式敌人：7 类普通敌人和 4 类首领已接入现有战斗系统，仍有原版差异。
- 历史回归：游戏提交 `9548a10` 在 Godot 4.7.2 下通过导入、无界面启动和 41 个固定 60 步每秒的回归脚本。此记录不代表本次重新运行或所有功能均达到原版一致性。
- 当前差异：三个原版后段分支关尚未实现；阶段性可玩路线临时替换缺失目的地，后续按原计划补齐并恢复原版分支。
- 最新 GitHub CI 回归：[CI #48086122780](https://github.com/bruceblink/polygon-relay/actions/runs/48086122780) 对 [PR #1](https://github.com/bruceblink/polygon-relay/pull/1) 执行 42 项测试，全部通过；首关纯输入通关已验收并合并。
- 最新关卡专项：Aerie 入口布局及 Pavilion 输送带已验收合并，42 项回归通过（[CI #48091946816](https://github.com/bruceblink/polygon-relay/actions/runs/48091946816)）。
- Pavilion 消失平台已验收合并；[主线 CI #48094151147](https://github.com/bruceblink/polygon-relay/actions/runs/48094151147) 通过全部 43 项回归。
- Pavilion 正式战斗和方块清理已通过 [CI #48195744570](https://github.com/bruceblink/polygon-relay/actions/runs/48195744570) 的全部 43 项回归，并合并。
- Sewers 地形及固定轴旋转机关已通过 [CI #48196532612](https://github.com/bruceblink/polygon-relay/actions/runs/48196532612) 的全部 44 项回归并合并。
- Sewers 污水独立机制已验收合并；[CI #48239804003](https://github.com/bruceblink/polygon-relay/actions/runs/48239804003) 45 项回归通过。
- Sewers 正式关已接入，正向和镜像的管道通行、污水、机关生命周期及换关通过 [CI #48240472716](https://github.com/bruceblink/polygon-relay/actions/runs/48240472716) 的全部 46 项回归。
- Labs 程序化布局和入口激光专项已通过 [CI #48241802067](https://github.com/bruceblink/polygon-relay/actions/runs/48241802067) 的全部 47 项回归并合并；尚未注册正式路线。
- Labs 物理旋转开关及激光联动已通过 [CI #48243943512](https://github.com/bruceblink/polygon-relay/actions/runs/48243943512) 的全部 48 项回归并合并。
- Labs 出口房间两类模板及三种实际旋转布局已通过 [CI #48244561841](https://github.com/bruceblink/polygon-relay/actions/runs/48244561841) 的全部 49 项回归并合并。
- Labs 三类空房间模板及专用机关已通过 [CI #48247834033](https://github.com/bruceblink/polygon-relay/actions/runs/48247834033) 的全部 50 项回归并合并。
- Labs 奖励房间两种布局、科技球悬浮、能量场和单次移除事件已通过 [CI #48248541619](https://github.com/bruceblink/polygon-relay/actions/runs/48248541619) 的全部 51 项回归并合并；真实科技选择和延迟敌群分发仍待验收。
- Labs 四类双层机关房的五种布局、动态碰撞、一次性触发及输送带已通过 [CI #48263628745](https://github.com/bruceblink/polygon-relay/actions/runs/48263628745) 的全部 52 项回归并合并。
- Labs 两组水平传送门专项已通过 [CI #48264462845](https://github.com/bruceblink/polygon-relay/actions/runs/48264462845) 的全部 53 项回归并合并。
- Labs 延迟遭遇分发专项已通过 [CI #48265519041](https://github.com/bruceblink/polygon-relay/actions/runs/48265519041) 的全部 54 项回归并合并。
- 当前优先项：继续完成 Labs 特殊跳跃敌种、跳跃弹体与 hopMotherBoss 的行为和战斗验收，再完成 Labs 正式路线生命周期接入及其他原版地图。

### 清单维护规则

1. 本清单用于显示主线开发进度。详细实现范围、固定种子、验收条件、原版差异和证据以[后续开发计划](docs/02-follow-up-development-plan.md)及[重制历史记录](docs/01-godot-reimplementation.md)为准。
2. 每次开始开发前读取最新 README 和详细计划，选择尚未完成的最小独立功能。对一个功能的实现、专项测试和必要的全量回归取得实际通过证据后，在同一功能提交或 PR 内将对应 `[ ]` 改为 `[x]`，同步计数、当前优先项和计划验收记录；不得把未合并草稿或未运行测试记为主线已完成。
3. 已勾选项只表示其文字明确限定的范围已有主线实现与验收记录。例如“地图接入”不等于“单关完整通关”，“默认力场基本交互”不等于所有力场及科技均完成。新增功能须有独立检查项；较大功能先按可独立验收的单位拆分。缺失、失败、回退或未核验的项目保留或恢复为未勾选，并记录原因。
4. 正式地图计数仅统计地图接入项；完整通关单独追踪。普通敌种、首领和武器的接入清单以固定原版基准及实际正式分发器为依据。新增或发现遗漏的类型时逐项补充。
5. 所有适用项验收完成且差异获得确认后，才勾选第一阶段冻结。第二阶段不得提前标记为进行中。

### 基础操作、训练与共用机制

- [x] 标题页启动、正式入口与训练选关。
- [x] 移动、跳跃、下蹲和落坑恢复的基本操作。
- [x] 基础力场：拾取、搬运、蓄力投掷、偏转和治疗。
- [x] 基础战斗：选枪、弹药、研究点重抽、基础伤害与敌人清理。
- [x] 暂停、恢复、全屏切换和返回标题的基础入口。
- [x] 十五个训练关的连续路线接入；Stack 出口返回标题。

#### 训练关接入（15/15）

- [x] `Walk`
- [x] `Crouch`
- [x] `Jump`
- [x] `Hold`
- [x] `Throw`
- [x] `ThrowAt`
- [x] `Deflect`
- [x] `Heal`
- [x] `Fire`
- [x] `NailGun`
- [x] `ShotGun`
- [x] `SuperBall`
- [x] `MatterWave`
- [x] `Missile`
- [x] `Stack`

### 批次 A · 正式路线与关卡

- [x] 固定种子路线生成、难度设置、开局补给和正式换关机制。
- [x] 缺失地图提示，保留当前关和路线位置。
- [x] 首关 `initial` 出生点至出口的纯玩家输入回归，实际运行并通过（[PR #1](https://github.com/bruceblink/polygon-relay/pull/1)，[CI #48086122780](https://github.com/bruceblink/polygon-relay/actions/runs/48086122780)）。
- [x] Aerie：反向入口、入口踏板、中塔横梁、概率方块与镜像布局专项回归（[PR #6](https://github.com/bruceblink/polygon-relay/pull/6)，[CI](https://github.com/bruceblink/polygon-relay/actions/runs/48089430626)）。
- [ ] Aerie：完整塔楼行走、碰撞及镜头原版对照。
- [x] Pavilion：原版固定输送带，正向及镜像角色和刚体运送专项回归（[PR #7](https://github.com/bruceblink/polygon-relay/pull/7)，[CI](https://github.com/bruceblink/polygon-relay/actions/runs/48091946816)）。
- [x] Pavilion：16 个消失平台的碰撞、接触收缩、消失、延迟恢复及重叠方块清理（[PR #9](https://github.com/bruceblink/polygon-relay/pull/9)，[CI](https://github.com/bruceblink/polygon-relay/actions/runs/48093282980)）。
- [x] Pavilion：正式地图战斗专项回归（[PR #11](https://github.com/bruceblink/polygon-relay/pull/11)，[CI](https://github.com/bruceblink/polygon-relay/actions/runs/48195744570)）。
- [x] Pavilion：正式关方块清理边界，保留合法方块和敌人残骸，回收落出世界的方块（同 PR）。
- [x] Sewers：原版地形、下降管静态碰撞和六个固定轴旋转机关专项（[PR #13](https://github.com/bruceblink/polygon-relay/pull/13)，[CI](https://github.com/bruceblink/polygon-relay/actions/runs/48196532612)）。
- [x] Sewers：从固定管道入口观察点使用实际方向输入下降，通过真实旋转体碰撞（[PR #17](https://github.com/bruceblink/polygon-relay/pull/17)，[CI](https://github.com/bruceblink/polygon-relay/actions/runs/48240472716)）。
- [x] Sewers：污水升降按钮、伤害区域及浮力专项（[PR #15](https://github.com/bruceblink/polygon-relay/pull/15)，[CI](https://github.com/bruceblink/polygon-relay/actions/runs/48239804003)）。
- [x] Sewers：正式路线内旋转机关、玩家接触载荷传递、暂停恢复及换关销毁专项（同 PR）。
- [x] Labs：三列双层程序化拓扑、48 种合法布局及 96 种入口组合的地形与门板数据专项（[PR #19](https://github.com/bruceblink/polygon-relay/pull/19)，[CI](https://github.com/bruceblink/polygon-relay/actions/runs/48241802067)）。
- [x] Labs：入口四束交替激光、真实物理遮挡、伤害及免伤专项（同 PR；开关状态由测试输入）。
- [x] Labs：入口物理旋转开关及激光联动（[PR #21](https://github.com/bruceblink/polygon-relay/pull/21)，[CI](https://github.com/bruceblink/polygon-relay/actions/runs/48243943512)）。
- [x] Labs：出口房间两类模板、三个实际布局及旋转机关变体（[PR #23](https://github.com/bruceblink/polygon-relay/pull/23)，[CI](https://github.com/bruceblink/polygon-relay/actions/runs/48244561841)；延迟敌人生成另验收）。
- [x] Labs：脉冲炮、六发临时方块炮及实体弹匣炮三类空房间模板、六种局部布局与机关专项（[PR #25](https://github.com/bruceblink/polygon-relay/pull/25)，[CI](https://github.com/bruceblink/polygon-relay/actions/runs/48247834033)）。
- [x] Labs：上层和下层奖励房间、悬浮科技球、能量场及奖励实体移除后的单次事件（[PR #27](https://github.com/bruceblink/polygon-relay/pull/27)，[CI](https://github.com/bruceblink/polygon-relay/actions/runs/48248541619)）。
- [ ] Labs：科技球真实拾取及选择界面（批次 D），奖励移除后的实际敌群分发。
- [x] Labs：四类双层机关房、五种布局、一次性压力按钮、动态碰撞、输送带及补给专项（[PR #29](https://github.com/bruceblink/polygon-relay/pull/29)，[CI](https://github.com/bruceblink/polygon-relay/actions/runs/48263628745)）。
- [x] Labs：输送带机关房两组水平传送门、玩家及普通方块传送、手持排除、实体弹体扫掠及出口锁存专项（[PR #31](https://github.com/bruceblink/polygon-relay/pull/31)，[CI](https://github.com/bruceblink/polygon-relay/actions/runs/48264462845)）。
- [x] Labs：初始大怪、普通敌群预算、出口区域、双层机关和奖励移除的一次性延迟遭遇分发（[PR #33](https://github.com/bruceblink/polygon-relay/pull/33)，[CI](https://github.com/bruceblink/polygon-relay/actions/runs/48265519041)；已实现敌种实际生成，缺失敌种明确记录）。
- [ ] Labs：特殊跳跃敌种、跳跃弹体及 hopMotherBoss 的实际行为和战斗验收。
- [ ] Labs：完整房间组合与正式路线生命周期接入。
- [ ] Warehouse：绳索与配重变体。
- [ ] Highrise：原版开关控制电梯。
- [ ] Rooftops：原版反向入口与碎屑抽样对照。

#### 常规关（11/22 已接入）

以下父项追踪地图接入及既有专项回归；子项追踪完整通关。由于现有专项包含关内固定测试点，缺乏可核验的完整通关记录时，子项不勾选。

- [x] `skyscrapers`：地图接入及已有专项回归。
  - [ ] 从出生点正常操作完整通关并进入下一关，核对适用的地图方向与跨关状态。
- [x] `corridor`：地图接入及已有专项回归。
  - [ ] 从出生点正常操作完整通关并进入下一关，核对适用的地图方向与跨关状态。
- [x] `satellite`：地图接入及已有专项回归。
  - [ ] 从出生点正常操作完整通关并进入下一关，核对适用的地图方向与跨关状态。
- [x] `office`：地图接入及已有专项回归。
  - [ ] 从出生点正常操作完整通关并进入下一关，核对适用的地图方向与跨关状态。
- [x] `warehouse`：地图接入及已有专项回归。
  - [ ] 从出生点正常操作完整通关并进入下一关，核对适用的地图方向与跨关状态。
- [x] `highrise`：地图接入及已有专项回归。
  - [ ] 从出生点正常操作完整通关并进入下一关，核对适用的地图方向与跨关状态。
- [x] `substructure`：地图接入及已有专项回归。
  - [ ] 从出生点正常操作完整通关并进入下一关，核对适用的地图方向与跨关状态。
- [x] `rooftops`：地图接入及已有专项回归。
  - [ ] 从出生点正常操作完整通关并进入下一关，核对适用的地图方向与跨关状态。
- [x] `aerie`：地图接入及已有专项回归。
  - [ ] 从出生点正常操作完整通关并进入下一关，核对适用的地图方向与跨关状态。
- [x] `pavilion`：地图接入、输送带、消失平台和战斗专项回归（完整通关待验收）。
  - [ ] 从出生点正常操作完整通关并进入下一关，核对适用的地图方向与跨关状态。
- [x] `sewers`：地图接入、污水、下降管和两种方向换关专项回归（完整通关待验收）。
  - [ ] 从出生点正常操作完整通关并进入下一关，核对适用的地图方向与跨关状态。
- [ ] `labs`：地图接入及已有专项回归。
  - [ ] 从出生点正常操作完整通关并进入下一关，核对适用的地图方向与跨关状态。
- [ ] `testChamber`：地图接入及已有专项回归。
  - [ ] 从出生点正常操作完整通关并进入下一关，核对适用的地图方向与跨关状态。
- [ ] `lock`：地图接入及已有专项回归。
  - [ ] 从出生点正常操作完整通关并进入下一关，核对适用的地图方向与跨关状态。
- [ ] `towers`：地图接入及已有专项回归。
  - [ ] 从出生点正常操作完整通关并进入下一关，核对适用的地图方向与跨关状态。
- [ ] `flocculation`：地图接入及已有专项回归。
  - [ ] 从出生点正常操作完整通关并进入下一关，核对适用的地图方向与跨关状态。
- [ ] `gravitron`：地图接入及已有专项回归。
  - [ ] 从出生点正常操作完整通关并进入下一关，核对适用的地图方向与跨关状态。
- [ ] `furnace`：地图接入及已有专项回归。
  - [ ] 从出生点正常操作完整通关并进入下一关，核对适用的地图方向与跨关状态。
- [ ] `superstructure`：地图接入及已有专项回归。
  - [ ] 从出生点正常操作完整通关并进入下一关，核对适用的地图方向与跨关状态。
- [ ] `HVAC`：地图接入及已有专项回归。
  - [ ] 从出生点正常操作完整通关并进入下一关，核对适用的地图方向与跨关状态。
- [ ] `chute`：地图接入及已有专项回归。
  - [ ] 从出生点正常操作完整通关并进入下一关，核对适用的地图方向与跨关状态。
- [ ] `refinery`：地图接入及已有专项回归。
  - [ ] 从出生点正常操作完整通关并进入下一关，核对适用的地图方向与跨关状态。

#### 专用关（4/7 已接入，含后段分支）

- [x] `initial`：地图接入及已有专项回归。
  - [x] 从出生点正常操作完整通关并进入下一关（固定种子 59，无武器路径；验证生命与路线延续，其他跨关状态由既有专项覆盖）。
- [x] `reactor`：地图接入及已有专项回归（原创布局，原版差异待对照）。
  - [ ] 从出生点正常操作完整通关并进入下一关，核对适用的地图方向与跨关状态。
- [x] `subway`：地图接入及已有专项回归（原创布局，原版差异待对照）。
  - [ ] 从出生点正常操作完整通关并进入下一关，核对适用的地图方向与跨关状态。
- [x] `final`：地图接入及已有专项回归（终局胜利逻辑待批次 B）。
  - [ ] 从出生点正常操作完整通关并完成结算，核对适用的地图方向与跨关状态。
- [ ] `interferometer`：地图接入及已有专项回归。
  - [ ] 从出生点正常操作完整通关并进入下一关，核对适用的地图方向与跨关状态。
- [ ] `factory`：地图接入及已有专项回归。
  - [ ] 从出生点正常操作完整通关并进入下一关，核对适用的地图方向与跨关状态。
- [ ] `reservoir`：地图接入及已有专项回归。
  - [ ] 从出生点正常操作完整通关并进入下一关，核对适用的地图方向与跨关状态。

#### 正式路线验收

- [ ] 固定路线从 `initial` 经常规关、`reactor`、`interferometer`、`subway` 到达 `final`。
- [ ] 固定路线从 `initial` 经常规关、`reactor`、`factory`、`subway` 到达 `final`。
- [ ] 固定路线从 `initial` 经常规关、`reactor`、`reservoir`、`subway` 到达 `final`。
- [ ] 所有关卡适用的镜像、反向入口、失败重试、跨关状态及完整通关证据齐备。

### 批次 B · 终局、剧情与正式存档

- [x] 难度设置和教程尝试状态的保存与恢复。
- [x] 现有终局地图、现用首领候选和出口数据的专项测试。
- [ ] 原版专用终局首领。
- [ ] 终局胜利条件、清场、掉落和胜利反馈。
- [ ] 常规结算、最高已通关难度、返回标题和仅结算一次。
- [ ] 原版低击杀胜利路径。
- [ ] 剧情出口和剧情分支。
- [ ] 正式关卡起点的检查点存档。
- [ ] 重启后的继续游戏入口与完整路线状态恢复。
- [ ] 存档导入、导出及失败重试。
- [ ] 无效存档、缺失地图、保存失败和恢复行为。
- [ ] 终局胜利后按原版规则清除续关记录。
- [ ] 从正式开局至常规胜利、结算和返回标题的整轮验收。
- [ ] 从取得剧情科技到进入剧情关的整轮验收（依赖批次 D）。

### 批次 C · 正式敌种和首领

- [x] 正式敌种与首领的分层抽样、已有类型生成及基础难度参数。
- [x] Shooter 和 Hopper 的单体护盾基本行为。
- [ ] 敌方手榴弹与默认力场交互（Grenadier 的前置功能）。
- [ ] 额外敌群、越级敌人和关卡约束的原版规则。
- [ ] 普通敌人掉落、低难度首领奖励及清理完整对照。
- [ ] 全部原版正式敌种、首领候选及特殊关卡生成规则的逐项对照。

#### 普通敌人（7 类已接入）

下列类型来自当前正式敌人候选池。勾选表示已有该类型的实际实现和相应验收记录，不表示原版逐步轨迹及所有科技交互已完成。

##### Tier 0

- [x] `starter`

##### Tier 1

- [ ] `slasher`
- [x] `hopper`
- [ ] `flutter`
- [x] `shooter`
- [ ] `grower`
- [ ] `grenadier`
- [ ] `laser`
- [ ] `beamer`
- [ ] `launcher`
- [x] `exploder`
- [ ] `pitcher`

##### Tier 2

- [ ] `slasher2`
- [ ] `hopperBaby`
- [ ] `stabber`
- [x] `springer`
- [ ] `striker`
- [ ] `dodger`
- [x] `spinner`
- [ ] `sucker`
- [ ] `pulsar`
- [ ] `focuser`
- [x] `spawner`

##### Tier 3

- [ ] `slasher3`
- [ ] `hopMother`
- [ ] `stinger`
- [ ] `sniper`
- [ ] `sneaker`
- [ ] `slicer`
- [ ] `ghoster`
- [ ] `laserLayer`
- [ ] `launcherOne`
- [ ] `freezer`
- [ ] `pitcher3`

##### Tier 4

- [ ] `slasher4`
- [ ] `hopsploder`
- [ ] `stingWinger`
- [ ] `sneakyStriker`
- [ ] `bigSucker`
- [ ] `quadLaser`
- [ ] `launchPusher`
- [ ] `slasher5`
- [ ] `mortar`
- [ ] `pitcher4`

#### 首领（4 类已接入）

下列类型来自当前正式首领候选池，另列已接入的特殊关卡首领 Laser Boss。终局专用首领在批次 B 追踪。

##### Tier 1

- [ ] `snakeBoss`
- [ ] `dragonFlyBoss`
- [ ] `slashBoss`
- [x] `revolutionBoss`
- [ ] `streamBoss`
- [ ] `launcherBoss`
- [ ] `grenadierBoss`
- [x] `shooterBoss`
- [ ] `orbitalBoss`
- [ ] `spiderBoss`
- [x] `shieldingBoss`
- [ ] `hydraBoss`
- [ ] `centipedeBoss`
- [ ] `roundwormBoss`
- [ ] `tubeWormBoss`
- [ ] `jellyBoss`
- [ ] `stentorBoss`

##### Tier 2

- [ ] `powerUpBossBaby`
- [ ] `sneakBoss`
- [ ] `blockBoss`
- [ ] `laserTargetingBoss`
- [ ] `blinkBoss`
- [ ] `pulsarBoss`
- [ ] `spawnerBossCulture`
- [ ] `growBossCulture`
- [ ] `spiderBoss2`
- [ ] `tendrilBoss`
- [ ] `hydraBoss2`
- [ ] `caterpillarBoss`
- [ ] `mayflyBoss`
- [ ] `jellyBoss2`
- [ ] `floodFillBoss`

##### Tier 3

- [ ] `powerUpBoss`
- [ ] `laserLayerBoss`
- [ ] `historyBoss`
- [ ] `beetleBoss`
- [ ] `snakeSpitBoss`
- [ ] `mantisBoss`
- [ ] `laserBombingBoss`
- [ ] `cellBossCulture`
- [ ] `bomberBoss`
- [ ] `timeSkipBoss`
- [ ] `conductorBoss`
- [ ] `spiderBoss3`
- [ ] `tendrilBoss3`
- [ ] `larvaBoss`
- [ ] `stentorBoss3`

##### Tier 4

- [ ] `stagBeetleBoss`
- [ ] `kingSnakeBoss`
- [ ] `iceBlockBoss`
- [ ] `fabricatorBoss`
- [ ] `pentaLaserBoss`
- [ ] `defendingBoss`
- [ ] `quasarBoss`
- [ ] `spiderBoss4`
- [ ] `roundwormBoss4`
- [ ] `jellyBoss4`

##### 特殊关卡首领

- [x] `laserBoss`

### 批次 D · 武器、力场、科技和掉落

#### 武器接入（6/12）

每项追踪武器进入正式选枪池及基础行为回归。武器科技、原版冷却、后坐力、弹体碰撞和伤害对照另行验收。

- [x] `nail gun`
- [x] `shotgun`
- [x] `super balls`
- [x] `wave`
- [x] `missiles`
- [x] `grenades`
- [ ] `spores`
- [ ] `drones`
- [ ] `foam`
- [ ] `harpoon`
- [ ] `mine`
- [ ] `laser`

#### 力场接入

- [x] `field emitter`
- [ ] `standing wave`
- [ ] `perfect diamagnetism`
- [ ] `negative mass`
- [ ] `molecular assembler`
- [ ] `plasma torch`
- [ ] `time dilation`
- [ ] `metamaterial cloaking`
- [ ] `pilot wave`
- [ ] `wormhole`
- [ ] `grappling hook`
- [ ] `portal`

#### 获取、科技和掉落

- [x] 开局武器球选枪、研究点重抽和基础取消规则。
- [x] 基础治疗、弹药、研究球拾取。
- [ ] 力场装备选择、抽样、取消及跨关恢复。
- [ ] 全部武器的弹药、冷却、后坐力、弹体、伤害和反馈对照。
- [ ] 全部力场的拾取、消耗、偏转和弹体交互对照。
- [ ] 按固定原版科技清单拆分并逐项实现；核验科技选择、前置条件与互斥项。
- [ ] 科技叠加、撤销和对应武器或力场效果。
- [ ] 普通敌人和首领奖励的全部获取及效果规则。
- [ ] 正式空仓恢复及选枪、力场、科技、补给的跨关延续。
- [ ] 正式存档重载后的力场、科技和掉落效果恢复。

### 批次 E · 游戏入口、社区与编辑工具

- [ ] 标题页原版互动和彩蛋。
- [ ] 完整设置界面。
- [ ] 自定义按键与设置迁移。
- [ ] 实验模式进入、运行、退出和返回标题。
- [ ] 社区地图菜单、选关及随机选择。
- [ ] 社区地图 47 张逐项接入与验收（实现前补充独立地图项）。
- [ ] 14 张正式路线社区地图的注册、抽样及连续路线回归。
- [ ] 社区地图导入与导出。
- [ ] 关卡编辑器编辑。
- [ ] 关卡编辑器保存。
- [ ] 关卡编辑器导入与导出。
- [ ] 关卡编辑器试跑。
- [ ] 自动驾驶移动。
- [ ] 自动驾驶战斗。
- [ ] 自动驾驶选项选择。
- [ ] 自动驾驶完整通关。

### 批次 F · 原版对照、实机验收和基准冻结

- [x] GitHub Actions 固定版本导入、启动及全量回归通过（[CI #48084669308](https://github.com/bruceblink/polygon-relay/actions/runs/48084669308)：41 项通过，0 项失败）。
- [x] GitHub Actions Windows、Linux、macOS Release 构建及产物检查通过（[Build #48084669278](https://github.com/bruceblink/polygon-relay/actions/runs/48084669278)：三平台导出、Linux 启动及归档校验通过；实机验收另列）。

- [x] 历史基线 `9548a10` 的 Godot 4.7.2 导入、启动和 41 项无界面回归记录。
- [ ] 原版跳跃、起停、近台阶空中控制与碰撞逐步对照。
- [ ] 镜头与关卡切换轨迹对照。
- [ ] 出口充能时序、镜面及波纹反馈对照。
- [ ] 教程画面、提示、角色动作及关卡装饰对照。
- [ ] 暂停界面与反馈对照。
- [ ] 音频及外部音乐入口对照。
- [ ] `reactor` 原创布局与原版规则差异确认。
- [ ] `subway` 原创布局与原版规则差异确认。
- [ ] `final` 原创布局与原版规则差异确认。
- [ ] 当前版本 Windows 1920 × 1080 实际窗口启动、按键和暂停验收。
- [ ] 当前版本 Windows 训练流程和完整正式通关验收。
- [ ] 当前版本 Windows 失败重试、重启及继续游戏验收。
- [ ] 当前版本 macOS arm64 启动、资源包和导出验收。
- [ ] 全部适用项差异修复、复测或经用户确认保留。
- [ ] 记录双方提交、Godot 版本、构建校验和与完整测试结果。
- [ ] 冻结第一阶段 1∶1 复刻基准。

### 第二阶段 · 个人创意与游戏优化（未启动）

- [ ] 第一阶段验收完成并冻结复刻基准后，制定并执行第二阶段独立功能计划。


## 项目结构

- `game/main.tscn` 和 `game/main.gd` 是游戏入口。
- `game/campaign/` 存放正式路线、难度和敌人抽样规则。
- `game/levels/` 存放正式关和训练关，以及共用的场景组装、机关和关内物体。
- `game/player/` 存放角色控制和力场。`game/combat/` 存放武器、敌人、首领和弹体。
- `game/ui/` 存放标题、菜单、画面绘制脚本及界面资源。
- `tests/` 下的 `campaign/`、`combat/`、`training/` 和 `ui/` 按功能存放测试脚本。

## GitHub Actions

- [Godot CI](.github/workflows/ci.yml)：仅修改 `README.md`、`docs/**` 或 `LICENSE` 的 PR 与主线推送不触发游戏 CI 或 Release 构建；包含游戏代码、测试、构建配置或其他非文档变更的 PR 按工作流条件执行。固定 Godot 4.7.2，执行导入、无界面启动和全部 `tests/*/*.gd` 回归。任何非零退出、超时或脚本/引擎错误均使检查失败；逐项日志和结果可从 Actions 下载。
- [Release build](.github/workflows/release.yml)：导出配置或构建脚本发生变化时在 PR 中验证构建；手动运行仅生成构建产物。推送主线上已有提交的版本标签（例如 `v0.1.0`）时，先完整复跑 CI，成功后构建 Linux x86_64、Windows x86_64 和 macOS Universal（Intel/Apple Silicon）安装包压缩文件，并发布带 SHA-256 校验和的 GitHub Release。已有 Release 不覆盖。
- 引擎及匹配的导出模板从官方固定版本下载，使用 SHA-256 校验并缓存下载包。第三方 Actions 固定至具体提交。
- Linux 导出产物执行无界面启动；Windows 和 macOS 仅执行交叉导出及归档结构检查，不能替代实际平台窗口验收。macOS 使用 ad-hoc 签名，尚未配置 Developer ID 或公证；Windows 尚未配置代码签名。
- 当前未创建正式发布标签。首次 CI 与三平台构建已通过，详见批次 F 的验收链接；未运行的检查不得记为通过。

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
