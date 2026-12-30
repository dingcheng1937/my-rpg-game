# 烬林 · 星火谷

在 Godot 4.8 中打开 [冒险入口](main.tscn)，按 **F6** 运行。也可直接对 [星火谷](maps/starfall.tscn) 或 [暮星渡](maps/dusk.tscn) 按 F6，单独试玩该图。原项目的城镇启动场景和《荒野追猎》的生存记录保持独立。

## 第一局

按 **H** 换英雄，**空格** 出发。先打出生点右上方的两名盾卫，开箱后沿路探索。点击小地图的金色编号可自动走向目标，途中仍会遭遇敌人。

| 地图 | 解锁条件 | 建议路线 |
| --- | --- | --- |
| 星火谷 | 击败山寨队长、清剿南林营、发现神秘商店，三选二 | 向西发现商店，再向南清营。 |
| 暮星渡 | 增加到达暮星遗迹，四选三 | 向东南探索遗迹，北上找商店，再打山寨队长。 |

解锁后，按小地图的红色头像找到星陨守卫。可以先完成剩余目标、升级或采购。首领冲锋时横向躲开，释放震环时站进青圈或离开红圈。击败首领即获胜，英雄阵亡则失败。按空格重新选人。启动器中按 **Tab** 切换地图。

| 操作 | 按键 |
| --- | --- |
| 移动、攻击 | 右键移动或追击，A 攻击，S 停步 |
| 施法、学习 | Q W E R 瞄准，左键确认，T 切快速施法。升级时按 1、2、3 选技能，K 打开技能库 |
| 宝箱、装备 | F 开箱或进入附近商店，B 背包，C 购买与合成，3 / 4 使用生命或法力药剂 |
| 暂停与帮助 | Esc 暂停或返回，F11 全屏，M 音效 |

## 用第一张图做一张新地图

1. 在 Godot 中以 [starfall.tscn](maps/starfall.tscn) 创建继承场景，保存在 `scenes/adventure/maps/` 下。也可复制场景独立修改。继承方式适合沿用底图的变体，[dusk.tscn](maps/dusk.tscn) 就只覆盖了差异。
2. 选中根节点，改 `Title` 和 `Required`。在 2D 视图拖动 `Merchant` 改变店址。预览的连线来自地点的 `Roads`，每条路只在一端填写另一端的节点名。节点改名时要同步更改道路名称。
3. 把 [site.tscn](site.tscn) 拖到根节点下，用 `Kind` 选择地点类型。出生点、商店和最终首领各放一个，再放至少一处普通营地。树丛和山石的 `Radius` 控制碰撞范围。道路是地面标记，不能穿过障碍。
4. 把 [objective.tscn](objective.tscn) 拖到根节点下。填入本图唯一的 `Objective Id`，用 `Title` 写短标题，选 `Event`，再用 `Target` 指向地点。可同时发金币、按百分比回复生命与法力、放置额外宝箱。目标栏和小地图依场景树顺序编号。
5. 按 **F6** 检查并试玩。通过后，将场景拖入 [main.tscn](main.tscn) 根节点的 `Maps` 数组即可加入选图列表。若只修改数值，编辑[四张 CSV 表](../../design/adventure/README.md)并重启冒险即可。表中加成由冒险地图共用。

### 触发器模板

| Event | Target 的 Kind | 判定时机 |
| --- | --- | --- |
| `captain_defeated` | `camp` | 队长倒下，允许随从存活 |
| `camp_cleared` | `camp` | 最后一名敌对成员离队，包含被招降的随从 |
| `shop_discovered` | `shop` | 英雄或侦查守卫获得商店视野。购买高级材料仍需英雄靠近 |
| `area_entered` | `ruin` | 英雄亲自进入该点的 `Radius` 范围 |

每个目标每局只结算一次。达到 `Required` 后，在 `boss` 点生成守关小队。两个示例都采用固定营地，清空后不重生。重开会清除探索记录、完成标记和奖励。

首版沿用 4800 × 3300 的野外地图和圆形障碍，支持 1–6 个可选目标。营地的 `Lineup` 可填 1–8 位，首位是队长。G 为盾卫，S 为狙击手，C 为咒术师，H 为治疗者，B 只用于首领小队的首位。用 `GGS` 配置两名盾卫和一名狙击手。新增事件类型需扩展 [scenario.gd](scenario.gd) 的地点校验和 [adventure.gd](adventure.gd) 的判定逻辑。

## 验证和打包

启动前会检查数据表、重复编号、地点引用、阵容、解锁数量与障碍间距。以下命令在项目根目录下执行，将 `$godot` 改为本机 Godot 4.8 控制台程序路径。场景测试覆盖目标组合、奖励、回城、胜负和重开，试玩测试在两张示范图上分别以三名英雄走完固定路线。若重做示范图或大幅调数值，请同步检查固定路线是否仍适用。

```powershell
$godot = 'D:\SOFTWARE\Godot_v4.8-stable_win64_console.exe'
& $godot --headless --path . --script res://scenes/adventure/tests/balance_test.gd
& $godot --headless --path . --script res://scenes/adventure/tests/scenario_test.gd
& $godot --headless --path . --script res://scenes/adventure/tests/playthrough_test.gd
```

安装对应的 Godot 4.8 Windows 导出模板后，运行 `pwsh -File tools/adventure/package.ps1 -Version 2 -Godot $godot`。每次使用未占用的版本号。打包脚本在独立临时工程中导出并检查启动，分发时保留可执行文件旁的 `design/adventure/` 目录。
