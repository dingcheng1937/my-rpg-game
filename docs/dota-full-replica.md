# DOTA 1 全量复刻 · 交付说明

## 一页方案

| 项 | 内容 |
| --- | --- |
| 目标 | 在现有 Godot 工程里做出可玩的 DOTA 1（6.83d）全量复刻：112 英雄、448 技能、5v5 三路地图、双方 AI、商店合成、完整界面 |
| 建议 | 直接把 `res://scenes/dota_full/main.tscn` 设为工程主场景运行；已设好，按 F5 即进入选人页 |
| 主要取舍 | 技能以数据驱动规则引擎近似执行，不逐英雄手写 Warcraft trigger 时间轴；商店沿用工程已核验的 192 件装备 / 92 条配方（映射 6.83d 配方规则），而非另造一套物品表；渲染用程序化几何，未挂 DOTA 原版贴图与音效 |
| 验收 | Python 底座校验通过；Godot headless 核心验收 **831 项 0 失败**、UI 冒烟 **37 项 0 失败**、40 分钟长局正常分出胜负；窗口化实机画面已核对 |

---

## 运行入口

- 主场景：`res://scenes/dota_full/main.tscn`（`project.godot` 的 `run/main_scene` 已指向它）
- 入口脚本：`scenes/dota_full/main.gd`
- 选人页：按阵营 / 主属性筛选，翻页，点英雄卡片，点「开始 5v5 对局」或直接按 Enter / Space
- 战场操作：

| 操作 | 效果 |
| --- | --- |
| 右键地面 / 敌人 | 移动 / 指定集火目标 |
| Q / W / E / R | 有技能点时学习；已学技能按快捷键施放（指向技能再左键选目标或落点） |
| 点击技能格 | 同样可学习或进入指向施法；点击物品格出售 |
| B / Tab / H | 商店 / 战绩 / 帮助 |
| P / F9 / F10 / Space | 暂停 / 重开 / 返回选人 / 镜头回英雄 |
| 小地图点击 | 移动镜头并下令 |

---

## 内容规模与真实来源

| 模块 | 规模 | 来源文件 |
| --- | --- | --- |
| 英雄 | 112 名，各 4 技能槽 | `data/dota/replica/heroes.json` |
| 技能规则 | 448 条可执行 DSL | `data/dota/replica/skill_behavior.json`（由 `tools/dota/skill_rules.py` + `rules_part1..4.py` 编译） |
| 原始对象表 | 4374 ability / 1923 unit / 997 item / 123 野怪 / 3 类小兵 | `data/dota/replica/*.json`（由 `tools/dota/replica.py` 生成） |
| 商店 | 192 件装备 / 92 条配方 | `scenes/frontline/shop.gd`、`forge_data.gd`、`data/dota/replica/items.json` |
| 数据查询层 | 统一目录 | `scenes/dota_full/catalog.gd`、`scenes/frontline/replica_data.gd` |

---

## 核心代码结构

| 文件 | 职责 |
| --- | --- |
| `scenes/dota_full/sim.gd` | 纯 `RefCounted` 的 5v5 模拟器：三路、河道、野区营地、神符、肉山、防御塔、兵营、基地、泉水、信使、经济、正反补、买活、复活、昼夜、胜负；世界坐标 0..6400 |
| `scenes/dota_full/skill_engine.gd` | 448 技能统一执行器，按 `ops` 执行伤害、控制、治疗、护盾、DOT、位移、召唤、幻象、光环、被动、暴击、溅射、引导、延迟等 |
| `scenes/dota_full/ai.gd` | 双方 AI：加点、购物、补刀、反补、撤退、施法、跟兵、推塔、打野、抢神符、买活 |
| `scenes/dota_full/render.gd` | 世界渲染：`_draw_terrain` / `_draw_trees` / `_draw_structures` / `_draw_units` / `_draw_effects` / `_draw_fog`，统一世界坐标 |
| `scenes/dota_full/hud.gd` | 选人页、战场 HUD、小地图、商店、战绩、帮助、结算；绘制时记录按钮矩形供 `main.gd` 命中 |
| `scenes/dota_full/main.gd` | 输入、镜头（Camera2D）、独立 UI 层（CanvasLayer）、迷雾刷新、固定 30Hz 模拟步进 |

---

## 验收结果

| 验收 | 命令 | 结果 |
| --- | --- | --- |
| 数据底座 | `python tools/dota/replica.py --check && python tools/dota/manage.py check` | 通过，5/5 本地副本已核对 |
| 核心模拟与 448 技能 | `godot --headless --path . --script res://scenes/dota_full/tests/full_sim_test.gd` | **831 checks, 0 failure(s)**；180 秒 5v5 跑完 6 波 |
| 界面与交互 | `godot --headless --path . --script res://scenes/dota_full/tests/ui_test.gd` | **37 checks, 0 failure(s)**；选人、商店、技能、快捷键、小地图、暂停、重开全通 |
| 长局胜负 | `godot --headless --path . --script res://scenes/dota_full/tests/endgame_test.gd` | 1769.9 秒分出「天灾军团」获胜，59 波、11:11 塔，无崩溃 |
| 实机画面 | 窗口化运行 `main.tscn` 并截取选人页 / 战场页 | 选人页 112 卡片可读；战场 HUD、地形、兵线、小地图对齐 |

---

## 已知近似与后续优先级

1. **英雄基础三围有 29 名缺项**：6.83d `units.json` 是对象编辑器差异表，29 名英雄缺 1–3 项基础属性、20 名缺成长项，模拟器用 16 / 1.5 兜底。后续可从 `data/dota/sources/openobjects-2.6/*.w3o` 继承链或 OpenDota 6.83d 快照补全，这会影响对线手感与平衡。
2. **复杂英雄机制为规则近似**：祈求者元素祈唤、地卜师多单位、变体精灵属性互换、修补匠刷新等按技能 DSL 近似，非逐帧复刻 Warcraft trigger。
3. **美术与音效仍是程序化**：项目已有 `Sprites/` 与 `Audio/`，但未接入英雄头像、技能图标与音效。
4. **商店名为工程自创装备**：数值与配方规则对齐 6.83d 结构，名称不是「远行鞋 / 黑皇杖」等原版译名；若要原版命名，需要另建映射表接入 `sim.gd` 与 `hud.gd`。
