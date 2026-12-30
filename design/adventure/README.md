# 野外冒险数值表

这些表只影响使用冒险模式的地图。用表格软件打开 CSV，保留表头和列顺序，另存为 UTF-8 逗号分隔格式。重新运行冒险场景即可读取，无需生成脚本。

| 文件 | 作用 | 示例 |
| --- | --- | --- |
| [heroes.csv](heroes.csv) | 在原英雄基础生命与攻击上增加 `hp_bonus` 和 `attack_bonus`，再应用等级、主属性和装备。 | `mage,55,4` 给术士增加 55 生命和 4 攻击。 |
| [enemies.csv](enemies.csv) | 怪物生成时，`hp_scale` 乘以生命，`damage_scale` 乘以普攻与技能强度，含治疗。保留原等级、队长和装备计算。 | `boss,0.85,0.65` 保留首领原生命的 85%、普攻和技能强度的 65%。 |
| [skills.csv](skills.csv) | 先按技能等级与神杖效果取得耗蓝值，再乘 `mana_scale` 并四舍五入。技能换键后仍有效。 | `0,炎潮,0.9` 将一级炎潮耗蓝从 100 改为 90。 |
| [items.csv](items.csv) | 玩家穿戴后附加固定生命与攻击，多件累加。放进背包或用于合成时移除该物品的加成。 | `18,贵族圆环,20,1` 在原属性外再加 20 生命和 1 攻击。 |

为了便于调平衡，英雄与怪物每种都要保留一行。三种英雄为 `mage` 术士、`vanguard` 卫士、`ranger` 游侠。五种敌人为 `guard` 盾卫、`sniper` 狙击手、`caster` 咒术师、`healer` 治疗者、`boss` 首领。

技能和物品按需增删行。编号与名称需匹配，分别查阅[技能编号](../../scenes/hunt/skill_book.gd)中的枚举顺序（从 0 开始）和[物品名称表](../../scenes/hunt/items.gd)中的 `NAMES`。被动技能、卷轴和仅供查阅的物品不能填入。删掉某行会恢复原版数值。

数值调整列接受非负数，生命倍率须大于零。额外生命上限为 10000，额外攻击上限为 1000，生命和伤害倍率上限为 100，法力倍率上限为 10。同一张表中编号不能重复。

## 检查改动

在项目根目录运行以下命令，将示例路径换成本机 Godot 4.8 控制台程序路径。校验会报告表名、行号和字段。若重新读取失败，已加载的配置保持原样。

```powershell
& 'D:\SOFTWARE\Godot_v4.8-stable_win64_console.exe' --headless --path . --script res://scenes/adventure/tests/balance_test.gd
```

## 发布 Windows 版本

`.gdignore` 让编辑器跳过原始 CSV。导出冒险场景后，将四张 CSV 一并复制到可执行文件旁的 `design/adventure/` 目录，例如 `游戏目录/design/adventure/heroes.csv`。随游戏一起分发这个目录，改表后重启程序。脚本通过 [CSV 读取器](../../tools/wave_trial/csv_table.gd) 加载数据，若手动筛选导出依赖也需保留该脚本。
