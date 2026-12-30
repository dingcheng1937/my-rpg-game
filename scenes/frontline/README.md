# 烬林前线 · 单路对决

## 首波对线 · 6.83d

**目标**　用一波兵和一个共享营地，比较影魔、火女补刀、抢二和施法的时机。

**建议**　直接运行 [Windows 版](../../build/FirstWave-683d/FirstWave-683d.exe)，或在 Godot 中打开 [first_wave.tscn](first_wave.tscn) 按 F6。原场景的选人页和暂停页也可以用 F4 切换。按 ← / → 选人，数字 1 / 2 / 3 选一级、六级、十六级，空格开局。一级用 Ctrl 加 Q / W / E / R 学技能。

**取舍**　双方裸装，单屏像素画面，双方各 3 近战、1 远程，共享半人马先行者与可汗。清空后可以继续交战。连续出兵、商店和两个旧野营保留在原模式。

**验收**　F9 同预设重开，F10 换英雄重开，K 暂停并查看 14 项实测。完整吃到一波经验应得 227，被反补一个近战兵后得 185，再平分先行者的经验可到 205 升二。参见[验收记录和差异](../../docs/frontline/first-wave-683d.md)与[操作录像](../../build/FirstWave-683d/first-wave.mp4)。

## 原有连续对局

在 Godot 4.8 中打开 `scenes/frontline/main.tscn`，按 F6 单独运行场景。工程原来的主入口保持不变。[试玩说明](../../build/EmberFront-v5/试玩说明.md) 包含操作、出装和示例截图。

## 对战规则在何处修改

先打开 [DOTA 数据管理](../../data/dota/README.md)。英雄、装备、兵线和经济使用 `data/dota/game` 中的 JSON。改动后在工程根目录执行 `python tools/dota/manage.py build`，再执行 `python tools/dota/manage.py check`。生成的 `hero_data.gd`、`forge_data.gd` 和 `lane_data.gd` 会随场景加载。

| 文件 | 负责内容 |
| --- | --- |
| [first_wave.gd](first_wave.gd)、[opening_checks.gd](opening_checks.gd) | 首波规则、预设、半人马及 K 面板的独立实测 |
| [opening_art.gd](opening_art.gd) | 影魔、火女、两只半人马的姿势帧和技能图标 |
| [abilities.gd](abilities.gd) | 技能点分组、各级威力、施法目标、距离、前摇、耗蓝和冷却 |
| [battle.gd](battle.gd) | 每秒 60 步的模拟、转身、出手、命中、视野、兵线、仇恨、经济、复活和胜负 |
| [rival.gd](rival.gd) | 电脑决策、加点、对线和撤退。双方共用战斗与交易结算 |
| [lane_rules.gd](lane_rules.gd) | 兵种成长、正反补、死亡与买活 |
| [shop.gd](shop.gd) 与 [forge_data.gd](forge_data.gd) | 装备、合成树、补差价、出售和推荐购买顺序 |
| [main.gd](main.gd)、[hud.gd](hud.gd)、[shop_panel.gd](shop_panel.gd) | 输入、暂停、预览和交易界面 |
| [actors.gd](actors.gd)、[effects.gd](effects.gd) | 动作、弹道和落点预警 |

## 平衡回归

[地图筛选和字段对照](../../docs/frontline/opendota-683d.md)说明了本轮的依据、脚本与提示冲突以及单路换算。[数据测试](tests/reference_test.gd)使用[提取的字段](../../data/dota/reference/6.83d/opendota-683d.json)检查属性成长、射程、技能各级参数、材料价格、弹道及兵线。这些参考数据只用于测试，Windows 独立版不打包地图和脚本。

术士光阵从抬手起显示虚线预警，0.45 秒后出手，再过 0.50 秒判定半径 65.7 像素的落点。越早看到虚线并转身移动，越有机会走出范围。测试覆盖了移动取消、出手前不扣蓝、站在原地被命中、看到可见预警后侧移躲避和对手不能预读光标。

对局测试的玩家指令来自 [match_pilot.gd](tests/match_pilot.gd)，录像复用同一份指令逻辑。该脚本只用于测试，不进入独立版。自动对局可以检查能否取胜，不能推断真人对战的胜率。

## 运行测试与导出

在工程根目录用 PowerShell 执行以下命令。替换 Godot 路径即可切换本机安装位置。

```powershell
$engine = 'D:\SOFTWARE\Godot_v4.8-stable_win64_console.exe'
foreach ($test in 'reference_test','integration_683d_test','lane_rules_test','battle_test','rival_test','shop_test','ui_test','first_wave_test','opening_ui_test') {
    & $engine --headless --path . --script "res://scenes/frontline/tests/$test.gd"
    if ($LASTEXITCODE -ne 0) { throw "$test failed" }
}
```

`first_wave_demo.gd`、`duel_demo.gd` 和 `showcase.gd` 按每秒 30 帧运行，`match_demo.gd` 按每秒 10 帧运行。以下命令分别录制首波演示和原模式整局，输出原速 AVI。

```powershell
& $engine --path . --windowed --rendering-method gl_compatibility --resolution 1280x720 --fixed-fps 30 --write-movie "$env:TEMP\first-wave.avi" --script res://scenes/frontline/tests/first_wave_demo.gd
& $engine --path . --windowed --rendering-method gl_compatibility --resolution 1280x720 --fixed-fps 10 --write-movie "$env:TEMP\frontline-match.avi" --script res://scenes/frontline/tests/match_demo.gd
```

安装相同版本的 Godot Windows 导出模板后，运行以下命令生成内置资源的独立可执行文件。脚本只更新 exe，说明、录像、截图和压缩包单独维护。

```powershell
& .\scenes\wave_trial\package.ps1 -FirstWave -Godot $engine
& .\scenes\wave_trial\package.ps1 -Frontline -Godot $engine
```
