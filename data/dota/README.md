# DOTA 数据管理

[城镇训练场与八组实测](../../scenes/hero_lab/README.md) · [对战场景与测试](../../scenes/frontline/README.md) · [版本清单](manifest.json) · [地图用途与归档位置](../../docs/frontline/dota-map-catalog.md) · [112 名英雄跨版本对照](catalog/dota-heroes-26-vs-683d.csv)

单路对局以 **OpenDotA 6.83d Open Ver 0.1** 为基准。修改当前玩法用 `game/`，核对地图记录用 `reference/`，查文件和英雄编号用 `catalog/`。首波对线支持影魔和火女。[单人对照](../../tools/dota/practice/README.md) 可用本机原图测试全部 112 名英雄。[技能表](catalog/hero-skills-683d.json) 按 6.83d 学习面板顺序记录 448 个技能入口。

## 查数据

在 `my-rpg-game` 工程根目录运行。日常使用只需 Python 3.10 或更新版本，无需安装 Warcraft 或下载地图。

```powershell
python tools/dota/manage.py find 影魔
python tools/dota/manage.py find 火女
python tools/dota/manage.py find A01F
python tools/dota/manage.py find 神杖
```

可按英雄中英文名、技能名、商店名称、别名、物品索引或配方成品名检索。输入 6.83d 物体编号可直接查看对应的地图字段。编号区分大小写。

| 角色 | 6.83d 编号 | 中文版编号 | 工程角色 | 技能组与 6.83d 入口 |
| --- | --- | --- | --- | --- |
| 影魔 | `Nfir` | `Nfir` | `wind_hunter` | 三重岚 `A0EY`，蓄羽 `A0BR`，破甲风 `A0FU`，千羽散 `A29J` |
| 秀逗魔导士（火女） | `H004` | `Hapm` | `ninja_mage` | 炎潮 `A01F`，烬光阵 `A027`，余烬 `A18X`，霆火 `A01P` |

CSV 分别保留两版原始技能顺序。影魔的 `uhab` 列表从 `A0FU` 开始，游戏首个技能是 `A0EY`。请按清单里的 `playable` 和技能行为对应，避免按列号配对。三段距离、被动辅助对象在同一个技能组内分列。

[首波对线](../../docs/frontline/first-wave-683d.md)显示影魔和火女的原名。影压按地图 `Shadowraze_OnSpellEffect` 的顺序使用 `A0EY / A0FH / A0F0`，分别对应 200 / 450 / 700。相同耗蓝和冷却的另一项 `A0EZ` 仍保留在原始物体表。英雄掷骰、半人马、仇恨与昼夜视野集中在 [game/lane.json](game/lane.json) 的 `opening` 段。

## 改对战参数

| 编辑文件 | 内容 | 自动生成到 `scenes/frontline/` |
| --- | --- | --- |
| [game/heroes.json](game/heroes.json) | 属性成长、普攻、转身、技能目标、各级数值、前后摇和被动参数 | [hero_data.gd](../../scenes/frontline/hero_data.gd) |
| [game/items.json](game/items.json) | 192 项物品的价格、属性、材料、分类、图标和检索别名 | [forge_data.gd](../../scenes/frontline/forge_data.gd) |
| [game/lane.json](game/lane.json) | 出兵、成长、经验、正反补、金钱、死亡、买活、建筑、野怪和基地回复 | [lane_data.gd](../../scenes/frontline/lane_data.gd) |

1. 修改对应 JSON。时间以秒计，地图距离按 `scale` 换算，带 `_px` 的距离直接使用场景像素。装备 `index` 从 0 起算，`parts` 逐个列出材料索引，重复材料保留重复索引。保持原有 `id` 和索引稳定。
2. 执行下面两条命令，然后重新运行场景。生成器会先验证三张表，按需更新对应脚本。将 JSON 和生成脚本一起纳入版本管理。
3. 需要核对实际操作、伤害和对局结果时运行[场景回归测试](../../scenes/frontline/README.md)。独立 exe 需要重新导出才会包含改动。

```powershell
python tools/dota/manage.py build
python tools/dota/manage.py check
```

`check` 只读检查来源、参考文件摘要、酒馆和技能顺序、合成成品映射、对战表结构及脚本同步。它允许有意调整平衡。独立的 [reference_test.gd](../../scenes/frontline/tests/reference_test.gd) 继续用版本快照验证关键数值。新增技能机制或主动道具效果，还需在 [battle.gd](../../scenes/frontline/battle.gd) 等脚本中实现。

修改[管理工具](../../tools/dota/manage.py)后，用 `python -m unittest discover -s tools/dota` 检查缺少地图、索引错位、脚本过期和按需生成等场景。

## 核对版本和来源

| 数据 | 范围及用途 |
| --- | --- |
| [6.83d 单位](reference/6.83d/units.json) · [技能](reference/6.83d/abilities.json) · [物品](reference/6.83d/items.json) | 1,923 个单位、4,374 个技能、997 个物品对象。包含地图覆盖的数值和部分对象关联，`base` 为父对象。缺失的继承字段不能当作零。技能字段按等级分组，`0` 表示全局字段 |
| [合成规则](reference/6.83d/recipes.json) · [配方归并说明](../../docs/frontline/recipes-683d.md) | 按源码顺序保存 92 条规则，`shop_id` 与 `shop_index` 指向 82 种成品。含补充次数和仅供查阅的特殊配方。另有 6 种项目原有合成品，共 88 种 |
| [6.83d 回归快照](reference/6.83d/opendota-683d.json) · [技能说明](../../docs/frontline/opendota-683d.md) · [兵线与经济](../../docs/frontline/lanes-683d.md) | 两名英雄的重点数值、装备样本和单路规则来源 |
| [OpenObjects 2.6.3311](reference/openobjects-2.6/openobjects-26.json) · [中文对照说明](../../docs/frontline/openobjects-26.md) | 中文名称、酒馆、历史数值和配方核对 |
| [DotA War 6.80](reference/dotawar-6.80/dotawar-680.json) · [历史记录](../../docs/frontline/dotawar-680.md) | 早期改版记录，仅供回查 |

[地图目录](catalog/maps.json) 登记外部合集 13 张地图和 4 个配套文件的相对路径、大小、SHA-256 及项目副本位置。外部合集位于 `D:\Projects\Warcraft\Work\Maps\未加密Dota合集`。工程本地 `sources/` 保留 6.83d、中文 2.6.3311 两张常用地图以及中文图的 W3O、WTG、WCT，其余 11 张地图保留在原归档。

原始文件由 Git 忽略。换机器后可根据目录中的 `archive_path` 将需要的文件复制到相应 `local_copy` 位置。默认检查已有副本，附加 `--sources` 要求 5 个副本齐全。Godot 通过预加载使用生成脚本，`.gdignore` 让编辑器跳过资料和工具目录。

```powershell
python tools/dota/manage.py check --sources
python tools/dota/extract.py --check
```

第二条命令仅在复核地图时需要，依赖本地 6.83d 地图和可选的 `mpyq`。它读取 W3U、W3A、W3T，并逐表比对。使用 `extract.py --write` 可从已核验的地图重建这三张表。配方按[固定版本的源码定义](../../docs/frontline/recipes-683d.md)单独维护。更换基准时先保留旧版本，核实新来源后再在 [manifest.json](manifest.json) 登记版本、数量、角色映射和参考文件摘要。摘要按 UTF-8 文件原始字节计算，先把 CRLF 统一为 LF，保留已有 BOM。
