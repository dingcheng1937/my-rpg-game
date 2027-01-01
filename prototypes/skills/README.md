# 松风演武场 · 技能试炼

在 Godot 4.8 打开 [skills.tscn](skills.tscn) 后按 F6，或运行本地导出的 `build/SkillsLab/SkillsLab.exe`。F5 仍进入原游戏。

## 先试飞钩

1. **F1 木桩练习**　按 Q，左键点木桩，观察钩头、回拉和落点。木桩会自行归位。按 T 开启横移，瞄到木桩前面试试。瞄准线只标出当前可能挡钩的单位。
2. **F2 追击走砍**　点追兵普攻，等箭离弦后按 W，左键点身后。再朝追兵出钩，出钩后移动，观察它被带回原来的出钩点。
3. **F3 小队交战**　全选时 Q 点剑士能把他拉回来。按 R 重开，E 点三名追兵之间，再按 2 单独指挥剑士。切人不会打断弓手引导，按 Tab 可选回弓手。

| 弓手技能 | 试验规则 | 前摇 | 冷却 |
| --- | --- | ---: | ---: |
| Q 铁索飞钩 | 朝固定方向飞出 620 像素。第一个单位挡钩，敌人受 50 点伤害，队友无伤。空钩回程不抓人。 | 0.20 秒 | 3 秒 |
| W 闪烁 | 最多移动 260 像素。能越过障碍，落点被挡则沿原方向向后找空位。 | 0.10 秒 | 3.5 秒 |
| E 引力黑洞 | 最远 490 像素，半径 128 像素。引导 2 秒，牵引并限制敌人行动，每 0.4 秒造成 12 点伤害。 | 0.25 秒 | 6 秒 |

技能按键或图标进入瞄准，左键确认，右键或 Esc 取消。瞄准时原普攻继续。确认施法可以打断普攻前摇，保留原攻击间隔和仍存活的目标。技能出手前移动或按 S 取消，不进入冷却。出手后飞钩继续飞行，黑洞引导可中断，冷却照常计算。Shift 可追加命令。其余操作沿用[战斗场](../combat/README.md)。

三个机制分别参考 [Meat Hook](https://www.dota2.com/hero/pudge?l=english)、[Blink](https://www.dota2.com/hero/Anti-mage) 和 [Black Hole](https://www.dota2.com/hero/enigma)。角色、效果与数值适配本项目，技能仅供弓手试用，无需法力、装备或升级。

## 独立验证

在仓库根目录用 PowerShell 7 运行 [verify.ps1](verify.ps1)。日常执行第一条，导出时第二条包含同一组检查。

```powershell
.\prototypes\skills\verify.ps1
.\prototypes\skills\verify.ps1 -ExportWindows
```

[技能测试](tests/arena_test.gd)检查判定和时序，[视口回放](tests/input_test.gd)验证真实按键和点击。导出需要 Godot 4.8 Windows x86_64 模板。用 `-Godot` 指定控制台程序，用 `-KeepStage` 保留隔离工程。
