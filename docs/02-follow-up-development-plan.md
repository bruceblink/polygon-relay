# 02 后续开发计划

> **现行执行计划：继续原版对齐。** 2026 年 12 月 9 日明确本项目仅用于学习、研究与交流，维持 GPLv3。此前阶段性可玩版本记录不再约束复刻范围，参见 [03-research-closeout.md](03-research-closeout.md)。

## 当前版本

本文记录第一阶段余下的执行顺序和验收条件。2026 年 12 月 8 日的历史核对游戏提交为 `9548a10`；2026 年 12 月 9 日恢复持续原版对齐，阶段性可玩版本已通过 [55 项回归](https://github.com/bruceblink/polygon-relay/actions/runs/48273260008) 和 [三平台导出](https://github.com/bruceblink/polygon-relay/actions/runs/48273260086)。本次恢复计划的基准为 `b6528f56662f78cb768ae412b834d5e1e98aa094`。第一阶段仍在进行，完成原版对照和实机验收后才冻结复刻基准。 [第一阶段范围与历史验收记录](01-godot-reimplementation.md)

## 恢复开发顺序

1. 继续 Labs 特殊跳跃敌种、跳跃弹体及 hopMotherBoss 专项，再完成 Labs 房间组合、正式路线注册和换关生命周期。新注册地图须同步更新阶段性可用地图池及回归，不能仅完成关卡脚本而不接入正式路线。
2. 按批次 A 补齐常规关、三个原版后段分支及已有地图差异。现阶段的 `restrict_to_research_levels()` 是可玩性过渡保护，原版路线构造与历史测试仍保留；所有原版目的地具备加载与回归证据后，恢复原版默认路线及分支，不把临时替换当成最终一致性。
3. 按批次 B 对齐终局首领、胜利条件、剧情、存档与结算。保留防止越界、重复结算和状态泄漏的安全保障，阶段性首领锁与结算时序以原版验收结果为准进行修正。
4. 继续批次 C 至 F 的敌人、武器、力场、科技、工具、界面和完整实机对照。每个独立功能提交 PR，代码 CI 全部通过后合并并更新 README。

## 名称和范围

- **训练关**指 `walk` 至 `stack` 的十五个教学场景。训练关用于核验输入、力场、武器和基础战斗。
- **原版正式路线（对齐目标）**从 `initial` 开始，抽取九张常规关。在第六张常规关之后插入 `reactor`，在第九张之后抽取一张后段分支关，最后进入 `subway` 和 `final`。阶段性可玩路线对缺失目的地使用现有地图替换，属于待消除差异。
- **已接入地图**指主程序可以加载的地图。**单关完整通关**指从该关出生点开始，用正常操作到达出口并进入下一关。固定关内测试点可核验单项规则，验收记录应注明起点。
- **原版**指 n-gon 的固定提交 `f6f42e8`。Godot 版的 `reactor`、`subway` 和 `final` 采用原创布局。这三关的规则和地图差异须在冻结前核对并记录。

## 第一阶段进度

| 原计划 | 当前证据 | 待完成 |
| --- | --- | --- |
| 1.1–1.2 基础操作与力场 | 自动测试覆盖移动、蹲伏、跳跃、落坑恢复、搬运、投掷、偏转和治疗。历史记录含平地跳跃和起停距离的原版对照。 | 按批次 F 核对镜头、近台阶空中控制、出口镜面和暂停反馈。 |
| 1.3 训练与战斗 | 15 个训练关已接通，Stack 出口返回标题。正式选枪池有六种武器。已接入七类普通敌人和 Revolution、Shielding、Shooter、Laser 四类首领。 | 按批次 C 和 D 补齐敌种、首领、武器、力场、科技和掉落。 |
| 1.4 正式路线、结局和存档 | 已接入 15 张正式地图，包含 11/22 张常规关和 4/7 张专用关。开局补给、选枪、难度、种子和换关已有测试。当前可保存难度设置和教程尝试状态。 | 按批次 A 完成连续路线，按批次 B 完成终局胜利、剧情分支和正式进度存档。 |
| 1.5 其他入口和工具 | 标题页可进入正式开局和训练选关。 | 按批次 E 补齐设置、按键配置、实验模式、社区地图、关卡编辑器和自动驾驶。 |
| 1.6 验收与冻结 | 使用 Godot 4.7.2 导入并无界面启动 `9548a10`，41 个回归脚本以固定 60 步每秒全部通过。项目默认以 1920 × 1080 窗口启动。早期 macOS 调试构建的实际窗口已验证该分辨率和首关移动。 | 按批次 F 完成当前版本的原版逐步对照、Windows 实机通关和存档验收，再冻结复刻基准。 |

`initial` 从出生点到出口的正常按键路径已验收：[PR #1](https://github.com/bruceblink/polygon-relay/pull/1) 的 [GitHub CI #48086122780](https://github.com/bruceblink/polygon-relay/actions/runs/48086122780) 通过全部 42 项回归。专项使用固定种子 59，不传送玩家或补给，不直接调用换关；通过移动、跳跃、出口充能及 play 卡片进入 Skyscrapers，并验证路线和生命延续。其他跨关状态由既有专项覆盖。下一步补齐 Aerie 和 Pavilion 的剩余事项，随后处理 Sewers。批次 A 的其他关卡可以按关卡分配给不同子代理。主会话负责共用入口、回归和逐项提交推送。批次 B 完成后，补齐从正式开局到结算的整轮验收。

已建立 GitHub Actions 验收：代码变更运行 Godot 4.7.2 导入、启动和全量回归；纯 `README.md`、`docs/**`、`LICENSE` 文档变更不触发游戏 CI 或 Release 构建。三平台导出已通过 [Release build #48084669278](https://github.com/bruceblink/polygon-relay/actions/runs/48084669278)。实际平台窗口验收及原版对照仍按批次 F 执行。

## 后续批次

### 批次 A · 正式路线与关卡

常规关已接入 `skyscrapers`、`corridor`、`satellite`、`office`、`warehouse`、`highrise`、`substructure`、`rooftops`、`aerie`、`pavilion` 和 `sewers`。专用关已接入 `initial`、`reactor`、`subway`、`final`。此前路线抽到缺失地图时会显示 `Level unavailable`，保留当前关。当前三条原版后段分支仍缺失；阶段性可玩路线以已注册地图替换缺失目的地，可以在生命周期测试中到达 `subway` 与 `final`。完整正常输入通关与原版分支一致性仍待验收。 [路线生成](../game/campaign/run_route.gd) · [关卡入口](../game/main.gd)

#### 从哪里继续

2026 年 12 月 8 日：Aerie 入口布局修正（[PR #6](https://github.com/bruceblink/polygon-relay/pull/6)）与 Pavilion 固定输送带（[PR #7](https://github.com/bruceblink/polygon-relay/pull/7)）均已通过 GitHub CI 并合并。后者首轮失败是固定机关测试夹具与原版入口方块干涉；修复后 [CI #48091946816](https://github.com/bruceblink/polygon-relay/actions/runs/48091946816) 42 项全部通过。测试只验证局部机制，不替代真实出生点至出口完整通关。Aerie 的辅助踏板和中塔补偿横梁保留待批次 F 对照。Pavilion 的 16 个消失平台已在 [PR #9](https://github.com/bruceblink/polygon-relay/pull/9) 接入并合并：[CI #48093282980](https://github.com/bruceblink/polygon-relay/actions/runs/48093282980) 通过 43 项回归，合并后 [主线 CI #48094151147](https://github.com/bruceblink/polygon-relay/actions/runs/48094151147) 通过。专项验证真实碰撞触发、按宽度收缩、消失、120 步恢复、15 步占位重试、普通重叠方块清理和碰撞恢复；原版逐步轨迹及完整关卡通关仍待核对。2026 年 12 月 9 日，Pavilion 战斗及方块清理在 [PR #11](https://github.com/bruceblink/polygon-relay/pull/11) 合并，[CI #48195744570](https://github.com/bruceblink/polygon-relay/actions/runs/48195744570) 43 项通过。分别核对种子 60、113 的正式遭遇，并在真实关内固定观察点通过生产分发器生成 Starter，验证真实射击、弹药消耗、死亡残骸、合法方块清理边界与跨关携带形状和质量。固定敌种夹具不替代随机敌人 AI、首领击杀、出生点完整通关或原版对照。Sewers 独立机关可先开发；Aerie、Pavilion 完整通关仍未完成。


下表的种子已用路线生成器核对首个候选关、镜像和下一关，核对时固定 `branch_roll` 为 `0.12`。复测 Aerie 时还要记录独立抽取的正向或反向入口。

Aerie 和 Pavilion 的原始草稿保存在本地 Git stash `844870b`。未验证的 Pavilion 当前目录迁移草稿保存在 `9071583`。隔离副本已复现表中的失败点。恢复时将地图迁入 `game/levels/campaign/`，将专项测试迁入 `tests/campaign/`，并更新 `game/main.gd` 的关卡注册和草稿的资源引用。

| 顺序 | 地图 | 可复用的路线与当前状态 | 下次验收 |
| --- | --- | --- | --- |
| 1 | `aerie` | 已迁入 `game/levels/campaign/aerie.gd` 并注册到正式路线。种子 `15` 非镜像进入后接 Highrise，种子 `329` 镜像进入后接 Satellite。专项测试覆盖布局、端点镜像、真实地图移动、敌人击杀、出界恢复、出口换关和跨关状态。 | 原版逐步镜头、碰撞和完整塔楼行走仍待批次 F 核对。 |
| 2 | `pavilion` | 已迁入 `game/levels/campaign/pavilion.gd` 并注册到正式路线。种子 `60` 非镜像进入后接 Rooftops，种子 `113` 镜像进入后接 Warehouse。专项覆盖布局、镜像路线、入口移动、出界恢复、出口换关和跨关状态。 | 原版固定输送带、16 个消失平台、固定敌种战斗及方块清理已通过专项回归；完整通关与原版对照仍待完成。 |
| 3 | `sewers` | 地形、下降管静态碰撞、六个固定轴旋转机关已在 [PR #13](https://github.com/bruceblink/polygon-relay/pull/13) 合并，[CI #48196532612](https://github.com/bruceblink/polygon-relay/actions/runs/48196532612) 44 项通过。种子 `62` 非镜像，下关 Satellite；种子 `122` 镜像，下关 Skyscrapers。污水按钮、液位、能量与生命损伤、浮力已在 [PR #15](https://github.com/bruceblink/polygon-relay/pull/15) 合并，[CI #48239804003](https://github.com/bruceblink/polygon-relay/actions/runs/48239804003) 45 项通过。正式接入已在 [PR #17](https://github.com/bruceblink/polygon-relay/pull/17) 合并，[CI #48240472716](https://github.com/bruceblink/polygon-relay/actions/runs/48240472716) 46 项通过。两条路线覆盖真实首关出口、遭遇与补给、旋转体接触载荷、固定管道入口实际下降、污水、暂停、出界恢复、出口及生命、能量、武器、研究和手持方块跨关保留，并检查旧机关释放。 | 继续核验出生点完整通关、随机群体额外生成、完整原版敌种及碎屑补给池；污水耐辐射与能量生命科技按批次 D，逐步物理对照按批次 F。 |

下一张常规地图为 `labs`。[PR #19](https://github.com/bruceblink/polygon-relay/pull/19) 已合并，[CI #48241802067](https://github.com/bruceblink/polygon-relay/actions/runs/48241802067) 47 项全部通过。新增 `game/levels/campaign/labs_layout.gd`、`game/levels/campaign/labs_entry_lasers.gd` 和专项测试。原版 Labs 不执行整图镜像。程序化生成覆盖三个双层列位置、四个短房间的异层入口出口约束和 48 种拓扑；两种入口变体共 96 个固定组合。独立随机源使用均匀抽样而非 JavaScript 随机比较器，不主张抽样序列等同。门板测试按原版 15–114 单位宽度及门洞中心对齐验收。四束激光的真实物理遮挡、伤害和既有免伤已验收。[PR #21](https://github.com/bruceblink/polygon-relay/pull/21) 已接入实际物理旋转开关与入口激光，[CI #48243943512](https://github.com/bruceblink/polygon-relay/actions/runs/48243943512) 48 项通过。两种入口布局中，使用玩家实际移动和接触载荷推动杆体，验证固定轴、两个角度限位、中间状态保持、关断射线与恢复伤害；激光伤害在独立观察点核验，不替代完整通关。[PR #23](https://github.com/bruceblink/polygon-relay/pull/23) 已合并两类出口模板（四块固定初始角度旋转板、细长板和随机旋转方块三个实际布局），[CI #48244561841](https://github.com/bruceblink/polygon-relay/actions/runs/48244561841) 49 项通过。生成器已接入出口位置、地形、坡面、固定和概率方块、背景、四个旋转体及延迟遭遇候选数据；专项核验 12 个真实旋转刚体、被动接触和主动旋转、源密度及固定轴约束，并回归全部 96 个拓扑入口组合。原版延迟遭遇运行时、逐步物理对照与完整通关未验收。[PR #25](https://github.com/bruceblink/polygon-relay/pull/25) 已合并三种空房间与六种局部布局，[CI #48247834033](https://github.com/bruceblink/polygon-relay/actions/runs/48247834033) 50 项通过。原版脉冲炮射线与三次爆炸、六发临时刚体、实体弹匣闸门、压力按钮重复触发防护、方块与角色加速、临时手持方块安全释放均通过专项回归。原版 JS 墙钟 1 秒移除改为暂停安全的 60 有效物理步；脉冲复用既有爆炸结算，不声称 Matter.js 精确逐步等价。额外大怪只保存候选数据，正式生成及机关生命周期尚未验收。[PR #27](https://github.com/bruceblink/polygon-relay/pull/27) 已合并奖励房间上下层结构、实际悬浮科技球、半径 300 的能量场及实体移除后的单次遭遇事件，[CI #48248541619](https://github.com/bruceblink/polygon-relay/actions/runs/48248541619) 51 项通过。专项覆盖能量阈值、耗能、减速、低能量排斥、已有免伤、补给实际生命周期及重复事件防护。原版 velocity.y 存活启发式替换为实体有效性和房间补给集合检查；使用明确的移除夹具，不声称已完成正常科技拾取或真实敌群分发。全局科技选择仍按批次 D。[PR #29](https://github.com/bruceblink/polygon-relay/pull/29) 已合并四类双层机关房、五种实际布局和一次性动态地形激活，[CI #48263628745](https://github.com/bruceblink/polygon-relay/actions/runs/48263628745) 52 项通过。专项覆盖实际压力按钮、激活前后物理碰撞、波动枪地形更新、四条输送带及刚体运送、三颗弹药和对应方块生成、延迟遭遇数据的单次事件。[PR #31](https://github.com/bruceblink/polygon-relay/pull/31) 已合并双层输送带房两组水平传送门，[CI #48264462845](https://github.com/bruceblink/polygon-relay/actions/runs/48264462845) 53 项通过。专项验证真实形状接触、两种源出口速度、玩家 30 步免伤与平移事件、普通/超大方块、手持排除、实体弹体扫掠、保速和切向偏移、反向再入及出口锁存；仅在房间激活后安装。出口锁存是 Godot 适配，镜头连接、波动枪传送、传送相关科技及精确物理对照仍未完成。[PR #33](https://github.com/bruceblink/polygon-relay/pull/33) 已合并实际延迟遭遇分发，[CI #48265519041](https://github.com/bruceblink/polygon-relay/actions/runs/48265519041) 54 项通过。共享普通遭遇生成器按当前存活普通敌人数扣减预算，保留路线种子和首领索引顺序；独立分发初始大怪、出口严格区域、双层机关触发和奖励移除事件，实际调用正式敌人生成器。群组和跳跃主题候选按原版规则生成；未实现的敌种及首领保留明确的 unsupported 记录，不使用替代敌种。专项使用实际机关信号和补给移除夹具，不等同于完整游戏流程。特殊跳跃敌种、hopBullet、hopMotherBoss 的实际行为以及关卡生命周期、镜头连接、完整通关仍待验收。Labs 未注册，正式地图计数不变。

Sewers 已通过固定关内观察点专项；不等同于完整出生点至出口通关。Aerie、Pavilion、Sewers 的完整通关均继续独立追踪。

| 其余缺口 | 地图 |
| --- | --- |
| 11 张常规关 | `labs`、`testChamber`、`lock`、`towers`、`flocculation`、`gravitron`、`furnace`、`superstructure`、`HVAC`、`chute`、`refinery` |
| 3 张后段分支关 | `interferometer`、`factory`、`reservoir` |

后段分支可与常规关并行。先交付其中一张，验证后段能接续到 `subway` 和 `final`，再用同样的方式补齐另外两张。

#### 单关交付与验收

1. 对照原版的出生点、出口、地形、机关、敌群、补给和首领。实现地图和必要机制，在 `game/main.gd` 注册。核验正向、镜像和该图已有的反向入口规则。
2. 在 `tests/campaign/<level>.gd` 固定种子及有关的独立抽样。用移动、跳跃和射击输入测试真实碰撞、击杀和敌人清理，并记录使用的关内战斗测试点。另从出生点通关，确认出口触发及下一关加载。
3. 核对换关后保留生命、能量、武器、弹药、研究和手持方块。覆盖本关适用的出界恢复、失败重试和返回标题。
4. 运行该关专项和全量回归。记录种子、地图方向、使用的测试点、通过范围和待对照差异。每张通过验收的地图单独提交，提交后推送当前分支。

批次完成条件是 22 张常规关和三张后段分支均可加载，已交付关卡的完整通关记录也已补齐。用三条固定路线分别验收三个后段分支。每条路线从 `initial` 开始，经随机抽取的常规关、`reactor`、对应的后段分支和 `subway` 到达 `final`。单关的回退范围包括地图、专用机制、入口注册、专项测试和该关的计划记录。

#### 已交付关卡的验收记录

| 地图 | 固定种子与验收证据 | 待对照 |
| --- | --- | --- |
| `office` | 种子 `46` 正向进入，种子 `1134` 镜像进入。两条路线均验证方向移动、射击击杀、方块压板开门和自然进入 Skyscrapers。生命、装备、弹药和研究保留。 | 补给和首领使用现有类型。反向入口验证静态几何。交战和出关使用地图内测试点。 |
| `warehouse` | 种子 `109` 从正式首关进入正向 Warehouse，移动并射击击杀敌人，再走进出口抵达 Satellite。测试覆盖镜像几何、三部电梯、补给、掉落恢复、跨关状态和返回标题。 | 固定采用三部自动电梯。绳索和配重变体待实现。交战和出关使用地图内测试点，完整地图行走待核验。 |
| `highrise` | 种子 `188` 正向进入，种子 `652` 镜像进入。两条路线均验证地面移动、钉弹击杀、两部电梯、掉落恢复和自然进入 Corridor。生命、装备、弹药、研究与手持方块保留。 | 两部电梯自动往返。原版使用开关控制。补给使用固定点位，交战和出关使用地图内测试点。 |
| `substructure` | 种子 `266` 正向进入，下关为 `skyscrapers`。种子 `77` 镜像进入，下关为 `satellite`。两条路线均验证移动、钉弹击杀和自然换关。正向另测十束激光中的入口激光、方块遮挡、预警、受伤、弹射和掉落恢复。 | 使用固定补给和已实现首领。镜像与四块可搬运方块为 Godot 版设计。专项用地图内测试点覆盖交战和出口，完整地图行走仍待核验。 |
| `rooftops` | 种子 `52` 正向进入，下关为 Highrise。种子 `386` 镜像进入，下关为 Warehouse。两条路线均验证屋顶移动、钉弹击杀和残骸、电梯、掉落恢复、自然换关、装备保留和返回标题。 | 使用原版常见入口布局和通用掉落恢复。原版反向入口与碎屑抽样细节待对照。交战和出关使用地图内测试点。 |

### 批次 B · 终局、剧情与正式存档

`tests/campaign/final.gd` 已核对终局地图装载、现用首领候选和出口数据。原版专用终局首领、胜利条件、结算流程和续关仍待完成。 [现有终局专项](../tests/campaign/final.gd)

1. 对照原版 `final`、`spawn.finalBoss()` 和 `spawn.winRun()`。实现终局首领及获胜后的清场和反馈，核对掉落、残骸和最高已通关难度记录。测试常规胜利后返回标题、符合条件时开启剧情出口，以及原版的低击杀胜利路径。核验胜利前后的出口状态与路线索引。
2. 按原版规则在关卡起点保存正式进度。核验关闭游戏并重启后，继续入口能恢复关卡位置、种子、镜像、难度、生命、能量、武器、弹药、研究和手持方块。用原版检查点样本核对导入、导出和重试条件。批次 D 接入力场装备和科技时，补查它们的存档恢复。
3. 核验每轮终局胜利只结算一次，并按原版条件清除续关记录。测试缺失地图、无效存档和保存失败时的反馈及恢复行为。

新增 `tests/campaign/final_completion.gd` 验收终局状态。正式存档用独立专项覆盖保存、重开、继续和错误路径。批次 A、B 接通后，先验证从正式开局到常规结算、返回标题。批次 D 接入剧情科技后，再用正式路线验收从取得科技到进入剧情关的流程。回退时分别撤销终局逻辑或存档逻辑及对应测试。

### 批次 C · 正式敌种和首领

核对 `campaign_enemies.gd` 的普通敌人和首领候选，以及 `field_training.gd` 的生成分支。按原版分层记录已实现和缺失的敌种。用固定种子核验正式关抽到的候选可以生成对应敌人。

每新增一个敌种或首领，必须同时提供以下内容。

- 类型化 GDScript 实现和职责注释。
- 正式分发器分支和难度参数。
- 真实碰撞、伤害、死亡清理和掉落行为。
- 生成、遮挡、攻击、受击和清理测试。
- 对应的原版对照样本或明确的差异记录。

先实现 `grenadier` 使用的敌方手榴弹及力场交互，再接入该敌人。之后实现一个 Tier 2 普通敌种和一个可在正式地图生成的首领，再按原版清单补齐其余候选。终局专用首领随批次 B 验收。

按敌种或首领单独验收、提交与回退。范围包括该类型的弹体、生成分支和专项测试。

### 批次 D · 武器、力场、科技和掉落

当前选枪池有六种武器，力场已覆盖训练和正式战斗的基本交互。以原版的武器、力场和科技列表核对剩余候选及获取方式。

1. 按武器核对弹药、冷却、后坐力、弹体碰撞、伤害和反馈。按力场类型核对拾取、消耗、偏转及与弹体的交互。
2. 接入选枪、力场选择、补给和研究点的抽样。测试获取、取消、重抽、跨关延续和空仓恢复。
3. 核对科技的前置条件、互斥项、叠加和撤销。对照普通敌人及首领的掉落，验证获取后的效果和重新载入存档后的状态。

每次提交覆盖一项能独立验收的内容及其获取入口和专项测试。

### 批次 E · 游戏入口、社区与编辑工具

- 标题页互动和彩蛋、设置、按键配置及设置迁移。
- 实验模式的进入、运行、退出与回到标题。
- 社区菜单、选关和随机选择。覆盖原版 47 张社区地图，其中 14 张可加入正式路线。核对地图导入和导出。
- 关卡编辑器的编辑、保存、导入、导出和试跑。
- 自动驾驶的移动、战斗、选项选择和通关。

每个入口用实际窗口走完操作流程，另用无界面测试覆盖规则和失败路径。记录成功结果和失败提示。社区地图加入正式路线后，复跑批次 A 的连续路线检查。

### 批次 F · 原版对照、实机验收和基准冻结

各批次在实现时保留原版样本。批次 A 至 E 验收后，从同一游戏提交生成验收构建，并执行整体验收。

- 对照时记录两端的提交、分辨率、难度、种子、独立抽样、鼠标位置和输入顺序。核对跳跃、起停、近台阶控制、碰撞、镜头、弹体、冷却和出口时序。记录随机机制的触发条件和候选范围。
- 补查教程画面、提示、角色动作、关卡装饰、出口镜面、暂停界面、音频和外部音乐入口。核对 `reactor`、`subway` 和 `final` 的原创布局与原版之间的差异。
- 用当前 Windows 构建在实际窗口验收 1920 × 1080 启动、按键、暂停、训练流程、正式通关、失败重试和重启续关。记录构建和对应提交。macOS 本地验收检查 arm64 启动和资源包。
- 逐项记录通过、待核验或存在差异。修正差异并复测。需要保留的差异须有用户确认和验收证据。冻结记录包含原版提交、Godot 版提交、Godot 版本、构建校验和与测试结果。

第一阶段的验收清单完成后冻结 1∶1 复刻基准。第二阶段的创意和优化从该基准开始。

## 验收命令与交付

在仓库根目录运行 Godot 4.7.2 的导入、启动和回归。每个测试同时检查退出码和日志。出现脚本或解析错误时，记录该用例失败。

```bash
set -e
GODOT=/Applications/Godot.app/Contents/MacOS/Godot
"$GODOT" --headless --path . --editor --import
"$GODOT" --headless --path . --quit-after 3
for test in tests/*/*.gd; do
  "$GODOT" --headless --path . --fixed-fps 60 --script "res://${test#./}"
done
git diff --check
```

交付 macOS 调试构建时，用现有预设导出并检查资源包与应用启动。窗口验收使用 `"$GODOT" --path . --windowed`。在 Windows 环境使用同版本 Godot 标准版和匹配的导出模板。 [本地构建命令](../README.md#本地构建) · [Windows 验收命令](#windows-powershell-验收命令)

### Windows PowerShell 验收命令

在仓库根目录运行以下命令。将 `$Godot` 改为本机 Godot 4.7.2 标准版 `_console.exe` 的实际路径。测试脚本位于 `tests/` 下一级目录。

```powershell
$Godot = "C:\Godot\Godot_v4.7.2-stable_win64_console.exe"
& $Godot --headless --path . --editor --import
if ($LASTEXITCODE -ne 0) { throw "Godot 导入失败，退出码：$LASTEXITCODE" }
& $Godot --headless --path . --quit-after 3
if ($LASTEXITCODE -ne 0) { throw "Godot 启动检查失败，退出码：$LASTEXITCODE" }
Get-ChildItem -Path "tests/*/*.gd" -File | ForEach-Object {
  $Test = $_
  $Script = "res://tests/$($Test.Directory.Name)/$($Test.Name)"
  & $Godot --headless --path . --fixed-fps 60 --script $Script
  if ($LASTEXITCODE -ne 0) { throw "测试失败：$Script，退出码：$LASTEXITCODE" }
}
git diff --check
```

每个独立功能验收后，检查工作区、暂存范围和已记录的验收证据。创建独立提交，立即推送当前分支并核对远端提交。需要回退时撤销对应提交。
