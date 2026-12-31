# 6.83d 单人对照

本机用项目归档的 OpenDotA 6.83d Open Ver 0.1 跑技能。单人练习沿用地图的选人注册、加点、物品、施法和伤害处理。练习脚本只布置场景、提供测试指令、观察事件。练习副本在本机生成。仓库不提交地图、地图脚本、客户端、编辑器或编译产物。

## 在本机启用

需要本地归档原图、已安装的 Warcraft III 1.27a、YDWE 1.32.13 的 StormLib 和 pjass、Windows .NET Framework 4 的 x86 C# 编译器，以及 [数值提取工具](../../../data/dota/README.md) 使用的 Python 包 mpyq。在工程根目录执行以下命令。若安装位置与 `build.py` 的默认值不同，可用 `--editor` 指定 YDWE 根目录、`--player` 指定 War3.exe。

```powershell
python tools/dota/manage.py check --sources
python tools/dota/practice/build.py --all
& .\build\HeroLab-683d\Reference.exe H004 6
```

第二条生成本机专用启动器。它绑定已校验的原图和本机客户端路径，重装或移动后要重新生成。默认检查四种不同选人和加点方式，`--all` 还会逐个生成全体英雄满级副本，回读脚本并用 pjass 编译，检查非法英雄、越级及同名文件保护。编译通过只证明选人和脚本可生成，技能效果仍需进场实测。

最后一条将 6 级火女带到半人马面前。加载完成按任意键。末尾加 `--manual` 可以自己加点。等级支持 1 到 25，自动方案优先学齐四招，未用点数保留。地卜师和祈求者按各自的学习等级处理。切换英雄前请退出客户端。仅生成副本可在等级后加 `--build-only`，该模式只写启动器旁的文件。

客户端直接加载短路径 `Maps\D1Lab\D1Try.w3x`。每次启动只更新这个副本和校验文件，若同名文件没有配套校验或已被手动修改会停止。原件位于 `data/dota/sources`，启动前校验 SHA-256。不要分发编译好的本机启动器或练习地图。

## 进图测试

| 在单人聊天框输入 | 效果 |
| --- | --- |
| `-near`、`-lab`、`-far` | 站距 200、450、700，回满血蓝、重置冷却、清零靶子伤害计数并拦住英雄对靶子的普攻 |
| `-auto` | 开启普攻。法球、暴击、攻击触发类技能可用这个开关 |
| `-souls` | 已学支配死灵的影魔在空魂和本级满魂之间切换 |
| `-scepter` | 有空物品栏时拿一把神杖 |
| `-home` | 回到己方泉水，恢复普攻，便于买装备或测试兵线 |

日志记录从施法开始到技能生效事件的间隔、事件前后的魔法值、靶子每次实际受伤和累计伤害。场上所有来源的伤害都计入累计，按来源名和序号区分。持续施法、召唤物、第二段技能有各自的事件。重置站位不会清除所有持续状态，需从完全空白状态比较时重新进图。

[技能次序](../../../data/dota/catalog/hero-skills-683d.json) 按学习面板排列，并与地图原始 `uhab` 集合交叉检查。对照表保留两种版本原始排列。地穴刺客的 `A1H5` 在 6.83d 中为法力燃烧，影魔以影压作为技能组名。

## 核对 Godot 名册

运行 Godot 只需要已生成的[名册](../../../scenes/hero_lab/roster_data.gd)。更新原图、加点顺序或技能表后，在同一台构建机执行 `python tools/dota/practice/catalog.py`。它从原图读取技能键位和英雄别名，通过 YDWE 的单位与技能基础表补齐继承的数值，按地图脚本处理变体精灵入场扣除的 2,000 生命。学习对象与实际施法对象不同时分别记录。该数据不包含人物模型和原图脚本。

```powershell
python tools/dota/practice/catalog.py --check
godot --headless --path . --script res://scenes/hero_lab/tests/test_book.gd
```

名册测试检查所有英雄每级可学技能、技能消耗表长度、阵营和搜索索引，并用原图面板抽查。面板按整点属性计算，神杖提供全属性各 10 点、生命 200 和魔法 150。实战中的临时效果和换形由各自的战斗逻辑计算。

## 可选的本机图标

用带 BLP 支持的 Pillow 读取归档原图内的自定义图标，运行 `python tools/dota/practice/icons.py`。输出的 `build/HeroLab-683d/icons.bin` 包含 7 张头像、210 张技能图，供本机训练场直接使用。工具不读取客户端素材，构建包不内嵌这个文件。

生成启动器及图标后，执行 `godot --headless --path . --script res://scenes/hero_lab/tests/test_reference.gd -- --local` 可在不打开客户端的情况下测试本机集成。游戏只在玩家主动点原图实测时启动本机客户端。
