# 6.83d 单路兵线与经济

[修改当前兵线和经济参数](../../data/dota/game/lane.json) · [同步到 Godot](../../data/dota/README.md)

以 [OpenDotA 6.83d 的 4900db4 快照](https://github.com/ifshuaishuai/OpenDotA-6.83d/tree/4900db4be40fcd591e55c72678482b18abd2a322) 为主要依据。它是社区整理版，以下是静态核对结果。第一波记作第 1 波，计时从出兵起算。距离、速度均为缩放前的地图单位。

## 出兵

每 30 秒一波，初始 3 近战、1 远程。第 7 波（3:00）开始每 7 波加攻城车。近战数量在第 999、1999、2999 秒各加一，分别从第 35、68、101 波生效。第 2699 秒远程数量增加到 2，此后攻城波也有 2 辆车。见[计时器](https://github.com/ifshuaishuai/OpenDotA-6.83d/blob/4900db4be40fcd591e55c72678482b18abd2a322/DotA%20Allstars%20v6.83d/trigger/008-Game%20Mechanics/51-Game_Start.j#L50-L56)和[出兵条件](https://github.com/ifshuaishuai/OpenDotA-6.83d/blob/4900db4be40fcd591e55c72678482b18abd2a322/DotA%20Allstars%20v6.83d/trigger/008-Game%20Mechanics/23-SpawnCreeps.j#L216-L220)。

| 兵种 | 生命 | 攻击 | 射程 | 间隔（秒） | 护甲 | 正补金 | 经验 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 近战 | 550 | 19–23 | 100 | 1 | 2 | 38–48 | 62 |
| 远程 | 300 | 21–26 | 500 | 1 | 0 | 43–53 | 41 |
| 攻城车 | 550 | 35–46 | 690 | 2.7 | 0 | 66–80 | 88 |

三类移速均为 325。每 450 秒，近战与远程分别加 1 和 2 点攻击，均加 10 生命。攻城车不成长。参见[单位表](https://github.com/ifshuaishuai/OpenDotA-6.83d/blob/4900db4be40fcd591e55c72678482b18abd2a322/DotA%20Allstars%20v6.83d/table/unit.ini#L7508-L7750)、[升级表](https://github.com/ifshuaishuai/OpenDotA-6.83d/blob/4900db4be40fcd591e55c72678482b18abd2a322/DotA%20Allstars%20v6.83d/table/upgrade.ini#L451-L690)和 [DotAWiki 兵线表](https://dotawiki.de/index.php?title=Lanecreeps)。资料站称上限 28 次，规则采用地图表的 30 次。单路按出生波次计算成长，普攻使用区间均值，未模拟兵营、超级兵、边路加减速与三路相互影响。

近战与远程兵属于无甲类型，攻城车、塔与核心属于加强型。物理倍率见[战斗常量](https://github.com/ifshuaishuai/OpenDotA-6.83d/blob/4900db4be40fcd591e55c72678482b18abd2a322/DotA%20Allstars%20v6.83d/table/misc.ini#L15-L24)。本场英雄的普通法术排除攻城车，依据是[火焰波的生物目标限制](https://github.com/ifshuaishuai/OpenDotA-6.83d/blob/4900db4be40fcd591e55c72678482b18abd2a322/DotA%20Allstars%20v6.83d/table/ability.ini#L6900)与[影压的目标标记过滤](https://github.com/ifshuaishuai/OpenDotA-6.83d/blob/4900db4be40fcd591e55c72678482b18abd2a322/DotA%20Allstars%20v6.83d/trigger/089-Shadow%20Fiend%20_%20Nevermore/1-Shadowraze.j#L33-L35)。不能据此推断所有法术都无效。

## 对线收益

- 采用常规五人队手选起手金。每队 4375 平分后扣 250，个人剩 625。每 0.6 秒加 1 金。见[队伍分金](https://github.com/ifshuaishuai/OpenDotA-6.83d/blob/4900db4be40fcd591e55c72678482b18abd2a322/DotA%20Allstars%20v6.83d/trigger/005-Init/05-Player.j#L366-L377)、[英雄价格](https://github.com/ifshuaishuai/OpenDotA-6.83d/blob/4900db4be40fcd591e55c72678482b18abd2a322/DotA%20Allstars%20v6.83d/table/unit.ini#L2387)与[跳钱计时](https://github.com/ifshuaishuai/OpenDotA-6.83d/blob/4900db4be40fcd591e55c72678482b18abd2a322/DotA%20Allstars%20v6.83d/trigger/008-Game%20Mechanics/05-NormalGoldIncome.j#L5-L28)。
- [经验半径](https://github.com/ifshuaishuai/OpenDotA-6.83d/blob/4900db4be40fcd591e55c72678482b18abd2a322/DotA%20Allstars%20v6.83d/trigger/008-Game%20Mechanics/15-CreepKill.j#L66-L84)取 1300 加 25 容差。单人吃满普通波为 227 经验，按[累计经验表](https://github.com/ifshuaishuai/OpenDotA-6.83d/blob/4900db4be40fcd591e55c72678482b18abd2a322/DotA%20Allstars%20v6.83d/table/misc.ini#L79-L80)逐级作差，25 级封顶。小兵必须[严格低于半血](https://github.com/ifshuaishuai/OpenDotA-6.83d/blob/4900db4be40fcd591e55c72678482b18abd2a322/DotA%20Allstars%20v6.83d/trigger/015-Game%20Mechanics/2-AntiTK.j#L26-L39)才可反补。被反补方在场的远程英雄得 20 经验，近战得 31。此处按[地图脚本](https://github.com/ifshuaishuai/OpenDotA-6.83d/blob/4900db4be40fcd591e55c72678482b18abd2a322/DotA%20Allstars%20v6.83d/trigger/008-Game%20Mechanics/18-DenyHero.j#L41-L60)处理，与[资料站的半额经验说法](https://www.dotawiki.de/index.php?title=Erfahrung)有差异。
- [一塔](https://github.com/ifshuaishuai/OpenDotA-6.83d/blob/4900db4be40fcd591e55c72678482b18abd2a322/DotA%20Allstars%20v6.83d/table/unit.ini#L27643)正常摧毁每人得 160 金，被反补时为 80 金。亲自补掉敌塔另得 148 加两次 1–51 掷骰。见[团队奖励](https://github.com/ifshuaishuai/OpenDotA-6.83d/blob/4900db4be40fcd591e55c72678482b18abd2a322/DotA%20Allstars%20v6.83d/trigger/002-Core/07-Player_Functions.j#L416-L454)。
- 设被杀英雄等级为 L。直接击杀得 200＋9L 金，首杀加 150，终结三连杀起每档加 60，最高 480。单人在场再加 40＋7L 金和 20L 经验。基础击杀经验前四级为 100、120、160、220，之后为 100L−200。仅模拟双方各一人，省略团队经济差、经验差及多人助攻分摊。见[基础经验](https://github.com/ifshuaishuai/OpenDotA-6.83d/blob/4900db4be40fcd591e55c72678482b18abd2a322/DotA%20Allstars%20v6.83d/trigger/002-Core/08-Unit_Check_Functions.j#L172-L185)、[范围奖励](https://github.com/ifshuaishuai/OpenDotA-6.83d/blob/4900db4be40fcd591e55c72678482b18abd2a322/DotA%20Allstars%20v6.83d/trigger/008-Game%20Mechanics/14-HeroDeath.j#L177-L233)、[击杀奖励](https://github.com/ifshuaishuai/OpenDotA-6.83d/blob/4900db4be40fcd591e55c72678482b18abd2a322/DotA%20Allstars%20v6.83d/trigger/008-Game%20Mechanics/14-HeroDeath.j#L398-L515)和[首杀](https://github.com/ifshuaishuai/OpenDotA-6.83d/blob/4900db4be40fcd591e55c72678482b18abd2a322/DotA%20Allstars%20v6.83d/trigger/008-Game%20Mechanics/17-First_Blood.j#L19-L31)。
- [死亡](https://github.com/ifshuaishuai/OpenDotA-6.83d/blob/4900db4be40fcd591e55c72678482b18abd2a322/DotA%20Allstars%20v6.83d/trigger/008-Game%20Mechanics/14-HeroDeath.j#L515-L590)最多损失 30L 非可靠金，正常复活秒数为 5＋3.8L 向下取整。[买活基础价](https://github.com/ifshuaishuai/OpenDotA-6.83d/blob/4900db4be40fcd591e55c72678482b18abd2a322/DotA%20Allstars%20v6.83d/trigger/002-Core/25-String_and_Hero_Stock_Functions.j#L438-L446)为 100＋1.5L²＋15×整分钟数，[商店档位](https://github.com/ifshuaishuai/OpenDotA-6.83d/blob/4900db4be40fcd591e55c72678482b18abd2a322/DotA%20Allstars%20v6.83d/trigger/002-Core/25-String_and_Hero_Stock_Functions.j#L561-L680)从 50 起，取严格高于基础价的下一档 50，封顶 3000。买活[冷却 420 秒](https://www.dotawiki.de/index.php?title=Buyback)，原本应等待的时段内暂停非可靠收入，下次复活[追加剩余等待时间的四分之一](https://github.com/ifshuaishuai/OpenDotA-6.83d/blob/4900db4be40fcd591e55c72678482b18abd2a322/DotA%20Allstars%20v6.83d/trigger/008-Game%20Mechanics/04-ReviveHero.j#L375-L381)，向下取整。

复核命令为 `godot --headless --path . --script res://scenes/frontline/tests/lane_rules_test.gd`。该测试检查纯规则，未在 Warcraft III 实机对照帧级事件、随机分布或极长对局。
