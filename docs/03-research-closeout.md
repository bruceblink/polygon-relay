# 03 Polygon Relay 阶段性可玩版本与构建验收记录

## 定位与适用范围

2026 年 12 月 9 日，用户明确 Polygon Relay 仅用于学习、技术研究和交流，并继续对齐 n-gon 原版。此前将阶段性收尾理解为永久停止复刻的决策已纠正。本文件仅记录 PR #35–#37 的可玩性与构建验收成果，不再限制后续原版对齐范围。现行开发以 [02 后续开发计划](02-follow-up-development-plan.md) 为准。

保留 GPLv3、原始来源声明、Git 历史及对应源码归档。此仓库不作为闭源商业产品开发；本次未改变仓库可见性，不自动发布公开版本。未实现内容不标记为完成。

## 阶段性版本范围

- 当时已接入 15 个训练关，11 张常规地图，4 张专用地图。Labs 正式路线、未接入地图、三个后段分支、缺失敌人、武器和剧情仍属于后续原版对齐任务。
- 维持现有 14 个路线位置：开场、10 个常规地图位置（含替换原缺失分支的位置）、Reactor、Subway、Final。使用现有关卡替换不可加载的目的地；保留种子和已可用地图位置，历史原版路线对照测试继续保留。
- Final 使用已经实现的竞技场与首领。清除所有当前存活首领后，通过出口充能进入唯一胜利结算。Enter、Esc 或等待 6 秒返回标题。禁止继续访问不存在的路线索引。
- 本次阶段性修复未新增原版内容；之后可在 GPLv3 及适用授权范围内继续原版对齐。此仓库不启动闭源商业版开发。

## 验收门禁

- [x] 新增专项：512 个固定种子、测试路线的所有位置可加载、终局首领锁、单次结算、返回标题。
- [x] [PR #35 CI](https://github.com/bruceblink/polygon-relay/actions/runs/48272745917) 55 项全部通过，代码已 rebase 合并至主线提交 `bd681c7189ec3161f185ffd62abd5ccc0c2f2b6c`。
- [x] Windows、Linux、macOS 导出与对应源码归档构建验收：[PR #36 Release build](https://github.com/bruceblink/polygon-relay/actions/runs/48273260086)，三个二进制包、源码包、提交标识均通过 SHA256 校验；[55 项回归](https://github.com/bruceblink/polygon-relay/actions/runs/48273260008) 全部通过。发行包同时携带 `PolygonRelay-Source.tar.gz`、对应提交标识和 SHA256SUMS.txt；源码包从构建所用 Git 提交生成。
- [ ] 完整正常输入实机通关仍需明确证据，不以直接切关测试替代。
- [ ] 保留 GPLv3、来源记录；如需对外发行，提供对应源码并核查第三方素材和 Godot 许可证。未经授权不执行公开发布。
- [ ] 在全部原版对齐和实机验收后记录最终复刻基准；阶段性构建记录不等同于最终冻结。

基准：`a631e474d8f14a0328a4c4fc3c4ba612f2156cd1`。此前 54 项回归记录仅代表历史提交，不能替代本次 CI。

## 收尾验收记录

- 功能主线：`bd681c7189ec3161f185ffd62abd5ccc0c2f2b6c`，PR #35 已合并，合并后 [主线 CI](https://github.com/bruceblink/polygon-relay/actions/runs/48273007347) 通过。
- 构建主线：`11a6b78cb30523e86190f40bfb9838f81db38d9c`，PR #36 已合并。
- [私有构建 Artifact](https://github.com/bruceblink/polygon-relay/actions/runs/48273260086)：`polygon-relay-desktop`（含三平台包、源码包、提交标识和校验和），GitHub 记录的到期时间为 2026-12-23 09:42:27 UTC。该构建不是正式 Release。
- 阶段性可玩功能与构建自动化门禁已通过；完整正常输入实机通关、原版一致性及第三方授权审计仍未完成。后续继续原版对齐，不宣称原版完整复刻或商业版权独立。本次未推送发布 Tag。
