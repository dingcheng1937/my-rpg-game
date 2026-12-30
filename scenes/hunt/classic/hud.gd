extends "res://scenes/hunt/hud.gd"
## The normal field HUD and inventory remain usable underneath every modal.
const A = preload("res://scenes/hunt/classic/arsenal.gd")
const CORAL := Color("ff997e")
const HINTS := [
	["右键 / A / S", "移动或追击。A 攻击移动。S 停下，离手前可取消攻击或施法。"],
	["Q W E R / T", "四个主动位。左键确认，Esc 取消。T 切换快速施法。"],
	["按住空格", "查看影压方向与距离。影压按脚下箭头直接施放，无需左键。"],
	["升级 / 换牌", "按 1、2、3 选一张。Shift 加数字换一张新技能，每局一次。"],
	["技能库  K", "脱战 6 秒后可换装。点技能再按目标键。右键卸下，保留冷却。"],
	["F / B / C", "靠近开箱、背包、商店。装备按 1 2 Z X V N，药剂按 3 和 4。"],
	["F7 / F8", "重开至影魔或火女追兵练习，预设等级和装备，不计生存纪录。"],
	["F9 / F10", "同种子重试，或换上一位英雄重开。F11 全屏，M 音效。"],
	["返回选人", "点击重新开始。选人页 F3 切换 683、55、104 或随机局，F4 切换三英雄模式。"]
]


func _mode_name() -> String:
	return "追猎练习  %d" % b.training if b.training>0 else "追猎   6.83d"


func _portrait() -> void:
	_icon(l.portrait_override(),26,604,72)
	draw_rect(Rect2(25,682,74,2),GOLD)


func _departure() -> void:
	_panel(Rect2(22,77,414,489),DEEP,TRIM)
	_label("荒野追猎",44,111,25,PAPER,false,true)
	_label("6.83d",157,113,16,GOLD,false,true)
	_label("最佳  "+_clock(game.best),315,113,14,SUB)
	var trial: bool = game.run_seed==game.TRIAL_SEED
	var roster: Array = l.roster()
	for i in roster.size():
		var p: Dictionary = Profiles.ALL[roster[i]]
		var compact := i>=2
		var rect := Rect2(44+(i-2)*126,243,118,58) if compact else Rect2(44+i*190,133,180,101)
		var selected: bool = game.hero_index==i
		var over := _hit(rect,"hero",i)
		var tint := GOLD if selected else (TEAL if over else HAIR)
		_panel(rect,Color("393126") if selected else INNER,tint)
		var x := rect.position.x
		if compact:
			_icon(A.portrait_for(p),x+4,253,38)
			_label(p.name,x+47,267,15,PAPER if selected else TEXT,false,true)
			_label(Profiles.ATTRIBUTES[p.stats.primary],x+47,288,13,GOLD if selected else SUB)
		else:
			_icon(A.portrait_for(p),x+8,146,74)
			_label(p.name,x+94,164,21,PAPER if selected else TEXT,false,true)
			_label(Profiles.ATTRIBUTES[p.stats.primary],x+95,190,14,GOLD if selected else SUB)
			_label(p.clue,x+95,215,14,TEXT)
		if selected:
			draw_rect(Rect2(x+9,rect.end.y-3,rect.size.x-18,2),tint)
			_gem(Vector2(rect.get_center().x,rect.position.y),4,tint)
	_label("H 换人",44,327,14,TEAL,false,true)
	_label("攻击 %s    射程 %d    抬手 %.2f 秒" % [l.attack_text(),l.stats.range,l.stats.attack_point],109,327,15,PAPER,false,false,305)
	var tip := "升级三选一，可混搭四主动、两被动。"
	if game.run_seed==55: tip = "右上清盾卫升二，右下可拉半人马。"
	if game.run_seed==104: tip = "留意营地旁的狙击手，瞄准锁定后向侧面走。"
	if trial: tip = l.profile.tip
	_label(tip,44,357,15,TEAL,false,false,373)
	_button(Rect2(44,382,178,44),"03:00  影魔追兵   F7","wave_one",false,15)
	_button(Rect2(234,382,180,44),"06:00  火女追兵   F8","wave_two",false,15)
	_button(Rect2(44,437,178,42),"试玩种子 683   F3" if trial else "种子 %d    F3" % game.run_seed,"seed",false,14)
	_button(Rect2(234,437,180,42),"三英雄追猎   F4","mode",false,14)
	_button(Rect2(44,493,149,51),"快速施法  T" if game.quick_cast else "手动施法  T","quick",false,15)
	_button(Rect2(204,493,210,51),"出发    空格","go",true,18)


func _start_tip() -> String:
	if l.slots[0]<0: return "右键追击    ·    K 技能库    ·    F 开箱    ·    S 停止"
	if l.slots[0]==A.RAZE: return "右键追击    ·    空格看朝向    ·    Q 近 / W 中 / E 远"
	return "右键追击    ·    Q %s    ·    F 开箱    ·    S 停止" % l.skill_rows[l.slots[0]].name if game.quick_cast else "右键追击    ·    Q 瞄准，左键施放    ·    F 开箱"


func _prompts() -> void:
	super()
	if b.training>0 and b.nearest_chest().is_empty() and game.item_slot<0 and game.aim_slot<0:
		_cut(Rect2(414,538,452,31),DEEP)
		_label("练习不计纪录     ·     1 黑皇杖     ·     F9 重试     ·     F10 换人",640,553,14,PAPER,true)


func _threat() -> void:
	var u: Dictionary = b.enemy(game.field.hover_id)
	if u.is_empty() or game.item_slot>=0 or game.aim_slot>=0: return
	if not u.has("hero_id") and not u.has("neutral"):
		super()
		return
	var hero: bool = u.has("hero_id")
	var x := 18 if game.field.map_rect.position.x>640 else 922
	_panel(Rect2(x,79,340,229 if hero else 140),DEEP,HUNTER if hero else TRIM)
	_label("Lv.%d  %s" % [u.level,u.name],x+18,104,18,PAPER,false,true)
	_label("生命   %d / %d" % [ceili(u.hp),ceili(u.max_hp)],x+178,104,14,TEAL)
	_label("攻击 %s   护甲 %.1f   法力 %d / %d" % [u.build.attack_text() if hero else str(roundi(u.dmg)),u.armor-u.get("aura_loss",0),ceili(u.mp),ceili(u.max_mp)],x+18,135,15,TEXT)
	if not hero:
		var khan: bool = u.kind=="khan"
		_label("践踏  ·  抬手 0.50 秒，离开红圈" if khan else "先行者  ·  近身攻击",x+18,168,15,GOLD,false,true)
		_label("击败可得 119 经验" if khan else "击败可得 41 经验",x+18,195,14,SUB)
		return
	_label(u.hero_skill,x+18,166,15,GOLD,false,true,300)
	_label(u.hero_tip,x+18,193,14,TEAL)
	draw_rect(Rect2(x+18,210,300,1),HAIR)
	for i in u.record.gear.size():
		var item: int = u.record.gear[i]
		var col: int = i%3
		var y := 222+38*floori(i/3.0)
		_icon(Loot.icon(item),x+16+col*103,y,27)
		_label(Loot.title(item),x+47+col*103,y+13,13,TEXT,false,false,70)


func _kind(id: int) -> String:
	var source := "烬林" if id in l.profile.get("variants",[]) else A.origin(id)
	return source+"  ·  "+super(id)


func _bar_text(id: int, title: String) -> String:
	return "魂 %d" % l.souls if id==A.SOUL else title


func _amount(id: int, rank: int) -> String:
	if id==A.SOUL: return "灵魂上限  "+_stat(id,rank)
	if id==A.AURA: return "降低护甲  "+_stat(id,rank)
	if id==A.NOVA: return "每道伤害  "+_stat(id,rank)
	return super(id,rank)


func _pair_hint(id: int, rank: int) -> String:
	match id:
		A.RAZE,A.MIDDLE,A.FAR: return "施放靠朝向，按住空格预览"
		A.NOVA: return "空魂时只削弱，不发射魂线" if not l.souls else "已收 %d 魂  ·  主动释放 %d 道" % [l.souls,A.Skills.opening_blades(l.souls,false)]
		A.SOUL: return "卸下会清空已收和在途的魂"
		Book.EMBERS: return "影压、龙破斩等施法均可叠层"
		Book.SEAL: return "昏迷期间可接影压或龙破斩"
	return super(id,rank)


func _swap_hint(id: int, slot: int) -> String:
	if l.fits_slot(id,slot):
		if id==l.slots[slot]: return "已装在此处"
		if l.slots[slot]==A.SOUL and not id in l.slots: return "卸下支配死灵，清空已收和在途的魂"
		if id==A.NOVA and l.souls==0: return "当前空魂，只削弱敌人。装支配死灵收魂后可造成伤害"
	return super(id,slot)


func _equip_header(id: int, passive: bool) -> void:
	if id not in A.RAZES:
		super(id,passive)
		if id==A.NOVA and l.souls==0:
			_label("当前空魂，只能削弱敌人",640,338,14,CORAL,true)
		return
	_label("学会影压   ·   选择一段立即装配",640,190,23,PAPER,true,true)
	for i in 3:
		var skill: int = A.RAZES[i]
		var row: Dictionary = l.skill_rows[skill]
		var x := 356+194*i
		var rect := Rect2(x,219,180,64)
		var hot := _hit(rect,"select_skill",skill)
		var selected := skill==id
		_panel(rect,Color("422f26") if selected else INNER,GOLD if selected else (TEAL if hot else HAIR))
		_icon(row.icon,x+11,229,44)
		_label(row.name,x+68,239,17,PAPER,false,true)
		_label("距离 %d" % [200,450,700][i],x+68,263,14,GOLD if selected else SUB)
	_label("← → 选距离，按 Q / W / E / R 装配。其余两段已收入 K 技能库。",640,316,16,TEAL,true)


func _overlay() -> void:
	if game.screen=="pause":
		_panel(Rect2(266,72,748,576),DEEP,TRIM)
		_label("追猎暂停",310,123,28,PAPER,false,true)
		_label("%s  ·  种子 %d  ·  %s" % [b.hero.name,game.run_seed,"练习" if b.training else "生存"],655,124,16,GOLD)
		for i in HINTS.size():
			var y := 179+i*41
			draw_rect(Rect2(310,y-20,663,1),HAIR)
			_label(HINTS[i][0],310,y,15,GOLD,false,true)
			_label(HINTS[i][1],465,y,15,TEXT,false,false,507)
		_button(Rect2(309,559,293,53),"重新开始","restart")
		_button(Rect2(619,559,354,53),"继续狩猎    Esc","go",true)
	elif game.screen in ["lost","won"]:
		_panel(Rect2(306,136,668,448),DEEP,TRIM)
		_label("练习结束" if b.training else "狩猎结束",640,193,30,PAPER,true,true)
		_label("%s    ·    %s    ·    种子 %d" % [b.hero.name,_clock(b.clock),game.run_seed],640,250,20,GOLD,true)
		_label("等级 %d     击杀 %d     队长 %d     追兵英雄 %d" % [l.level,b.kills,b.captain_kills,b.boss_kills],640,301,17,TEXT,true)
		_label("本次练习不计生存纪录" if b.training else "最佳生存  "+_clock(game.best),640,345,16,SUB,true)
		_label(b.last_event,640,388,16,CORAL,true,false,564)
		_button(Rect2(359,445,266,52),"换人重开    F10","swap")
		_button(Rect2(649,445,270,52),"同局重试    F9","retry",true)
		_button(Rect2(500,514,280,43),"返回选人    空格","restart")
	else: super()
