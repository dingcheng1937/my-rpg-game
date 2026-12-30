# 普通盾卫 · 制作与回改

[打开美术看板](index.html) · [项目美术规范](../README.md)

**交付版本 r2**　《烬林·荒野追猎》主模式的普通盾卫穿青钢甲、戴宽檐盔、系短红巾。队长、其他职业和其他模式保持原造型。先在战斗尺寸看清盔沿、盾牌和冲锋方向，再放大检查像素。赤铜版只供对照。

## 从原画到战斗

| 工序 | 文件与做法 | 验收 |
| --- | --- | --- |
| 定造型 | 用图像生成工具创作[原画](concept.png)，挑出盔沿、面缝、方肩和短巾四个特征。 | 缩小后先看到横向轮廓，能与细长的游侠分开。 |
| 画零件 | 按 [Emberwood 01](../Emberwood.gpl) 逐像素重绘[零件](parts.json)。句点透明，其他字符对应色键。 | 保留小面积铜色与亮眼，轮廓连续。 |
| 组帧 | 运行下文的 `--write` 可生成分层图 `guard.generated.psd`。自下而上是 Boots 鞋、Tail 巾尾、Plate 胸甲、Arms 双臂、Cowl 领巾、Helm 盔。脚底定在每格 (8,16)。 | 行走交替落脚和抬脚，落地时肩下沉 1 像素。攻击时站稳、举臂。 |
| 出图 | 透明母图 `atlas.png` 为 64×96，单格 16×16，列顺序为下、上、左、右，左向镜像右向。首行[待机](../../../Sprites/Hunt/Guard/Idle.png)，中间四行[行走](../../../Sprites/Hunt/Guard/Walk.png)，末行[攻击](../../../Sprites/Hunt/Guard/Attack.png)。 | 对照八倍放大图 `proof.png`。每个方向共 6 姿势，脚底贴齐，无半透明毛边。 |
| 实机合成 | 身体走帧，盾、选中轮廓、冲锋指示和受击闪白沿用程序绘制。遮罩取新图透明通道。 | 在 1280×720 下检查前后遮挡、脚滑、闪白边界和攻击方向。冲锋预警 0.95 秒，第 57 个 60 Hz 模拟步起冲。 |
| 改色复测 | 比较青钢与赤铜样张。只把 c 从 #4E7984 换成 #916147，d 从 #81B5AE 换成 #D79A5A。 | 三张运行图均有变化，透明通道逐像素相同。固定同一镜头，比较钢甲在土路与草地上的辨识度。 |

## 下次怎样改

**选一条源文件路径。** 美术源文件包解压后，双击 `design/hunt/guard/index.html` 可以浏览看板。改图和切图可以在独立美术包的 `EmberHunt-Guard-Art` 目录或完整游戏工程根目录执行。使用 PowerShell 7，将首行改为本机的 Godot 4.8 控制台程序路径。

```powershell
$godot = 'D:\SOFTWARE\Godot_v4.8-stable_win64_console.exe'
$art = 'res://tools/hunt/guard_art.gd'
& $godot --headless --path . --script $art
```

1. **改部件或色板**　编辑 `parts.json` 或 `../Emberwood.gpl`，保留色键。姿势和部件偏移在 `tools/hunt/guard_art.gd` 的 `_pose`。执行下列命令重建 PSD、母图、放大图和三张游戏 PNG，随后单独生成赤铜样张到 `build/guard-art-qa/recolor/`。

```powershell
& $godot --headless --path . --script $art -- --write
& $godot --headless --path . --script $art -- --recolor
```

2. **直接绘制**　先按上文运行 `--write`，把 `guard.generated.psd` 另存为工作副本。画完导出整张 64×96 透明 RGBA PNG 到 `design/hunt/guard/edit.png`，关闭自动裁切和抗锯齿。运行下列切图命令。它只更新三张运行图，保留原 PSD 和母图。

```powershell
& $godot --headless --path . --script $art -- --from-png
```

不带选项的命令只读校验。存在 `edit.png` 时，以它为准并阻止 `--write` 和 `--recolor`。回到部件路径前，把手绘 PSD 与 PNG 成对归档，移走 `edit.png`，再运行 `--write`。

看板直接读取三张游戏 PNG。生成的分层图、母图、放大图及实机样张只在本地保存。点击“载入本地样张”可多选青钢截图 `charge.png`、赤铜截图 `charge-ochre.png`、实机录像 `charge.mp4` 和赤铜图集 `recolor.png`。后者可从 `build/guard-art-qa/recolor/atlas.png` 复制并改名。刷新页面后需重新选择。

## 怎么复验

以下步骤需要完整的游戏工程。若在独立美术包中改稿，将三张 PNG 同步到原工程的 `Sprites/Hunt/Guard/`，同时同步选用的源文件与色板。保留原工程的 `project.godot` 和导入设置。

在 Godot 编辑器中等待导入完成。打开 `scenes/hunt/main.tscn` 按 F6。按 H 选英雄、空格出发，右键前往右上方的 1 级营地。找青钢盔红巾的盾卫，看见橙色冲锋带时右键侧移，按 Q 瞄准、左键反击。

```powershell
# 程序检查与同机位截图
$test = 'res://scenes/hunt/tests/guard_art_test.gd'
& $godot --headless --path . --script $test
& $godot --path . --rendering-method gl_compatibility --windowed --resolution 1280x720 --script $test -- --preview
# 录制 180 帧无声战斗，输出到 build/guard-art-qa/clip/
& $godot --path . --rendering-method gl_compatibility --windowed --resolution 1280x720 --script res://scenes/hunt/tests/guard_art_clip.gd
# 下一次打包使用未占用的修订号
pwsh -NoProfile -File .\scenes\wave_trial\package.ps1 -GuardArt -GuardRevision 3
```

截图在 `build/guard-art-qa/`。依次看待机、四步走、转身、预警、突进和受击。录像由脚本摆位和控制游侠，盾卫由战斗 AI 驱动。未通过时，脚滑先查每格脚底和动作偏移，闪白溢出先查透明通道与遮罩，冲锋错位先核对朝向和事件帧。

**本次记录**　Godot 4.8，图形模式 68 项检查通过，完整回归 21/21 组通过。r1 与 r2 的逐局和成长数据相同。PSD 合成图解码后与母图像素一致，尚未在 Photoshop 内试编。Windows r2 在本机独立目录解压启动，验证了三张贴图加载。场景、盾牌和界面复用原项目内容。对外发布前仍需核对整包素材授权，并让陌生玩家独立试跑，记录能否认出普通兵、看懂冲锋和完成侧移。
