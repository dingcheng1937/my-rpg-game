# 玩法数量与代码复用审查

## 重构后的一页说明

**目标与结果**　10 套主玩法现在都调用 [公共战斗核心](../combat/core.gd)。原有场景、世界推进、AI 决策、技能内容、胜负与记录格式继续由各玩法维护。下方原报告保留迁移前的结论和旧版行号，供追溯。

**维护建议**　新增伤害、攻击计时、技能支付、冷却及状态续期规则先检查核心。模式层决定适用条件、执行顺序和参数。禁止从核心反向加载场景。共享的实例只服务一局，生命值保留在原角色上。城镇通过生命组件转发信号，小队无尽生存的队员共享世界实例，据点血量直接读取基地成员。

**保留的差异**　城镇按装备和暴击计算最终值。试炼只在靶场对法术套用靶子抗性。前线保留反补、格挡与负甲。追猎物品按旧顺序抵消基础护甲后重算。小队保留攻击周期取整容差 0.00001，单人追猎和首波对线保留 0.000001。控制效果的打断、免疫和技能专属触发仍由模式决定。

**验收结果**　Godot 4.8 Windows 版，基准 `ba64239`。15 项新旧回放的 30,698 条入口及城镇记录、30,696 条返回记录分别按用例对比，摘要全部一致。85 项不插入探针的检查通过，其中含 16 个入口或地图、旧格式记录读取及 1,815 秒生存长局。战术与生存隔离工程分别通过 22 和 30 项测试。试炼、前线、首波、守誓、追猎、经典追猎、冒险、战术和生存共 9 个 Windows 包均通过无界面启动。远征和守备通过战术包的独立启动参数验证，城镇通过工程入口验证。

**验证边界**　[回放工具](../tools/combat/replay.py) 在临时副本里记录命中、受伤和部分释放函数进出时的时钟、伤害参数、目标、生命、魔法与部分计时字段。城镇另测暴击和信号顺序。摘要不覆盖每次随机抽取、每个技能组合或所有玩家输入。测试使用旧格式样例，不读取玩家真实存档。未做图形和手感验收。

### 复测与回滚

在已经用 Godot 4.8 导入资源的项目根目录运行。需要 Python 3.10 或更新版本。每次选新的输出名，结果保存在 `build/combat/<输出名>/`。引擎路径不同时可传 `--godot`。

```powershell
python tools/combat/replay.py trace01 --compare tools/combat/baseline.json
python tools/combat/replay.py suite01 --full
```

每个用例的[基准](../tools/combat/baseline.json)依次保存入口数、入口摘要、返回数、返回摘要。若出现差异，先比较两个副本日志中的首个不同 `@event` 或 `@result`，再核对输入、目标和扣减顺序。未经确认禁止用新版结果覆盖旧值。

**回滚**　迁移在隔离副本中对照，正式代码没有双跑或热切换。需要退回时用独立提交反向撤销，先处理跨模式清理，再按子类到父类的顺序撤销受影响适配，最后才考虑移除公共模块。仅撤销单个模式时保留其余模式仍依赖的核心和打包配置，再跑回放与受影响入口。

---

## 原报告 · 迁移前

## 一页结论

**目标**　确认当前项目有哪些玩法，以及改一处战斗规则能覆盖哪些玩法。审查基准为 `4795cc5`，范围是仓库中的 Godot 源码和场景。

**结论**　按玩家目标和重复操作统计，共 **10 套主玩法**。按源码目录归为 **7 组**，按战斗实现归为 **4 条路径**。默认启动进入城镇，其余 9 套有独立场景或模式入口，未发现从城镇进入它们的线路。

| 战斗实现 | 主玩法 | 数量 |
|---|---|---:|
| 节点、状态机和生命组件 | 城镇 RPG | 1 |
| 英雄试炼模拟 | 英雄试炼 | 1 |
| 前线模拟 | 单路对决 | 1 |
| 守誓战斗基类及其派生类 | 守誓、荒野追猎、地图冒险、小队遭遇、林道远征、据点守备、小队无尽生存 | 7 |

**是否用同一套代码？** 没有全部共用。后 9 套普遍由入口处理输入、模拟对象推进战斗、界面显示结果。其中 7 套能追溯到同一个战斗基类，但受伤、技能、敌人决策和结算存在分支。比如改普通小队的受伤公式，未必会影响无尽生存。

**建议与取舍**　先对护甲、普攻时序做跨模式对照测试，再提取结果应一致的计算。保留拆塔、守点、追兵和目标解锁等独立规则。这样仍有多套战斗循环，但能降低改动旧玩法平衡的风险。

**验收**　下文把 16 个入口或地图场景对应到 10 套玩法，列出共用与分叉的具体函数。此次为静态审查，未运行游戏或验证导出包。建议的测试属于后续重构验收条件。

---

## 1. 入口与计数依据

检查 `scenes/` 下 65 个受版本控制的场景，排除角色、敌人、界面、特效、传送点和地图组件等不能独立构成游戏循环的资源。表中路径均相对 `scenes/`。同一目标换地图、英雄、难度或控制方式只计一次。带独立目标且改变整局推进方式的模式分开计数。

| # | 主玩法 | 入口及变体 | 计数依据 |
|---|---|---|---|
| 1 | 城镇 RPG | [town/town.tscn](../scenes/town/town.tscn) | 操作单人探索、打怪、接任务、拾取和换装。商店、制作属于成长系统。 |
| 2 | 英雄试炼 | [wave_trial/main.tscn](../scenes/wave_trial/main.tscn) | 清波、强化、选装再迎战。练习靶和装备试打沿用同一模拟。 |
| 3 | 单路对决 | [frontline/main.tscn](../scenes/frontline/main.tscn)、[first_wave.tscn](../scenes/frontline/first_wave.tscn) | 常规局补刀推塔拆核心。首波只保留一波兵和共享营地，清空仍能交战，归为对线练习变体。 |
| 4 | 守誓 | [arena_trial/main.tscn](../scenes/arena_trial/main.tscn) | 护祭坛并清敌，15 波后可继续无尽。与英雄试炼相比，多了独立防守对象。 |
| 5 | 荒野追猎 | [hunt/main.tscn](../scenes/hunt/main.tscn)、[classic.tscn](../scenes/hunt/classic.tscn) | 单人清营、开箱、成长、应对追兵。6.83d 改英雄构筑和敌人行为，保留生存循环。 |
| 6 | 地图冒险 | [adventure/main.tscn](../scenes/adventure/main.tscn)、[星火谷](../scenes/adventure/maps/starfall.tscn)、[暮星渡](../scenes/adventure/maps/dusk.tscn) | 完成指定数量的地图目标，解锁并击杀首领。两图由同一场景逻辑读取。 |
| 7 | 小队遭遇 | [rpg/main.tscn](../scenes/rpg/main.tscn)、[hunt_party.tscn](../scenes/rpg/hunt_party.tscn)、[tactics.tscn](../scenes/rpg/tactics/tactics.tscn) | 练习场、追猎首营、追兵来袭均按清空一组目标结算。战术指挥增加框选、编队和暂停布令。 |
| 8 | 林道远征 | [journey.tscn](../scenes/rpg/tactics/journey.tscn) | 清岗哨、分配奖励、休整再攻赤旗营地，跨遭遇保留队伍状态。 |
| 9 | 据点守备 | [defense.tscn](../scenes/rpg/tactics/defense.tscn) | 在守据点与外出清营间调度三人，保住据点并击杀领主。 |
| 10 | 小队无尽生存 | [survival.tscn](../scenes/rpg/survival/survival.tscn) | 开放地图持续成长，周期追兵、队员归队、全灭结算，记录生存时间。 |

**为何入口数不同**　[项目配置](../project.godot#L14) 的 UID 对应城镇。[传送点](../scenes/town/portal.gd#L6) 只改变玩家位置。检查城镇、玩家、NPC、界面及自动加载脚本未见其余入口的跳转。独立入口可在编辑器中按 F6 启动，不能据此推断主菜单可达。

前线和追猎各有 F4 切换。[冒险地图](../scenes/adventure/map.gd#L10) 单独运行时仍实例化同一入口。[小队基础入口](../scenes/rpg/main.gd#L77) 把练习交给 PartyBattle，其余基础遭遇交给 HuntBattle。[战术入口](../scenes/rpg/tactics/tactics.gd#L23) 把三项扩为五项，再按模式创建 Journey 或 Defense。守备场景虽然实例化远征场景，运行时会选择不同战斗类。若按功能目录管理，表中 7–10 合为 rpg 一组，得到 7 组。

## 2. 共用到哪一层

下面的箭头从父类指向子类。省略目录时沿用上一层目录。这里只表示继承关系，实际调用见下一节。

```text
arena_trial/battle.gd
└─ hunt/battle.gd
   ├─ classic/wilderness.gd → classic/battle.gd
   ├─ adventure/battle.gd
   ├─ rpg/survival/member.gd（每名队员）
   └─ rpg/party_battle.gd → rpg/hunt_battle.gd
      ├─ journey_battle.gd
      ├─ defense/abilities.gd → defense_battle.gd
      └─ survival/battle.gd（全队）

frontline/battle.gd → frontline/first_wave.gd
wave_trial/battle.gd
town → Player / Enemy / HealthComponent（节点协作）
```

| 玩法 | 战斗与属性 | 技能与 AI | 状态、结算与记录 |
|---|---|---|---|
| 城镇 | Player.get_damage 读取装备，HealthComponent 扣血 | SkillData、敌人状态机 | GameData、Inventory 与信号维护运行时状态，未找到对应落盘逻辑 |
| 英雄试炼 | 自有 Battle.step、_damage 和 wave_data | cast、skill_behaviors、_mob_step | _finish 切换波间、胜负，试打记录在内存 |
| 单路对决 | 自有 Battle.step、armor_of 和 _damage | abilities、Rival.step、兵线 AI | 核心胜负。首波覆盖世界推进及攻击取值，仍调用父类扣血 |
| 守誓 | 独立 Battle、Loadout，引用前线商店与数值 | 复用前线法师数据，自有 Vanguard、_mob_step | 祭坛、波次、通关记录 |
| 荒野追猎 | 继承守誓 Battle 和 Loadout，增加物品效果 | Combat、Spellcraft、EnemyAI，经典版覆盖 _mob_step | 生存时间，经典版分文件，训练局跳过记录 |
| 地图冒险 | 继承追猎，替换世界生成和技能费用 | 沿用追猎战斗，另加目标判定 | Adventure.evaluate 解锁首领，关闭追猎记录 |
| 小队遭遇 | 继承追猎，队员各有 build，自有 _attack 和 wound | PartyMagic 继承 Spellcraft，按目标选择队员 | remaining 归零获胜，团灭失败 |
| 林道远征 | 继承小队遭遇 | 沿用猎场敌人行为，另管巡逻与脱战 | _resolve_encounter 分阶段推进，rest 重置遭遇 |
| 据点守备 | 继承小队，另设基地血量和 Economy | 自有技能与首领 AI，常规敌人回调父类 | 据点、存活者和首领共同决定结局 |
| 小队无尽生存 | 全队模拟加每人一个追猎实例 | 复用 EnemyAI、技能书与物品效果，单独调度队员 | 自有追兵、成长与纪录文件 |

### 伤害和攻击实际路径

1. **城镇**　[玩家脚本](../scenes/player/player.gd#L124) 汇总装备伤害，技能和碰撞分别在第 76、190 行调用 [take_damage](../scenes/health_component/health_component.gd#L14)，组件发出血量和死亡信号。这里没有调用其他模式的 Battle。
2. **英雄试炼与前线**　[试炼 _damage](../scenes/wave_trial/battle.gd#L488) 与 [前线 _damage](../scenes/frontline/battle.gd#L1079) 各自计算护甲。前线另外处理反补、建筑、闪避、格挡和负甲。[首波 _damage](../scenes/frontline/first_wave.gd#L259) 调用父类。前线读取试炼的 wave_data，不能据此认定伤害共用。
3. **守誓到追猎**　[守誓 step](../scenes/arena_trial/battle.gd#L626) 用固定步长调度可覆盖的 _tick。[追猎 deal](../scenes/hunt/battle.gd#L748) 先判断英雄魔免和魔抗，再进入 _apply_damage，经 [物品修正](../scenes/hunt/item_effects.gd#L688) 后调用[守誓 _hit](../scenes/arena_trial/battle.gd#L576)。物品逻辑会先抵消基础护甲再应用修正护甲，改父类公式时必须同时检查这一段。
4. **普通小队**　[普攻](../scenes/rpg/party_battle.gd#L256) 复用追猎的转向和掷骰，但自行计算前摇、周期、弹道归属。[strike](../scenes/rpg/party_battle.gd#L305) 直接调 _apply_damage，跳过追猎 deal 的入口检查。反向受击走 wound，直接按队员魔抗或护甲扣血。是否需要魔免检查取决于目标类型，不能仅据此判定缺陷。
5. **两个特殊分支**　[守备](../scenes/rpg/defense_battle.gd#L304) 覆盖 _apply_damage 和 wound，并在满足条件时调用父类。[无尽生存 wound](../scenes/rpg/survival/battle.gd#L269) 转发给对应队员的 _hurt，经过[追猎的物品减伤](../scenes/hunt/battle.gd#L816) 和[队员回调](../scenes/rpg/survival/member.gd#L58)。只改普通小队 wound 无法覆盖这条路径。

### 接口、依赖和存档

- **共用惯例**　试炼、前线、守誓等都有入口、战斗模拟、显示层和 step，但三个战斗根类分别继承 RefCounted。试炼用 cast，前线有 try_cast，小队用 command_for 和[命令队列](../scenes/rpg/tactics/command_queue.gd#L18)。同名的 step 没有约束施法参数和状态结构。
- **数据依赖**　[守誓](../scenes/arena_trial/battle.gd#L241) 取前线 Skills.MAGE，[追猎技能书](../scenes/hunt/skill_book.gd) 同时引用前线和守誓，[小队成长](../scenes/rpg/survival/growth.gd) 再引用追猎。另有前线复用试炼特效、追猎复用守誓绘制。这些关系影响改表和打包范围，不能等同于共用战斗规则。
- **状态归属**　[生存初始化](../scenes/rpg/survival/battle.gd#L30) 为每名队员创建 Member。[全队时钟](../scenes/rpg/survival/battle.gd#L306) 统一推进并同步到各实例。验证时要检查暂停、死亡归队和冷却，避免同一状态由两层各推进一次。
- **持久化**　[守誓](../scenes/arena_trial/main.gd#L76)、[追猎](../scenes/hunt/main.gd#L105)、[生存](../scenes/rpg/survival/main.gd#L45) 分别读写 ember_oath_records.cfg、ember_hunt_records.cfg、ember_survival_records.cfg。[经典版](../scenes/hunt/classic/main.gd#L15) 改用 ember_hunt_683d.cfg，[冒险](../scenes/adventure/main.gd#L16) 关闭 persist。其余模式未发现独立局外记录写入。记录分离符合各自的胜负指标。

## 3. 统一建议与回归验收

以下是维护风险排序，未认定已有运行故障。本次没有修改代码。

| 优先级 | 建议 | 验收办法 |
|---|---|---|
| 高 | 固定护甲、魔抗、物品减甲的基准样例。先记录各模式现状，只抽取约定相同的倍率函数。 | 输入 100 物伤、10 护甲且无其他修正，按现有正甲公式应为 62.5。另测零甲、允许负甲的模式、魔免和格挡，确认物品修正只生效一次。 |
| 高 | 对照 [Combat.attack](../scenes/hunt/combat.gd#L101) 与小队 _attack。共享相同的时序计算，保留目标和弹道归属。 | 固定种子、攻速和目标，比较首击时间、连续攻击次数、切换目标和暂停恢复。分别核对单人、小队及生存。 |
| 中 | 把跨目录引用的技能常量、装备表和纯计算逐步移到共享模块。保留模式专属适配。 | 比较改动前后的技能费用、装备属性、解锁和 AI 选技。独立启动引用这些资源的入口，检查缺失依赖。 |
| 中 | 明确全队和队员分别拥有的状态，记录 step、指令和结算的必要字段。 | 验证多人同时下令、战术暂停、复活、死亡奖励和同帧胜负。每项只结算一次。 |
| 低 | 保持记录文件分开，只在读写流程需要同步修改时提取公共函数。 | 交替进入守誓、两版追猎、冒险与生存，核对旧纪录可读，冒险和训练不覆盖正式纪录。 |

可从现有[试炼检查](../scenes/wave_trial/tests/check.gd)、[前线测试](../scenes/frontline/tests/)、[守誓战斗测试](../scenes/arena_trial/tests/combat_test.gd)、[经典版兼容测试](../scenes/hunt/classic/tests/compatibility.gd)、[冒险通关测试](../scenes/adventure/tests/playthrough_test.gd)和[小队测试](../scenes/rpg/tests/)选取回归样例。尚未验证这些测试是否覆盖上述跨模式边界。静态检查能确认调用与继承关系，实际平衡、可玩性、动态加载和发行包行为仍需运行验证。
