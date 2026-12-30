extends Node2D
## HUD is a separate layer. Only real button rectangles intercept a battlefield click.
const Data = preload("res://scenes/wave_trial/wave_data.gd")
const Abilities = preload("res://scenes/frontline/abilities.gd")
const Art = preload("res://scenes/frontline/opening_art.gd")
const Lane = preload("res://scenes/frontline/lane_rules.gd")
const Shop = preload("res://scenes/frontline/shop.gd")
const ShopPanel = preload("res://scenes/frontline/shop_panel.gd")
const COIN = preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Money.png")
const PORTAL = preload("res://Sprites/Ui/Skill Icon/Spell/Permutation.png")
const FLAG = preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Guard.png")
const INK := Color("09141e")
const BASE := Color("102431")
const LIFT := Color("1d3944")
const EDGE := Color("41606b")
const BRASS := Color("ae864e")
const GOLD := Color("ffcf77")
const IVORY := Color("fff2ce")
const TEXT := Color("e5f2ee")
const DIM := Color("a4c1c5")
const MINT := Color("5eedd2")
const BLUE := Color("89caff")
const RED := Color("ff9074")
const RIVAL_PLATE := Rect2(725,5,160,47)
var face := SystemFont.new()
var bold := SystemFont.new()
var game
var b
var shop_panel := ShopPanel.new()
var search := LineEdit.new()
var cast_labels := PackedStringArray()
var buttons: Array = []
var tip := ""
var tip_title := ""
var tip_x := 0.0

func reset_panels() -> void:
	shop_panel = ShopPanel.new()
	search.visible = false
	search.text = ""
	buttons.clear()

func _ready() -> void:
	game = get_parent()
	face.font_names = PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC","SimHei"])
	bold.font_names = face.font_names
	bold.font_weight = 700
	texture_filter = TEXTURE_FILTER_NEAREST
	search.visible = false
	search.position = ShopPanel.SEARCH.position
	search.size = ShopPanel.SEARCH.size
	search.placeholder_text = "搜索名称或属性    Ctrl + F"
	search.clear_button_enabled = true
	search.max_length = 32
	search.add_theme_font_override("font",face)
	search.add_theme_font_size_override("font_size",15)
	search.add_theme_color_override("font_color",IVORY)
	search.add_theme_color_override("font_placeholder_color",DIM)
	search.text_changed.connect(func(value): shop_panel.browse(shop_panel.category,value))
	add_child(search)

func _draw() -> void:
	b = game.sim
	if b == null: return
	cast_labels = game.casting_labels(b.hero_id)
	buttons.clear()
	tip = ""
	_top()
	_camps()
	_footer()
	match b.phase:
		"ready": _ready_bar()
		"fight": _fight()
		_: _end()
	if game.overlay != "":
		tip = ""
		buttons.clear()
		if game.overlay == "shop":
			draw_rect(Rect2(0,62,1280,658),Color("020b15ae"))
			shop_panel.paint(self)
		else:
			draw_rect(Rect2(0,0,1280,720),Color("020b15ae"))
			if game.overlay == "checks": _checks()
			else: _pause()
	if tip != "": _tooltip()
	if game.toast_left > 0 and tip == "" and game.overlay == "" and b.phase in ["ready","fight"]:
		_notice(game.toast,525 if b.phase == "fight" and _action_y() < 500 else 136)

func action_at(p: Vector2) -> Array:
	for i in range(buttons.size()-1,-1,-1):
		var entry: Array = buttons[i]
		if entry[0].has_point(p): return [entry[1],entry[2]]
	return []

func _hot(r: Rect2, action: String, i := -1) -> bool:
	buttons.append([r,action,i])
	return r.has_point(game.cursor)

func _text(s: String, x: float, y: float, size := 16, color := TEXT, center := false, strong := false) -> void:
	var f := bold if strong else face
	if center: x -= f.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x*0.5
	var p := Vector2(x,y+(f.get_ascent(size)-f.get_descent(size))*0.5).round()
	draw_string(f,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)

func _cut(r: Rect2, c: Color, n: float) -> void:
	var a := r.position
	var z := r.end
	draw_colored_polygon(PackedVector2Array([a+Vector2(n,0),Vector2(z.x-n,a.y),Vector2(z.x,a.y+n),
		z-Vector2(0,n),z-Vector2(n,0),Vector2(a.x+n,z.y),Vector2(a.x,z.y-n),a+Vector2(0,n)]),c)

func _panel(r: Rect2, fill := BASE, edge := EDGE, n := 7) -> void:
	_cut(Rect2(r.position+Vector2(0,3),r.size),Color("0310179e"),n)
	_cut(r,INK,n)
	_cut(r.grow(-2),edge,n-1)
	_cut(r.grow(-3),fill,n-2)
	draw_rect(Rect2(r.position.x+n,r.position.y+3,r.size.x-2*n,1),Color("ffffff16"))

func _diamond(p: Vector2, r: float, c: Color) -> void:
	draw_colored_polygon(PackedVector2Array([p+Vector2.UP*r,p+Vector2.RIGHT*r,p+Vector2.DOWN*r,p+Vector2.LEFT*r]),c)

func _icon(tex: Texture2D, x: float, y: float, width: float, tint := Color.WHITE) -> void:
	draw_texture_rect(tex,Rect2(x,y,width,width),false,tint)

func _button(r: Rect2, label: String, action: String, primary := false, size := 16, i := -1) -> void:
	var over := _hot(r,action,i)
	var fill := LIFT if over else BASE
	if primary: fill = Color("ffe094") if over else Color("f5bc57")
	_panel(r,fill,GOLD if over or primary else EDGE)
	if primary:
		draw_rect(Rect2(r.position.x+7,r.end.y-7,r.size.x-14,4),Color("c28334"))
		draw_rect(Rect2(r.position.x+7,r.position.y+3,r.size.x-14,2),IVORY)
	var p := r.get_center()
	_text(label,p.x,p.y-1,size,INK if primary else (GOLD if over else TEXT),true,primary)

func _bar(r: Rect2, ratio: float, c: Color, reverse := false) -> void:
	draw_rect(r.grow(2),Color("050e16"))
	draw_rect(r,Color("263d47"))
	var w := roundf(r.size.x*clampf(ratio,0,1))
	if w < 1: return
	var x := r.end.x-w if reverse else r.position.x
	draw_rect(Rect2(x,r.position.y,w,r.size.y),c.darkened(0.2))
	draw_rect(Rect2(x,r.position.y,w,ceilf(r.size.y*0.46)),c)
	draw_rect(Rect2(x,r.position.y,w,1),c.lightened(0.34))

func _clock() -> String:
	return "%02d:%02d" % [floori(b.clock/60.0),int(b.clock)%60]

func _watching_rival() -> bool:
	if game.overlay != "" or b.phase != "fight" or not b.visible_to(0,b.rival): return false
	return RIVAL_PLATE.has_point(game.cursor) or (game.hover.get("kind") == "hero" and game.hover.team == 1)

func _hero_plate(enemy: bool) -> void:
	var h: Dictionary = b.rival if enemy else b.hero
	var plate := RIVAL_PLATE if enemy else Rect2(395,5,160,47)
	var tint := RED if enemy else MINT
	var frame_x := plate.end.x-46 if enemy else plate.position.x
	var x := plate.position.x+52 if not enemy else plate.position.x+4
	var revive: float = b.rival_respawn if enemy else b.respawn_left
	var in_view: bool = not enemy or b.phase != "fight" or b.visible_to(0,h)
	var casting: bool = in_view and h.cast_slot >= 0 and revive <= 0 and h.stun <= 0
	var state: String = b.rival_state if enemy else "击败对手  %d" % b.duel_kills
	if b.phase == "ready":
		_hot(plate,"hero",game.HEROES.find(h.hero_id))
		state = "电脑对手" if enemy else "我方英雄"
	elif not in_view:
		state = "视野外"
	elif revive > 0:
		state = "复活  %.1f 秒" % revive
	elif h.stun > 0:
		state = "眩晕  %.1f 秒" % h.stun
	elif not enemy and b.recall_left > 0:
		state = "正在回城"
	elif casting:
		var label: String = h.book[h.cast_slot].name
		state = label + ("  准备" if h.cast_left < 0 else "  %.2fs" % h.cast_left)
	elif h.immune > 0:
		state = "魔免  %.1fs" % h.immune
	elif h.slow > 0:
		state = "减攻减速  %.1fs" % h.slow
	elif enemy:
		state = "对手  ·  " + state
	_panel(Rect2(frame_x,6,46,46),INK,GOLD if enemy and _watching_rival() else tint,5)
	_icon(_face(h.hero_id),frame_x+4,10,38,Color("727784") if revive > 0 or not in_view else Color.WHITE)
	_text(_name(h.hero_id),x,13,14,IVORY,false,true)
	if in_view: _text("Lv.%d" % h.level,x+85,13,13,GOLD,true)
	_bar(Rect2(x,23,103,5),h.hp/h.max_hp if in_view else 0.0,Color("df654e") if enemy else Color("20bb9b"))
	_bar(Rect2(x,31,103,4),h.mp/h.max_mp if in_view else 0.0,Color("508edb"))
	_text(state,x+51,45,13,GOLD if casting else (tint if in_view else DIM),true,true)
	if casting and h.cast_left >= 0: _bar(Rect2(frame_x+4,45,38,3),h.cast_progress,GOLD)

func _face(id: String) -> Texture2D:
	return Art.sprite(id) if b.first_wave else Data.HEROES[id].tex.face

func _name(id: String) -> String:
	return Abilities.TITLES[id] if b.first_wave else Data.HEROES[id].name

func _top() -> void:
	draw_rect(Rect2(0,0,1280,61),INK)
	draw_rect(Rect2(0,3,1280,54),BASE)
	draw_rect(Rect2(0,57,1280,2),BRASS)
	# Twin lozenges and a spark form the crest of the grove.
	var p := Vector2(32,30)
	_diamond(p,22,BRASS)
	_diamond(p,19,INK)
	_diamond(p,14,MINT)
	_diamond(p,10,Color("16696e"))
	_diamond(p,5,IVORY)
	_text("首 波 对 线" if b.first_wave else "烬 林 前 线",64,29,21,GOLD,false,true)
	for t in 2:
		var c := MINT if t == 0 else RED
		var x := 207 if t == 0 else 900
		var core: Dictionary = b.cores[t]
		var tower: Dictionary = b.towers[t]
		var name_label := "我方核心" if t == 0 else "敌方核心"
		_text(name_label,x,16,15,c,false,true)
		_text("塔  %d%%" % ceili(tower.hp*100/tower.max_hp) if tower.hp>0 else "塔已破",x+135,16,14,GOLD if tower.hp>0 else RED,true)
		_bar(Rect2(x,29,165,19),core.hp/core.max_hp,Color("127c70") if t==0 else Color("ad4036"),t==0)
		_text("%d / %d" % [ceili(core.hp),core.max_hp],x+82,38,14,Color.WHITE,true,true)
		_hero_plate(t == 1)
	_panel(Rect2(565,1,150,68),INK,BRASS,10)
	_text(_clock(),640,21,22,IVORY,true,true)
	var wave_label := "第 %d 波   ·   %ds" % [b.wave,ceili(b.next_wave)]
	if b.first_wave: wave_label = "单波   ·   日间" if b.is_day() else "单波   ·   夜间"
	_text(wave_label,640,48,14,DIM,true)
	_button(Rect2(1080,10,80,39),"静音 M" if not game.muted else "有声 M","mute",false,14)
	_button(Rect2(1168,10,96,39),"帮助  F1","pause",false,15)

func _camps() -> void:
	if b.first_wave:
		var visible: bool = b.visible_at(0,b.CAMP)
		var remaining := 0
		for u in b.units:
			if u.team == 2 and u.seen and u.hp > 0: remaining += 1
		var state := "暂未发现" if visible else "视野外"
		if remaining > 0: state = "可见 %d" % remaining
		if b.observed_camp_deaths == 2: state = "已清空"
		_panel(Rect2(524,74,232,34),INK,BRASS,5)
		_diamond(Vector2(545,91),5,GOLD)
		_text("半人马营地",561,91,15,IVORY,false,true)
		_text(state,701,91,14,GOLD if visible or remaining > 0 else DIM,true)
		return
	for i in 2:
		var center: Vector2 = b.CAMP_POS[i]
		var x := center.x
		var t: float = b.camp_timers[i]
		var player_near: bool = b.hero.hp > 0 and b.hero.pos.distance_to(center) <= b.CAMP_RANGE
		var rival_near: bool = b.rival.hp > 0 and b.visible_to(0,b.rival) and b.rival.pos.distance_to(center) <= b.CAMP_RANGE
		var seen: bool = b.visible_at(0,center)
		# A neutral near the edge of the camp may be visible before its centre.
		if b.phase == "fight":
			if (player_near and b.hero.pos.y < 192) or (rival_near and b.rival.pos.y < 192):
				continue
			if t <= 0:
				var blocked := false
				for u in b.units:
					if u.camp != i or u.hp <= 0 or not b.visible_to(0,u): continue
					seen = true
					if (player_near or rival_near) and u.pos.y < (188 if i == 1 else 157):
						blocked = true
						break
				if blocked: continue
		var r := Rect2(x-91,76,182,35)
		if i == 1 and (b.siege_pending or b.rival_siege_pending):
			var enemy: bool = b.rival_siege_pending
			var wave: int = b.wave + 1
			if game.Battle.siege_wave(wave): wave += 1
			var tint := RED if enemy else MINT
			_panel(r,INK,tint,5)
			_icon(FLAG,x-81,82,22)
			_text("%s攻城车  ·  第 %d 波" % ["敌方" if enemy else "我方",wave],x+12,93,14,tint,true,true)
			continue
		var label := "发育" if i == 0 else "援军"
		var tint := GOLD
		if not seen:
			label = "视野外"
			tint = DIM
		elif t > 0:
			label = "%d 秒" % ceili(t)
			tint = DIM
		elif rival_near:
			label = "争夺中" if player_near else "敌方在场"
			tint = RED
		_panel(r,INK,EDGE if tint==DIM else (BRASS if i==0 else Color("bc93f4")),5)
		_icon(COIN if i==0 else FLAG,x-81,82,22,Color("989ea4") if tint==DIM else Color.WHITE)
		_text("水滴营地" if i==0 else "独眼哨所",x-51,93,15,TEXT)
		_text(label,x+50,93,14,tint,true,true)

func _attributes(h: Dictionary, x: int, y: int) -> void:
	_text("力量 %d" % h.strength,x,y,14,RED)
	_text("敏捷 %d" % h.agility,x+84,y,14,MINT)
	_text("智力 %d" % h.intelligence,x+168,y,14,BLUE)

func _resource(h: Dictionary) -> String:
	if h.hero_id == "wind_hunter":
		var label: String = "魂" if b.first_wave else Abilities.PLUMES.name
		return "%s %d/%d" % [label,h.souls,Abilities.CHARGE_LIMIT[h.ranks[1]-1]] if h.ranks[1] > 0 else label+" 0"
	return "%s %d/%d" % [h.book[2].name,h.stacks,Abilities.BURN_MAX]

func _resource_detail(h: Dictionary) -> String:
	if h.hero_id == "wind_hunter": return ("魂线 %d 道" if b.first_wave else "羽刃 %d 道") % b.blade_count(h.souls)
	return "%.1f 秒" % h.stack_left if h.stacks > 0 else "施法叠层"

func _death_burst(souls: int) -> String:
	if b.first_wave: return "当前阵亡可发 %d 道" % b.blade_count(souls,true)
	var loss: float = Abilities.CHARGE_DEATH_LOSS
	if loss > 0:
		var interval := Abilities.NOVA_PER_BLADE / loss
		if is_equal_approx(interval,roundf(interval)):
			return "阵亡时每 %d 羽发 1 道" % roundi(interval)
	return "当前阵亡可发 %d 道" % Abilities.blade_count(souls,true)

func _amount(value: float) -> String:
	return str(roundi(value)) if is_equal_approx(value,roundf(value)) else str(value)

func _percent(ratio: float) -> String:
	return _amount(ratio*100.0)+"%"

func _deny_limit() -> String:
	var ratio: float = Lane.Data.EXPERIENCE.creep_deny_ratio
	return "半血" if ratio == 0.5 else _percent(ratio)+" 血量"

func _footer() -> void:
	var h: Dictionary = b.hero
	draw_rect(Rect2(0,564,1280,156),INK)
	draw_rect(Rect2(0,568,1280,149),BASE)
	draw_rect(Rect2(0,566,1280,2),BRASS)
	for x in [395,858]:
		draw_rect(Rect2(x,585,1,115),EDGE)
		for y in [584,701]: _diamond(Vector2(x,y),4,BRASS)
	_panel(Rect2(18,587,100,104),INK,BRASS)
	_icon(_face(b.hero_id),24,593,88)
	_panel(Rect2(36,671,64,32),INK,BRASS,4)
	_text("Lv. %d" % h.level,68,686,16,GOLD,true,true)
	_text(_name(b.hero_id),134,585,18,IVORY,false,true)
	var armor: float = b.armor_of(h)
	var attack: float = h.dmg * (Abilities.NOVA_DAMAGE_FACTOR if h.slow > 0 else 1.0)
	if b.first_wave:
		var factor := Abilities.NOVA_DAMAGE_FACTOR if h.slow>0 else 1.0
		_text("攻击 %d–%d    护甲 %.1f" % [h.dmg_min*factor,h.dmg_max*factor,armor],196,586,14,RED if armor<h.armor or h.slow>0 else DIM)
	else:
		_text("攻击 %d   护甲 %.1f" % [attack,armor],229,586,14,RED if armor < h.armor or h.slow > 0 else DIM)
	_attributes(h,134,606)
	_bar(Rect2(135,620,238,18),h.hp/h.max_hp,Color("168c68"))
	_bar(Rect2(135,644,238,17),h.mp/h.max_mp,Color("2f75b1"))
	_text("%d  /  %d" % [ceili(h.hp),h.max_hp],254,629,14,Color.WHITE,true,true)
	_text("%d  /  %d" % [floori(h.mp),h.max_mp],254,652,14,Color.WHITE,true,true)
	var capped: bool = h.level>=game.Battle.MAX_LEVEL
	_bar(Rect2(135,669,238,5),1.0 if capped else float(b.xp)/b.xp_needed,GOLD)
	_text("已满级" if capped else "经验 %d / %d" % [b.xp,b.xp_needed],134,693,14,DIM)
	_text("正补 %d   反补 %d" % [h.last_hits,h.denies],311,693,14,DIM,true)
	if Rect2(18,587,100,116).has_point(game.cursor):
		tip_x = 134
		tip_title = _name(b.hero_id) + ("   ·   智力英雄" if Abilities.HEROES[b.hero_id].primary == "intel" else "   ·   敏捷英雄")
		tip = "攻击前摇 %.2f 秒    攻击间隔 %.2f 秒    射程 %d" % [h.attack_point,h.period,roundi(h.range/Abilities.SCALE)]
		tip += "\n移速 %d    回蓝 %.2f / 秒    法术增伤 %d%%" % [roundi(h.speed/Abilities.SCALE),h.regen,roundi((h.spell-1.0)*100)]
		if h.slow > 0:
			var effect := "减半" if Abilities.NOVA_DAMAGE_FACTOR == 0.5 else "降低 "+_percent(1.0-Abilities.NOVA_DAMAGE_FACTOR)
			tip += "\n普攻%s，移速降低 %s    剩余 %.1f 秒" % [effect,_percent(1.0-Abilities.NOVA_MOVE_FACTOR),h.slow]
	for i in 5: _skill_icon(i)
	_talents()
	if b.first_wave: _opening_controls()
	else: _gear()

func _skill_icon(i: int) -> void:
	var back := i == 4
	var x := 418 + i*88
	var r := Rect2(x,578,64,64)
	var s: Dictionary = {} if back else b.skill(i)
	var label: String = "回城" if back else s.name
	var key: String = "B" if back else cast_labels[i]
	var icon: Texture2D = PORTAL if back else s.icon
	if b.first_wave and not back: icon = Art.skill_icon(b.hero_id,i)
	var cd: float = b.recall_left if back else b.cooldowns[i]
	var hovered := _hot(r,"recall" if back else "skill",i)
	var active: bool = (not back and (game.aiming == i or b.hero.cast_slot == i)) or (back and cd>0)
	var locked: bool = not back and b.rank(b.hero,i) == 0 and b.phase != "ready"
	var tint := Color.WHITE
	if locked: tint = Color("626876")
	elif not back and b.hero.mp < b.cost(i): tint = Color("7aa0c2")
	_panel(r,INK,MINT if active else (GOLD if hovered else EDGE))
	_icon(icon,x+5,583,54,tint)
	if cd > 0:
		var height := 54.0 * clampf(cd/(game.Battle.RECALL_TIME if back else b.delay(i)),0,1)
		draw_rect(Rect2(x+5,637-height,54,height),Color("03101ad4"))
		_cut(Rect2(x+10,597,44,26),Color("081722da"),4)
		_text("%.1f" % cd if cd<10 else str(ceili(cd)),x+32,609,17,IVORY,true,true)
	_cut(Rect2(x-3,573,24,22),INK,4)
	_text(key,x+9,584,14,GOLD if back else IVORY,true,true)
	if not back and b.cost(i)>0:
		_cut(Rect2(x+31,622,32,18),INK,3)
		_text(str(b.cost(i)),x+47,631,13,RED if b.hero.mp < b.cost(i) else BLUE,true,true)
		if not locked and b.hero_id == "wind_hunter" and i == 3:
			_cut(Rect2(x+24,573,40,22),INK,4)
			_text("%d 道" % b.blade_count(b.hero.souls),x+44,584,13,MINT,true,true)
	if locked and i == 3:
		_cut(Rect2(x+8,597,48,24),INK,4)
		_text("Lv.%d" % b.next_level(b.hero,i),x+32,609,13,GOLD,true,true)
	_text(label,x+32,654,14,MINT if active else (DIM if locked else TEXT),true)
	if hovered:
		tip_x = x+32
		tip_title = label+"   ·   "+key
		if back:
			tip = "引导 %s 秒返回己方基地，受伤会中断。" % _amount(game.Battle.RECALL_TIME)
			return
		var rank: int = b.rank(b.hero,i)
		tip_title += "   ·   "+("等级 %d" % rank if rank > 0 else "尚未学习")
		tip = s.desc
		if s.target == "passive":
			tip += "\n每层增加 %d 攻速" % s.power[maxi(0,rank-1)]
			if rank > 0: tip += "    "+_resource(b.hero)+"    "+_resource_detail(b.hero)
		else:
			var damage := "每道伤害" if s.target == "self" else "伤害"
			tip += "\n%s %d    法力 %d    冷却 %.1f 秒    前摇 %.2f 秒" % [damage,b.power(i),b.cost(i),b.delay(i),s.windup]
			if s.target in ["ground","direction","enemy","facing"]: tip += "    距离 %d" % roundi(b.reach(i)/Abilities.SCALE)
			if s.target == "enemy" and b.inventory.has(Shop.SCEPTER): tip += "\n神杖强化    纯粹伤害，施法距离 %d" % roundi(b.reach(i)/Abilities.SCALE)
			if s.target == "self": tip += "\n"+_resource(b.hero)+"    "+_resource_detail(b.hero)+("    空魂仍能减攻减速，" if b.first_wave else "    无羽时仍能减攻减速，")+_death_burst(b.hero.souls)
			if b.hero.mp < b.cost(i): tip += "\n还缺 %d 点法力" % ceili(b.cost(i) - b.hero.mp)

# Learning and casting are separate commands. The ranger learns all three
# distances at once, leaving two training slots for the passive abilities.
func _talents() -> void:
	var h: Dictionary = b.hero
	var hunter: bool = b.hero_id == "wind_hunter"
	var available: bool = h.points > 0
	var learned: bool = h.ranks[1 if hunter else 2] > 0
	var value := "加点 %d" % h.points if available else _resource(h)
	var detail := _resource_detail(h) if learned else "尚未学习"
	if available: detail = _resource(h) if learned else "Ctrl 加点"
	_text(value,437,680,13,GOLD if available else MINT,true,true)
	_text(detail,437,698,12,DIM,true)
	for i in 4:
		var talent: Dictionary = b.talent(h,i)
		var key := OS.get_keycode_string(game.SKILL_KEYS[i])
		var rank: int = h.ranks[i]
		var allowed: bool = b.can_learn(h,i)
		var x := 478 + i*93
		var r := Rect2(x,668,90,41)
		var over := _hot(r,"learn",i)
		_panel(r,Color("443522") if allowed else (LIFT if over else INK),GOLD if over or allowed else EDGE,5)
		var name_label: String = talent.name
		var color := GOLD if allowed else (TEXT if rank>0 else DIM)
		_text(name_label,x+35 if allowed else x+45,681,13,color,true,true)
		var badge := Vector2(x+75,680)
		if allowed:
			_cut(Rect2(x+66,673,17,15),GOLD,3)
			draw_rect(Rect2(badge.x-6,badge.y-1,11,2),INK)
			draw_rect(Rect2(badge.x-1,badge.y-5,2,10),INK)
		_text("Ctrl+"+key,x+27,697,11,color if allowed else DIM,true)
		var cap: int = Abilities.LEVELS[1 if i==3 else 0].size()
		for n in cap:
			draw_rect(Rect2(x+68-cap*4+n*8,696,6,4),GOLD if rank>n else EDGE)
		if over:
			var next: int = b.next_level(h,i)
			var status := "已满级" if next == 0 else "下一级需要英雄 %d 级" % next
			tip_title = "%s   ·   %d / %d    Ctrl + %s" % [talent.name,rank,cap,key]
			tip = talent.desc
			if hunter and i == 0: tip += "\n近、中、远分别用 %s / %s / %s 施放" % [cast_labels[0],cast_labels[1],cast_labels[2]]
			if talent.has("power"):
				var stat := "每层攻速" if talent.target=="passive" else "基础伤害"
				tip += "\n%s    %s" % [stat,"  /  ".join(talent.power)]
			elif hunter and i == 1:
				tip += "\n"+talent.name+"上限    "+"  /  ".join(Abilities.CHARGE_LIMIT)
			elif hunter and i == 2:
				tip += "\n光环半径    %d" % roundi(Abilities.AURA_RANGE/Abilities.SCALE)
			tip += "\n"+status

func _gear() -> void:
	# Show the opponent's loadout in the existing slots without covering the field.
	var inspect := _watching_rival()
	var gear: Array = b.rival_inventory if inspect else b.inventory
	if inspect:
		_attributes(b.rival,880,598)
		_panel(Rect2(1123,579,136,39),INK,RED)
		_text("对手装备  %d / 6" % gear.size(),1191,598,15,RED,true,true)
	else:
		_icon(COIN,880,583,28)
		_text(str(b.coins),917,597,20,GOLD,false,true)
		var stored: int = b.stash.size()
		_text("储物箱  %d/6" % stored if stored else "装备   %d / 6" % gear.size(),1049,598,15,GOLD if stored else DIM,true)
		_button(Rect2(1123,579,136,39),"装备商店   P","shop",b.phase=="fight" and b.coins>=Shop.MIN_PRICE,15)
	for i in 6:
		var x := 880 + i*65
		var r := Rect2(x,631,55,55)
		_panel(r,INK,RED if inspect else EDGE,6)
		if i < gear.size():
			var item: Dictionary = Shop.ITEMS[gear[i]]
			_icon(item.icon,x+4,635,47)
			var usable: bool = gear[i] in [Shop.BKB,Shop.DRUM,Shop.COURIER,Shop.FLIGHT,Shop.FLYING_COURIER] or gear[i] in Shop.TREADS
			if not inspect and usable:
				_hot(r,"use_item",i)
				_cut(Rect2(x-2,628,21,19),INK,3)
				_text(str(i+1),x+8,638,13,GOLD,true,true)
			if not inspect and gear[i] in [Shop.BKB,Shop.SPELL_SHIELD]:
				var shield: bool = gear[i]==Shop.SPELL_SHIELD
				var remaining: float = b.hero.shield_left if shield else b.hero.bkb_left
				var immune: bool = not shield and b.hero.immune>0
				if remaining>0 or immune:
					_cut(Rect2(x+8,649,40,23),INK,4)
					_text(str(ceili(b.hero.immune if immune else remaining)),x+28,661,15,MINT if immune else IVORY,true,true)
			if r.has_point(game.cursor):
				tip_title = item.name
				tip = item.desc
				if usable: tip += "\n点击或按 %d 使用" % (i+1)
				if gear[i] in Shop.TREADS: tip += "，切换战靴主属性"
				if gear[i]==Shop.BKB: tip += "    冷却剩余 %.1f 秒" % b.hero.bkb_left
				if gear[i]==Shop.DRUM: tip += "\n加速 6 秒 · 余 %d 次 · 冷却 %.1f 秒" % [b.hero.drum_charges,b.hero.drum_cd]
				if gear[i]==Shop.SPELL_SHIELD: tip += "\n被动抵挡    冷却剩余 %.1f 秒" % b.hero.shield_left
				tip_x = x+27
		else:
			_diamond(r.get_center(),7,EDGE)
			_diamond(r.get_center(),5,INK)
	if inspect:
		var h: Dictionary = b.rival
		var stats := "生命 %d/%d   法力 %d/%d   %s   %s" % [ceili(h.hp),h.max_hp,floori(h.mp),h.max_mp,_resource(h),_resource_detail(h)]
		_text(stats,1069,703,13,RED,true)
	else:
		var controls := "开局可选一项技能，按 P 购买出门装" if b.phase=="ready" else "右键移动或攻击   ·   A 反补   ·   S 停止   ·   B 回城"
		if b.hero.courier > 0: controls = shop_panel.courier_status(b.hero)+"    ·    储物箱 %d / 6    ·    B 回城" % b.stash.size()
		elif not b.stash.is_empty(): controls = "装备已入储物箱   ·   B 回城领取"
		_text(controls,1067,703,13,DIM,true)
		if Rect2(880,580,127,39).has_point(game.cursor):
			tip_x = 955
			tip_title = "金币    %d" % b.coins
			tip = "可靠金币 %d    非可靠金币 %d" % [b.hero.reliable,maxi(0,b.coins-b.hero.reliable)]
			tip += "\n买活 %d 金    冷却剩余 %d 秒" % [b.buyback_price(),ceili(b.buyback_left)]
			if b.hero.buyback_penalty>0: tip += "\n非可靠金币暂停增长    剩余 %.1f 秒" % b.hero.buyback_penalty

func _layout_button(r: Rect2) -> void:
	_button(r,"F2   "+("传统 " if game.classic else "通用 ")+"".join(cast_labels),"layout",false,14)

func _quick_button(r: Rect2) -> void:
	_button(r,"F3   "+("快捷施法" if game.quick else "普通施法"),"quick",false,14)

func _ready_bar() -> void:
	if b.first_wave:
		_opening_ready()
		return
	_button(Rect2(25,78,177,39),"首波对线    F4","mode",true,16)
	_panel(Rect2(381,221,518,82),INK,BRASS)
	_text("补刀发育，带兵拆塔，摧毁敌方核心",640,245,20,IVORY,true,true)
	var hint := "补刀%s，朝正前方施放近、中、远三段打击" % Abilities.PLUMES.name
	if b.hero_id == "ninja_mage": hint = "预判%s的落点，接%s消耗敌人" % [b.skill(1).name,b.skill(0).name]
	_text(hint,640,277,15,MINT,true)
	for x in [408,872]: _diamond(Vector2(x,245),5,GOLD)
	for i in 2:
		var x := 235 if i == 0 else 814
		var id: String = game.HEROES[i]
		var chosen: bool = b.hero_id == id
		var h: Dictionary = Data.HEROES[id]
		var r := Rect2(x,478,231,70)
		var over := _hot(r,"hero",i)
		var tint := MINT if chosen else RED
		_panel(r,Color("173b42") if chosen else (LIFT if over else INK),GOLD if over else tint)
		_icon(h.tex.face,x+10,487,52)
		_text(h.name,x+71,499,18,IVORY,false,true)
		_text("远程  ·  控制爆发" if i==0 else "远程  ·  补刀成长",x+71,526,14,DIM)
		_cut(Rect2(x+173,489,46,23),INK,4)
		_text("玩家" if chosen else "电脑",x+196,500,14,tint,true,true)
	_button(Rect2(487,477,306,71),"开始对局     空格","start",true,22)
	_layout_button(Rect2(379,438,151,34))
	_panel(Rect2(536,438,208,34),INK,BRASS,5)
	_text("点击头像或按 ← → 换英雄",640,455,13,IVORY,true)
	_quick_button(Rect2(750,438,151,34))

func _action_y() -> int:
	# Leave the lane clear and move the banner away from a fight in either camp.
	if b.respawn_left > 0: return 137
	if b.hero.pos.y < 250 or (game.cursor.y > 62 and game.cursor.y < 220): return 526
	return 137

func _fight() -> void:
	if tip != "": return
	var y := _action_y()
	if b.respawn_left > 0:
		_notice("阵亡   ·   %.1f 秒后复活" % b.respawn_left,y)
		var price: int = b.buyback_price()
		var ready: bool = b.buyback_left <= 0
		var cost := "%d 金" % price if ready else "冷却 %ds" % ceili(b.buyback_left)
		_button(Rect2(523,y+23,234,37),"买活  V    "+cost,"buyback",ready and b.coins>=price,15)
	elif b.recall_left > 0:
		_notice("正在回城   %.1f" % b.recall_left,y)
	elif game.aiming >= 0:
		var action: String = "攻击移动   ·   点低于%s的己方小兵反补" % _deny_limit() if game.aiming == 4 else b.skill(game.aiming).name
		if game.aiming == 4 and game.hover.get("team",-1) == 0:
			if game.hover.kind == "tower": action = "反补防御塔" if b.can_deny(b.hero,game.hover) else "防御塔低于 %s 生命时可反补" % _percent(Lane.Data.TOWER.deny_ratio)
			else: action = "反补己方小兵" if b.can_deny(b.hero,game.hover) else "未低于%s，无法反补" % _deny_limit()
		_notice(action+"     左键确认   ·   右键取消",y)
	elif b.hero.cast_slot >= 0:
		var label: String = b.skill(b.hero.cast_slot).name
		var stage := "调整距离与朝向" if b.hero.cast_left < 0 else "施法前摇  %.2f 秒" % b.hero.cast_left
		_notice(label+"    "+stage+"    S 取消",y)
		if b.hero.cast_left >= 0: _bar(Rect2(509,y+15,262,4),b.hero.cast_progress,MINT)
	elif game.toast_left <= 0:
		if not game.hover.is_empty():
			var u: Dictionary = game.hover
			var labels := {"melee":"近战兵","ranged":"远程兵","siege":"攻城车","core":"核心","tower":"防御塔",
				"slime":"水滴史莱姆   ·   金币和经验","eye":"独眼卫兵   ·   最后一击赢得攻城车",
				"outrunner":"半人马先行者   ·   41 经验","khan":"半人马可汗   ·   119 经验"}
			var label: String = labels.get(u.kind,u.kind)
			if u.kind == "khan": label += "   ·   法力 %d / %d" % [u.mp,u.max_mp]
			if u.kind == "hero":
				label = "%s   ·   %s  Lv.%d" % ["对手" if u.team == 1 else "我方", _name(u.hero_id), u.level]
			_notice("%s     %d / %d" % [label,ceili(u.hp),u.max_hp],528)
		elif _watching_rival():
			_notice("对手  ·  生命 %d / %d    法力 %d / %d" % [b.rival.hp,b.rival.max_hp,b.rival.mp,b.rival.max_mp] if b.first_wave else "右下角正在显示对手的装备和状态",526)
		elif b.hero.points > 0 and b.hero.level == 1:
			_notice("点击金色 ＋ 学习技能    ·    右键跟兵上线",526)
		elif b.clock < 9 and b.hero.pos.y > 320:
			var advice := "按技能键后左键确认   ·   F3 切换快捷施法"
			if game.quick: advice = "技能对准指针施放   ·   F3 切换普通施法"
			if b.hero_id == "wind_hunter": advice = "按住 Tab 预览三段距离   ·   %s / %s / %s 向前施放" % [cast_labels[0],cast_labels[1],cast_labels[2]]
			_notice(advice,526)
		elif not b.first_wave and b.next_wave < 4 and game.Battle.siege_wave(b.wave+1):
			var carts: int = Lane.wave_counts(b.wave+1).siege
			_notice("下一波双方各有%s辆攻城车" % ("一" if carts==1 else str(carts)),526)
		elif b.towers[1].hp <= 0:
			_notice("敌方核心已暴露   ·   掩护小兵进攻",526)

func _notice(line: String, y: float) -> void:
	var w := maxf(210,face.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+52)
	_panel(Rect2(640-w/2,y-19,w,38),INK,BRASS,6)
	_text(line,640,y-1,16,IVORY,true)

func _tooltip() -> void:
	var w := maxf(260,bold.get_string_size(tip_title,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+40)
	var lines := tip.split("\n")
	for line in lines:
		w = maxf(w,face.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+40)
	var x := clampf(tip_x-w/2,12,1268-w)
	var height := 55+lines.size()*24
	var y := 555-height
	_panel(Rect2(x,y,w,height),INK,BRASS)
	_text(tip_title,x+18,y+23,16,GOLD,false,true)
	for i in lines.size():
		_text(lines[i],x+18,y+52+i*24,15,TEXT if i==0 else DIM)

func _pause() -> void:
	_panel(Rect2(283,95,714,527),BASE,BRASS,12)
	_text("烬林前线     /     操作与规则",640,135,23,IVORY,true,true)
	var mage: PackedStringArray = game.casting_labels("ninja_mage")
	var hunter: PackedStringArray = game.casting_labels("wind_hunter")
	var rows := [
		["胜利目标","先拆塔再摧毁敌方核心。每 %s 秒出兵，争夺独眼可获攻城车。" % _amount(game.Battle.WAVE_PERIOD)],
		["移动与攻击","右键移动或追击，按 A 点地沿途攻击。按 S 停止或取消前摇。"],
		["争夺兵线","补刀获金。按 A 反补低于%s的己方小兵或低于 %s 血量的塔。" % [_deny_limit(),_percent(Lane.Data.TOWER.deny_ratio)]],
		["技能加点","点击金色加号或用 Ctrl + Q / W / E / R 加点。两种键位都通用。"],
		["术士","%s 指方向，%s 点地眩晕，%s 被动，%s 选敌人。左键确认，右键取消。" % [mage[0],mage[1],mage[2],mage[3]]],
		["游侠","%s / %s / %s 向前打近、中、远三处，共享等级。%s 每 %d 羽发射 1 道。" % [hunter[0],hunter[1],hunter[2],hunter[3],Abilities.NOVA_PER_BLADE]],
		["战场视野","悬停可见敌方英雄查看装备。按住 Tab 查看射程和营地范围。"],
		["装备与补给","P 实时购物，远购入箱。B 回城取货或出售，1–6 用装备，V 买活。"],
		["快捷键","F2 切换键位，F3 切换施法方式。M 静音，F11 全屏，空格暂停。"],
	]
	if b.first_wave:
		rows[0] = ["首波对线","双方各 3 近战、1 远程。兵线和半人马清空后可继续交手。"]
		rows[4][0] = "火女"
		rows[5] = ["影魔","%s / %s / %s 沿面向打近、中、远三段影压。%s 释放魂之挽歌。" % [hunter[0],hunter[1],hunter[2],hunter[3]]]
		rows[1] = ["攻击时机","右键移动或攻击。黄条蓄力时按 S 取消，弹道离手后可以走位。"]
		rows[6] = ["争野","先行者 41 经验，可汗 119。按住 Tab 看范围，尾刀独得赏金。"]
		rows[7] = ["重复验证","F9 重开，F10 换人重开，K 看实测。双方锁定裸装，B 回城。"]
	for i in rows.size():
		var y := 178+35*i
		_text(rows[i][0],320,y,16,GOLD,false,true)
		_text(rows[i][1],414,y,16,TEXT)
	_layout_button(Rect2(318,490,154,42))
	_quick_button(Rect2(481,490,154,42))
	_button(Rect2(644,490,154,42),"切换全屏","screen")
	_button(Rect2(807,490,154,42),"重选英雄和等级" if b.first_wave else "重新选人","new")
	_button(Rect2(363,551,229,50),"连续对局   F4" if b.first_wave else "首波对线   F4","mode",false,16)
	_button(Rect2(617,551,276,50),"返回    Esc","pause",true,17)

func _end() -> void:
	buttons.clear()
	tip = ""
	var win: bool = b.phase == "victory"
	draw_rect(Rect2(0,60,1280,505),Color("030b158a"))
	_panel(Rect2(392,155,496,312),BASE,BRASS if win else EDGE,12)
	_text("战 斗 胜 利" if win else "阵 地 失 守",640,215,34,GOLD if win else RED,true,true)
	_text("敌方核心已被击碎" if win else "我方核心被摧毁",640,268,19,TEXT,true)
	_text("%s     ·     第 %d 波" % [_clock(),b.wave],640,306,16,DIM,true)
	_text("击败 %d     阵亡 %d     正补 %d     反补 %d" % [b.duel_kills,b.deaths,b.hero.last_hits,b.hero.denies],640,337,17,IVORY,true,true)
	_button(Rect2(501,368,278,59),"重新选人    空格","new",true,19)


func _opening_controls() -> void:
	var logbook: Dictionary = b.records[0]
	_icon(COIN,880,579,26)
	_text(str(b.coins),916,592,19,GOLD,false,true)
	_text("补刀 +%d    野怪 +%d    跳钱 +%d" % [logbook.lane,logbook.camp,b.passive_paid],1118,592,14,DIM,true)
	_button(Rect2(881,619,115,41),"重开   F9","retry",false,15)
	_button(Rect2(1002,619,122,41),"换人   F10","swap",false,15)
	_button(Rect2(1130,619,132,41),"实测对照  K","checks",false,15)
	var help := "右键 移动或攻击    A 反补    S 停止    Tab 范围"
	if b.phase == "ready": help = "裸装对线    ·    点击金色 ＋ 或 Ctrl + Q W E R 加点"
	elif _watching_rival(): help = "对手    正补 %d    反补 %d    %s" % [b.rival.last_hits,b.rival.denies,_resource(b.rival)]
	_text(help,1070,689,14,DIM,true)


func _opening_ready() -> void:
	_button(Rect2(24,78,174,39),"连续对局   F4","mode",false,15)
	_layout_button(Rect2(948,78,157,39))
	_quick_button(Rect2(1111,78,146,39))
	_panel(Rect2(368,257,544,293),Color("0b1c29"),BRASS,12)
	_text("选择英雄",400,285,19,IVORY,false,true)
	_text("←  →   换人",838,285,14,DIM,true)
	for i in 2:
		var id: String = game.HEROES[i]
		var chosen: bool = b.hero_id == id
		var x := 390 + (1-i)*254
		var r := Rect2(x,308,246,73)
		var over := _hot(r,"hero",i)
		var tint := MINT if chosen else RED
		_panel(r,Color("14353a") if chosen else (LIFT if over else BASE),GOLD if over else (MINT if chosen else EDGE))
		_icon(_face(id),x+9,314,58)
		_text(_name(id),x+79,330,19,IVORY,false,true)
		_text("远程消耗  ·  先手眩晕" if i==0 else "补刀收魂  ·  三段影压",x+79,360,14,DIM)
		_cut(Rect2(x+181,318,53,25),INK,4)
		_text("我方" if chosen else "电脑",x+208,330,13,tint,true,true)
	var presets := ["1 级  ·  抢二","6 级  ·  大招","16 级  ·  满技"]
	for i in 3:
		var level: int = game.Opening.PRESETS[i]
		var r := Rect2(390+i*168,393,164,40)
		var over := _hot(r,"preset",level)
		var chosen: bool = b.preset == level
		_panel(r,Color("493921") if chosen else (LIFT if over else BASE),GOLD if over or chosen else EDGE,6)
		_text(presets[i],r.get_center().x,412,15,GOLD if chosen else TEXT,true,chosen)
	var hint := "双方各 3 近战、1 远程，争夺同一队半人马"
	if b.preset == 1 and b.hero.points > 0:
		hint = "还可学 1 个技能    ·    " + ("Ctrl + W 学支配死灵" if b.hero_id == "wind_hunter" else "Ctrl + Q 学龙破斩")
	elif b.preset > 1:
		hint = "双方技能已分配    ·    " + ("击杀收魂，按住 Tab 查看影压范围" if b.hero_id == "wind_hunter" else "光击阵命中后接龙破斩与神灭斩")
	_text(hint,640,454,15,DIM,true)
	_button(Rect2(390,477,500,56),"开始对线      空格","start",true,21)


func _checks() -> void:
	_panel(Rect2(220,83,840,553),BASE,BRASS,12)
	for i in 2:
		_button(Rect2(246+i*154,102,146,42),["技能对照","抢二与争野"][i],"compare",game.panel_index==i,16,i)
	_text("独立演算    ·    当前对局已暂停",898,124,15,DIM,true)
	var skill_check: bool = game.panel_index == 0
	var conditions := "目标魔抗 25%，初始生命 1,200。影压目标位于正前方 450，神灭斩目标开启魔免。"
	if not skill_check: conditions = "一级影魔学支配死灵。第一行单独结算，第二行起反补一兵，双方都在野怪的经验范围内。"
	_text(conditions,256,168,15,TEXT)
	_text("操作",259,209,15,DIM,false,true)
	_text("预期",490,209,15,DIM,false,true)
	_text("实测",703,209,15,DIM,false,true)
	for i in game.comparisons.size():
		var row: Array = game.comparisons[i]
		var y: int = 247+i*42
		if i%2 == 0: draw_rect(Rect2(244,y-20,792,40),INK)
		_text(row[0],259,y,15,IVORY)
		_text(row[1],490,y,15,TEXT)
		_text(row[2],703,y,15,TEXT)
		_text("通过" if row[3] else "差异",991,y,15,MINT if row[3] else RED,true,true)
	var tip_line := "前摇结束才扣蓝。按 S 可取消前摇，出手后的光击阵仍会落地。"
	if not skill_check: tip_line = "升二需要 200 经验。最后一击拿赏金，野怪经验按范围内的存活英雄平分，向下取整。"
	_text(tip_line,256,546,15,DIM)
	_button(Rect2(510,572,260,45),"返回对局   K / Esc","checks",true,16)
