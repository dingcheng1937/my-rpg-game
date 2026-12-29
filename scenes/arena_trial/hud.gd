extends Node2D
## 1280 × 720 canvas. The rehearsal uses the same enemy positions as combat.
const ITEMS = preload("res://scenes/frontline/forge_data.gd").ITEMS
const Lane = preload("res://scenes/frontline/lane_data.gd")
const Encounters = preload("res://scenes/arena_trial/encounters.gd")
const PORTRAIT = preload("res://Sprites/Actor/Characters/NinjaMageOrange/Faceset.png")
const WARDEN = preload("res://Sprites/Actor/Characters/KnightGold/Faceset.png")
const POTIONS := [
	preload("res://Sprites/Items/Potion/LifePot.png"),
	preload("res://Sprites/Items/Potion/WaterPot.png"),
]
const COIN = preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Money.png")
const CREST = preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Guard.png")
const FACES := {
	"guard":preload("res://Sprites/Actor/Characters/Knight/Faceset.png"),
	"healer":preload("res://Sprites/Actor/Characters/Shaman/Faceset.png"),
	"sniper":preload("res://Sprites/Actor/Characters/Hunter/Faceset.png"),
	"caster":preload("res://Sprites/Actor/Characters/SorcererBlack/Faceset.png"),
	"boss":preload("res://Sprites/Actor/Boss/GiantRedSamurai/Faceset.png"),
}
const ROLES := {
	"guard":["近战  ·  占领祭坛","进圈阻止夺点，眩晕也能暂停进度。"],
	"healer":["引导  ·  治疗友军","优先集火治疗者，或用眩晕打断治疗。"],
	"sniper":["物理  ·  锁定狙击","出手前借石柱遮断射线，魔免无法挡枪。"],
	"caster":["魔法  ·  全场爆发","集火或用 W 打断，也可以提前开启魔免。"],
	"boss":["重击  ·  范围伤害","远离落锤范围，或在读条结束前眩晕首领。"]
}
const INK := Color("08131d")
const PANEL := Color("122531")
const INNER := Color("1b333e")
const HAIR := Color("3a555c")
const GOLD := Color("f4c77c")
const TRIM := Color("9d8156")
const PAPER := Color("fff1d5")
const TEXT := Color("e5efeb")
const SUB := Color("a1bbc0")
const TEAL := Color("74e3c5")
const RED := Color("ff907a")
const SKY := Color("96cafe")
const HELP := [
	["选择英雄", "首波开战前按 H 切换英雄。整备时按 Q、W、E、R 分配技能点。"],
	["移动与追击", "右键点敌人追击并普攻。右键点地改为移动，S 停步，Tab 切换目标。"],
	["手动施法", "按技能键预览，左键确认。Esc 取消，右键取消并执行移动或追击。"],
	["英雄技能", "Q 选方向，W 点地眩晕，E 为被动，R 点选敌人。读条结束前眩晕可打断。"],
	["走位与掩体", "石柱挡住尚未出手的直射攻击，无法阻止已离弦的箭和全场魔法。"],
	["祭坛争夺", "敌方夺点者独占祭坛累计 8 秒即失守。进圈、眩晕或集火他。"],
	["战利品", "掉落自动收入背包。波间按 B 选配方、补差合成、换装和出售。"],
	["使用装备", "六格装备提供属性。悬停查看实际收益，前两格的主动装备按 1、2 使用。"],
	["过关补给", "清场回复生命和法力上限的 30%。每过 3 波补充两种药剂各 1 瓶。"],
	["使用药剂", "整备或战斗中按 3 恢复生命、4 恢复法力，每瓶回复 30%，共享 8 秒冷却。"],
	["通关条件", "守住祭坛并清光敌人。第 15 波后可带装备继续无尽挑战。"]
]
var game
var b
var l
var buttons: Array = []
var font := SystemFont.new()
var bold := SystemFont.new()
var _tip: Array = []

func _ready() -> void:
	font.font_names = PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC","SimHei"])
	bold.font_names = font.font_names
	bold.font_weight = 700
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func action_at(point: Vector2) -> Array:
	for j in range(buttons.size()-1,-1,-1):
		if buttons[j][0].has_point(point): return [buttons[j][1], buttons[j][2]]
	return []

func _hit(rect: Rect2, action: String, index := -1) -> bool:
	buttons.append([rect,action,index])
	return rect.has_point(game.cursor)

func _label(s: String, x: float, y: float, size := 16, color := TEXT, center := false, heavy := false, limit := 0.0) -> void:
	var f := bold if heavy else font
	var width := f.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	if limit > 0 and width > limit:
		size = maxi(12,floori(size*limit/width))
		width = f.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
		while width > limit and s.length() > 2:
			s = s.left(-2) + "…"
			width = f.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	var p := Vector2(x - (width * 0.5 if center else 0.0),y+(f.get_ascent(size)-f.get_descent(size))*0.5).round()
	draw_string(f,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)

func _wrap(s: String, max_w: float, size: int, separator := "") -> PackedStringArray:
	var lines := PackedStringArray()
	var line := ""
	for part in s.split(separator,false):
		var next := part if line.is_empty() else line+separator+part
		if font.get_string_size(next,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x > max_w:
			lines.append(line)
			next = part
		line = next
	if not line.is_empty(): lines.append(line)
	return lines

func _cut(r: Rect2, color: Color, v := 5) -> void:
	var p := r.position
	var q := r.end
	draw_colored_polygon(PackedVector2Array([p+Vector2(v,0),Vector2(q.x-v,p.y),Vector2(q.x,p.y+v),
		q-Vector2(0,v),q-Vector2(v,0),Vector2(p.x+v,q.y),Vector2(p.x,q.y-v),p+Vector2(0,v)]),color)

func _panel(r: Rect2, color := PANEL, edge := HAIR) -> void:
	_cut(Rect2(r.position+Vector2(0,4),r.size),Color("02091390"),8)
	_cut(r,INK,8)
	_cut(r.grow(-2),edge,7)
	_cut(r.grow(-3),color,6)
	draw_rect(Rect2(r.position.x+9,r.position.y+3,r.size.x-18,2),Color("ffffff0f"))

func _gem(p: Vector2, s: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([p+Vector2.UP*s,p+Vector2.RIGHT*s,p+Vector2.DOWN*s,p+Vector2.LEFT*s]),color)

func _icon(tex: Texture2D, x: float, y: float, side: float, tint := Color.WHITE) -> void:
	draw_texture_rect(tex,Rect2(x,y,side,side),false,tint)

func _button(r: Rect2, s: String, action: String, primary := false, size := 16) -> void:
	var over := _hit(r,action)
	var p := r.get_center()
	if primary:
		_panel(r,Color("ffe1a3") if over else Color("efbb68"),PAPER if over else GOLD)
		draw_rect(Rect2(r.position.x+6,r.end.y-7,r.size.x-12,4),Color("b67238"))
		draw_rect(Rect2(r.position.x+6,r.position.y+3,r.size.x-12,2),Color("ffe8a7"))
	else:
		_panel(r,Color("274551") if over else INNER,GOLD if over else HAIR)
	_label(s,p.x,p.y-1,size,INK if primary else (GOLD if over else TEXT),true,primary,r.size.x-12)

func _draw() -> void:
	if not game or game.battle == null: return
	b = game.battle
	l = game.loadout
	buttons.clear()
	_tip = []
	_top()
	_bottom()
	if b.phase == "ready": _prepare()
	elif b.phase == "fight": _fight()
	if game.screen != "":
		draw_rect(Rect2(0,0,1280,720),Color("030911b9"))
		buttons.clear()
		match game.screen:
			"help","book": _guide()
			"pause","confirm": _pause()
			_: _result()
		return
	if game.toast_left > 0:
		var y := 509 if b.phase == "ready" else 515
		_panel(Rect2(402,y-19,476,38),INK,TRIM)
		_label(game.toast,640,y,16,GOLD,true,false,451)
	if not _tip.is_empty(): _tooltip()

func _top() -> void:
	draw_rect(Rect2(0,0,1280,73),INK)
	draw_rect(Rect2(0,0,1280,69),Color("11232f"))
	draw_rect(Rect2(0,68,1280,2),TRIM)
	_icon(CREST,19,11,46)
	_label("烬林 · 守誓",76,33,24,PAPER,false,true)
	draw_rect(Rect2(228,17,1,36),HAIR)
	_label("无尽" if b.wave>15 else "波次",252,34,15,SUB)
	_label("%02d"%b.wave,297,33,27,GOLD,false,true)
	if b.wave <= 15: _label("/ 15",335,36,16,SUB)
	var base: int = 1 if b.wave <= 15 else 16+floori((b.wave-16)/15.0)*15
	for i in 15:
		var n: int = base+i
		var c := Vector2(402+i*27,34)
		if i < 14: draw_line(c,c+Vector2(27,0),TEAL if game.cleared>=n else HAIR,2)
		var boss: bool = n%5 == 0
		var elite: bool = n%5 == 3
		var col := TEAL if game.cleared>=n else (GOLD if n==b.wave else (TRIM if boss or elite else HAIR))
		_gem(c,12 if boss else 8 if elite else 6,INK)
		_gem(c,10 if boss else 6 if elite else 4,col)
		if boss: _gem(c,5,INK)
		if n == b.wave:
			_gem(c+Vector2(0,-16),4,GOLD)
			_gem(c+Vector2(0,16),4,GOLD)
	_icon(COIN,825,19,30)
	_label("%d"%l.gold,861,34,20,GOLD,false,true,80)
	_button(Rect2(948,14,95,41),"图鉴  G","book")
	_button(Rect2(1050,14,91,41),"帮助 F1","help")
	_button(Rect2(1148,14,111,41),"取消  Esc" if game.aim_slot>=0 else "暂停  Esc","back")

func _bar(rect: Rect2, value: float, maximum: float, col: Color, prefix: String) -> void:
	draw_rect(rect,INK)
	var w := (rect.size.x-4)*clampf(value/maxf(1,maximum),0,1)
	draw_rect(Rect2(rect.position+Vector2(2,2),Vector2(w,rect.size.y-4)),col)
	draw_rect(Rect2(rect.position+Vector2(2,2),Vector2(w,2)),Color("ffffff38"))
	_label(prefix,rect.position.x+8,rect.get_center().y,13,TEXT)
	_label("%d / %d" % [maxi(0,ceili(value)),ceili(maximum)],rect.get_center().x+12,rect.get_center().y-1,14,Color.WHITE,true,true)

func _bottom() -> void:
	draw_rect(Rect2(0,583,1280,137),INK)
	draw_rect(Rect2(0,585,1280,135),PANEL)
	draw_rect(Rect2(0,585,1280,2),TRIM)
	_panel(Rect2(18,601,88,88),INNER,TRIM)
	_icon(WARDEN if l.melee else PORTRAIT,24,607,76)
	_label("Lv. %d"%l.level,62,703,15,GOLD,true,true)
	_label(b.hero.name,119,608,18,PAPER,false,true,96)
	_label("攻击 %d   护甲 %.1f"%[roundi(l.stats.dmg),l.stats.armor],221,609,14,SUB,false,false,142)
	_bar(Rect2(118,626,244,23),b.hero.hp,b.hero.max_hp,Color("228568"),"生命")
	_bar(Rect2(118,651,244,23),b.hero.mp,b.hero.max_mp,Color("30669c"),"法力")
	var levels: Array = Lane.EXPERIENCE.total_xp
	var exp := "经验   %d / %d" % [l.xp,levels[l.level]] if l.level<Lane.MAX_LEVEL else "已满级"
	_label(exp,120,696,14,SUB)
	_label("移速 %d"%l.stats.speed,294,696,14,SUB)
	draw_rect(Rect2(383,600,1,104),HAIR)
	var ready: bool = b.phase=="ready"
	var heading := "技能加点    剩余 %d 点" % l.points if ready and l.points>0 else "英雄技能"
	_label(heading,406,605,15,GOLD if ready and l.points>0 else SUB,false,true)
	if not ready and b.hero.get("stacks",0)>0:
		_label("余烬 × %d"%b.hero.stacks,662,605,14,GOLD)
	if ready and l.points>0: _label("点击 + 学习",667,605,13,TEAL)
	for i in 4: _skill_slot(i,ready)
	draw_rect(Rect2(778,600,1,104),HAIR)
	_label("装备",800,605,15,SUB,false,true)
	_label("悬停查看属性收益",851,605,13,SUB)
	for i in 6: _item_slot(i)
	for i in 2: _potion_slot(i)
	if ready:
		_button(Rect2(1129,657,133,48),"商店 B  ·  %d 件"%l.bag.size(),"gear",false,15)
	else:
		_label("战斗时间",1195,665,13,SUB,true)
		_label("%02d:%02d"%[floori(b.clock/60.0),int(b.clock)%60],1195,690,21,GOLD,true,true)
	_label("主动  1 / 2",851,698,13,GOLD,true)
	_label("被动属性持续生效",1011,698,13,SUB,true)

func _skill_slot(i: int, ready: bool) -> void:
	var spell: Dictionary = b.abilities()[i]
	var rank: int = l.ranks[i]
	var learn: bool = ready and l.can_upgrade(i)
	var x := 408+i*91
	var r := Rect2(x,623,68,60)
	var over := _hit(Rect2(x-4,618,77,94),"skill",i)
	var aiming: bool = not ready and game.aim_slot == i
	_panel(r,Color("274a4a") if learn or over or aiming else INK,TEAL if aiming else (GOLD if learn or over else HAIR))
	_icon(spell.icon,x+10,629,48,Color.WHITE if rank>0 or learn else Color("677987"))
	if b.hero.cd[i]>0:
		draw_rect(r.grow(-4),Color("06101ec7"))
		_label("%.1f"%b.hero.cd[i],x+34,655,18,PAPER,true,true)
	draw_rect(Rect2(x-2,620,22,21),INK)
	_label("QWER"[i],x+9,630,15,PAPER,true,true)
	if learn:
		_cut(Rect2(x+51,618,24,24),GOLD,3)
		_label("+",x+63,628,22,INK,true,true)
	for j in (3 if i==3 else 4):
		draw_rect(Rect2(x+7+14*j,675,11,4),GOLD if rank>j else HAIR)
	_label(spell.name,x+34,699,15,TEAL if learn or aiming else (TEXT if rank else SUB),true)
	if over:
		var desc: String = spell.desc
		if not l.melee and i == 0: desc = "向选定方向放出逐渐变窄的火浪，沿途每名敌人只受一次伤害。"
		if not l.melee and i == 1: desc = "点选阵心。抬手 0.45 秒，再过 0.5 秒眩晕阵内敌人，打断读条。"
		var values := "耗蓝 %d   冷却 %.1f 秒   伤害 %d"%[b.cost(i),b.delay(i),b.power(i)]
		if i == 2:
			values = "被动技能    普攻吸血 %d%%"%b.power(i) if l.melee else "被动技能    每层攻速 +%d"%b.power(i)
		if learn: desc += "  点击或按 %s 升级。"%("QWER"[i])
		elif ready and rank < spell.power.size():
			var need: int = ([6,11,16] if i==3 else [1,3,5,7])[rank]
			desc += "  下一级需要英雄 %d 级和 1 技能点。"%need
		_tip = ["%s   ·   等级 %d" % [spell.name,rank],values,desc]

func _item_slot(i: int) -> void:
	var x := 800+i*54
	var r := Rect2(x,627,50,52)
	var index: int = l.gear[i]
	var over := _hit(r,"item",i)
	_panel(r,INNER if over else INK,GOLD if over else (TRIM if i<2 else HAIR))
	if index < 0:
		_label(str(i+1) if i<2 else "·",x+25,652,17,TRIM if i<2 else HAIR,true,true)
		if over: _tip = ["空装备栏","前两格可主动使用","整备时打开背包商店，将物品放到这里。"]
		return
	var item: Dictionary = ITEMS[index]
	_icon(item.icon,x+5,633,40)
	if l.item_cd(i)>0:
		draw_rect(r.grow(-4),Color("06101ec7"))
		_label(str(ceili(l.item_cd(i))),x+25,653,17,PAPER,true,true)
	if index==179: _label(str(l.charges(i)),x+40,666,14,PAPER,true,true)
	if over:
		var desc: String = item.desc
		if index == 30 and l.melee: desc = desc.replace("强化术士大招","碎阵锤溅射提升至 100%")
		_tip=[item.name,"%d 金   ·   装备栏 %d"%[item.price,i+1],desc,l.item_effect(i)]

func _potion_slot(i: int) -> void:
	var x := 1129+i*69
	var r := Rect2(x,600,64,48)
	var count: int = l.potions[i]
	var over := _hit(r,"potion",i)
	var color := RED if i==0 else SKY
	_panel(r,INNER if over else INK,GOLD if over else (color if count>0 else HAIR))
	draw_texture_rect(POTIONS[i],Rect2(x+19,608,27,33),false,Color.WHITE if count>0 else SUB)
	if b.potion_cd>0:
		draw_rect(r.grow(-4),Color("06101ed9"))
		_label("%.1f"%b.potion_cd,x+32,624,15,PAPER,true,true)
	_label(str(i+3),x+11,614,14,color,true,true)
	_label(str(count),x+52,633,14,TEXT if count>0 else SUB,true,true,18)
	if over:
		var what := "生命" if i==0 else "法力"
		var amount: float = (b.hero.max_hp if i==0 else b.hero.max_mp) * l.POTION_FRACTION
		_tip = [what+"药剂    × %d"%count,"按 %d 回复 %d 点%s（上限的 30%%）"%[i+3,roundi(amount),what],
			"整备或战斗中可用，两种药剂共享 8 秒冷却。商店可补购，每过 3 波各获 1 瓶。"]

func _prepare() -> void:
	_panel(Rect2(22,95,310,459),Color("0d202bf6"),TRIM)
	var stage := "首领战" if b.info.boss else ("精英战" if b.info.elite else ("争夺战" if b.info.altar else "遭遇战"))
	_gem(Vector2(53,128),6,GOLD)
	_label("战前整备",70,127,16,GOLD,false,true)
	_label(stage,263,127,14,RED if b.info.boss else TEAL,true,true)
	_label(b.info.name,45,165,26,PAPER,false,true,264)
	draw_rect(Rect2(46,192,258,1),HAIR)
	var n: int = b.enemies.size()
	var stride := mini(52,floori(269.0/n))
	var side := mini(46,stride-3)
	for i in n:
		var u: Dictionary = b.enemies[i]
		var x := 47+i*stride
		var mid := x+side*0.5
		var hot := _hit(Rect2(x,207,stride,75),"focus",u.id)
		var locked: bool = u.id == b.target_id
		_panel(Rect2(x,255-side,side,side),INNER,GOLD if locked or hot else (TRIM if u.grade in ["boss","elite"] else HAIR))
		_icon(FACES[u.kind],x+4,259-side,side-8)
		_label(u.name,mid,269,12 if n==7 else 13,GOLD if locked else TEXT,true,false,stride-1)
		if locked: _gem(Vector2(mid,253-side),5,GOLD)
		if hot: _enemy_tip(u)
	_label("出招顺序",46,304,14,SUB)
	_label(b.info.order,46,330,16,RED,false,true,263)
	var lines := _wrap(b.info.hint,260,16)
	for i in lines.size(): _label(lines[i],46,368+i*22,16)
	draw_rect(Rect2(46,410,258,1),HAIR)
	var loot := "散件 + 成装" if b.info.boss else ("两档散件" if b.info.elite else "基础散件")
	_label("清场奖励",46,435,14,SUB)
	_label("%d 金  ·  %s"%[game.Loadout.payout(b.wave).gold,loot],145,435,15,GOLD,false,false,164)
	_button(Rect2(42,463,269,68),"开始战斗    Space","go",true,20)
	var card := Rect2(888,293,365,82)
	if b.wave==1:
		var over := _hit(card,"hero")
		_panel(card,INNER if over else Color("0c1e29f7"),GOLD if over else TRIM)
		_panel(Rect2(902,305,58,58),INK,TRIM)
		_icon(PORTRAIT if l.melee else WARDEN,907,310,48)
		_label("烬林术士" if l.melee else "铁誓卫士",975,320,18,PAPER,false,true)
		_label("远程  ·  智力" if l.melee else "近战  ·  力量",975,348,14,TEAL)
		_button(Rect2(1094,311,143,46),"切换英雄   H","hero")
		if over: _tip = ["首波开战前可切换","保留装备、金币和已分配的技能等级。","术士擅长远程施法与控场，卫士能跃入敌阵、挥斩并通过普攻恢复生命。"]
	elif game.cleared>0:
		_panel(card,Color("0c1e29f7"),TRIM)
		_label(game.reward_line,909,315,16,TEAL,false,true,236)
		if game.cleared%3==0:
			_label("药剂各 +1",1195,315,14,GOLD,true,true)
		else:
			_label("回复 30%",1195,315,14,GOLD,true,true)
		var x := 909
		for drop in game.drops:
			_icon(ITEMS[drop].icon,x,334,27)
			_label(ITEMS[drop].name,x+31,347,15,PAPER,false,false,120)
			x+=160
	var reminder := "过关回复 30% 生命与法力    ·    按 B 整备    ·    空格开战"
	if b.wave==1:
		reminder = "点选敌人预设集火    ·    按 B 买装备    ·    空格开战"
		if l.gear.count(-1)==6:
			reminder = "按 B 购买并装备%s    ·    点击治疗者预设集火"%("赤岩护腕" if l.melee else "静泉挂坠")
	if b.target_id>=0:
		reminder = "已锁定  "+b.enemy(b.target_id).name+"    ·    右键追击    ·    技能键瞄准"
	if l.points>0:
		reminder = "先点亮下方技能    ·    可分配 %d 点"%l.points
		if b.wave==1: reminder = "开战前先学一招    ·    推荐 W %s打断治疗"%b.abilities()[1].name
	_panel(Rect2(405,534,470,39),Color("08131de8"),HAIR)
	_label(reminder,640,553,16,GOLD if l.points>0 else TEXT,true,false,440)
	if game.field.hover_id>=0 and game.cursor.x>340:
		var u: Dictionary = b.enemy(game.field.hover_id)
		if not u.is_empty(): _enemy_tip(u)

func _enemy_tip(u: Dictionary) -> void:
	var type_name := "精英 · " if u.grade=="elite" else ""
	var role: Array = ROLES[u.kind]
	_tip = [type_name+u.name+"    生命 %d / %d"%[u.hp,u.max_hp],role[0]+"   ·   点击锁定",role[1]]

func _fight() -> void:
	var u: Dictionary = b.enemy(b.target_id)
	if not u.is_empty():
		_panel(Rect2(14,83,300,43),Color("08131de9"),TRIM)
		_label(("追击   " if b.chasing else "锁定   ")+u.name,30,104,15,GOLD,false,true)
		_label("%d / %d"%[maxi(0,ceili(u.hp)),u.max_hp],125,104,15,TEXT,false,false,91)
		var hint: String = b.target_hint()
		if b.chasing and not hint.is_empty():
			hint = "绕过石柱" if hint=="石柱遮挡" else "接近目标"
		_label(hint,263,104,13,TEAL if b.chasing else RED,true,false,83)
	if b.hero.immune>0 or b.hero.drum>0:
		_panel(Rect2(1033,85,222,41),INK,TRIM)
		var status := "法术免疫  %.1f 秒"%b.hero.immune if b.hero.immune>0 else "行军加速  %.1f 秒"%b.hero.drum
		_label(status,1144,105,16,GOLD,true,true)
	if game.aim_slot>=0:
		var slot: int = game.aim_slot
		var error: String = b.aim_error(slot,game.cursor,game.field.hover_id)
		var prompt: String = ["选择方向","选择落点","","选择敌人"][slot]
		if not error.is_empty(): prompt = error
		_panel(Rect2(351,544,578,33),Color("07161ef5"),TRIM)
		_label("%s  ·  %s    |    左键施放    右键取消并下令    Esc 取消"%[b.abilities()[slot].name,prompt],
			640,560,14,TEAL if error.is_empty() else RED,true,false,550)
	elif b.wave<=2:
		_panel(Rect2(351,544,578,33),Color("07161eda"),HAIR)
		_label("右键点地移动，点敌人追击    ·    按 Q W R 瞄准，左键施放    ·    S 停步",640,560,14,TEXT,true)

func _tooltip() -> void:
	var x: float = clampf(game.cursor.x - 170.0,18,897)
	var desc := _wrap(_tip[2],328,15)
	var benefits := _wrap(_tip[3],328,15,"  ") if _tip.size()>3 else PackedStringArray()
	var height := 93+21*(desc.size()+benefits.size())
	if not benefits.is_empty(): height+=34
	var y := 569.0-height if game.cursor.y >= 585 else clampf(game.cursor.y+33,90,569-height)
	_panel(Rect2(x,y,364,height),Color("0a1822fc"),TRIM)
	_label(_tip[0],x+18,y+24,18,GOLD,false,true,327)
	_label(_tip[1],x+18,y+53,15,TEAL,false,false,327)
	var row := y+83
	for s in desc:
		_label(s,x+18,row,15,TEXT)
		row+=21
	if not benefits.is_empty():
		draw_rect(Rect2(x+18,row-2,328,1),HAIR)
		_label("此装备实际贡献",x+18,row+14,14,GOLD,false,true)
		row+=34
		for s in benefits:
			_label(s,x+18,row,15,TEXT)
			row+=21

func _guide() -> void:
	_panel(Rect2(234,83,812,552),PANEL,TRIM)
	var book: bool = game.screen == "book"
	_label("敌情图鉴" if book else "作战手册",278,129,27,PAPER,false,true)
	_label("最高通过 %d 波   ·   %s"%[game.best,"已通关" if game.won_before else "尚未通关"],1000-116,130,16,GOLD,true)
	draw_rect(Rect2(277,159,726,1),HAIR)
	if book:
		var i := 0
		for kind in ROLES:
			var y := 202+i*71
			var known: bool = game.discovered.has(kind)
			if known:
				_icon(FACES[kind],280,y-22,45)
				_label(Encounters.NAMES[kind],340,y,17,PAPER,false,true)
				_label(ROLES[kind][0],434,y,15,TEAL)
				_label(ROLES[kind][1],613,y,15,TEXT,false,false,397)
			else:
				_gem(Vector2(303,y),10,HAIR)
				_label("尚未遭遇",340,y,16,SUB)
				_label("进入战斗后记录该敌人的情报",613,y,15,SUB)
			draw_rect(Rect2(279,y+34,723,1),HAIR)
			i += 1
	else:
		for i in HELP.size():
			var y := 185+33*i
			_label(HELP[i][0],277,y,16,GOLD,false,true)
			_label(HELP[i][1],397,y,16,TEXT,false,false,616)
	_label("记录跨局保留，英雄与装备每局重新开始。",279,578,15,SUB)
	_button(Rect2(788,551,212,54),"返回    Esc","back",true,18)

func _pause() -> void:
	var confirm: bool = game.screen=="confirm"
	_panel(Rect2(395,157,490,403),PANEL,TRIM)
	_label("放弃本局？" if confirm else "战术暂停",640,214,29,PAPER,true,true)
	_label("本局等级、金币和装备将重置" if confirm else "第 %d 波   ·   %s"%[b.wave,b.info.name],640,259,17,SUB,true)
	if confirm:
		_button(Rect2(437,324,406,62),"取消    Esc","back",true,19)
		_button(Rect2(437,406,406,55),"确认重新开始","restart")
		return
	_button(Rect2(436,296,408,60),"返回游戏    Esc","back",true,19)
	_button(Rect2(436,372,199,44),"作战手册    F1","help")
	_button(Rect2(645,372,199,44),"敌情图鉴    G","book")
	_button(Rect2(436,424,199,44),"音效    %s    M"%("关" if game.muted else "开"),"sound")
	_button(Rect2(645,424,199,44),"切换全屏    F11","screen")
	_button(Rect2(436,477,408,45),"重新开始","restart")

func _result() -> void:
	var victory: bool = game.screen=="victory"
	var lost: bool = game.screen=="lost"
	var title := "守誓成功" if victory else ("挑战结束" if lost else "凯旋而归")
	var accent := RED if lost and game.cleared<15 else GOLD
	_panel(Rect2(323,130,634,460),PANEL,TRIM)
	_gem(Vector2(640,170),10,accent)
	_gem(Vector2(640,170),5,INK)
	_label(title,640,221,35,PAPER,true,true)
	var note := "已通关 15 波，携带全部装备继续挑战，或就此结算。"
	if lost: note = ("通关已保留   ·   " if game.cleared>=15 else "")+b.last_event
	elif not victory: note = "你守住了祭坛，通关记录已保存。"
	_label(note,640,276,17,accent,true,false,578)
	draw_rect(Rect2(372,310,536,1),HAIR)
	var data := [str(game.cleared),str(game.kills),str(l.level),"%02d:%02d"%[floori(game.seconds/60),int(game.seconds)%60]]
	for i in 4:
		var x := 430+140*i
		_label(["通过波数","击败敌人","英雄等级","战斗时间"][i],x,346,15,SUB,true)
		_label(data[i],x,384,25,TEAL,true,true)
	if lost:
		var danger := ""
		for source in b.damage_taken:
			if b.damage_taken[source] > b.damage_taken.get(danger,0.0): danger = source
		var advice: String = b.info.hint
		if b.capture >= b.CAPTURE_LIMIT: advice = "夺点达到 8 秒。躲避狙击后及时回到圈内。"
		elif danger == "魔法爆发": advice = "咒术伤害最高。保留 W 打断，或在魔爆前开启玄金护符。"
		elif danger == "物理狙击": advice = "狙击伤害最高。保持遮挡，等狙击读条结束再离开掩体。"
		elif b.wave == 1: advice = "试试先装备%s，看到治疗读条后按 W，左键点治疗者脚下。"%("赤岩护腕" if l.melee else "静泉挂坠")
		_label(advice,640,423,15,SUB,true,false,548)
	elif not game.drops.is_empty():
		var loot := PackedStringArray()
		for index in game.drops: loot.append(ITEMS[index].name)
		_label("决战战利品    " + "   ·   ".join(loot),640,423,15,GOLD,true)
	if victory:
		_button(Rect2(367,448,224,66),"结算离场","summary")
		_button(Rect2(604,448,309,66),"继续无尽    Space","go",true,19)
	else:
		_button(Rect2(367,448,224,66),"敌情图鉴    G","book")
		_button(Rect2(604,448,309,66),"重新挑战    Space","go",true,19)
	_label("最高通过 %d 波"%game.best,640,551,15,SUB,true)
