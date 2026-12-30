extends "res://scenes/hunt/skill_panel.gd"

const Loot = preload("res://scenes/hunt/items.gd")
const GearPanel = preload("res://scenes/hunt/gear_panel.gd")
const MAP := Rect2(1061, 85, 198, 136.125)
const DEEP := Color("0b1d22")
const HUNTER := Color("ff7064")
const Ranger = preload("res://scenes/hunt/ranger.gd")
const Profiles = preload("res://scenes/hunt/hero_profiles.gd")
static var HEROES := _hero_rows()


static func _hero_rows() -> Array:
	var rows := []
	for key in Profiles.WOODS:
		var p: Dictionary = Profiles.ALL[key]
		rows.append([p.name,Profiles.ATTRIBUTES[p.stats.primary],p.clue,p.portrait])
	return rows


const COUNTER := {
	"guard":"横向躲开冲锋，趁硬直反击",
	"sniper":"瞄准线锁定后横移，或借树石挡枪",
	"caster":"魔爆落点固定，及时离开紫圈",
	"healer":"优先击杀，或在治疗读条时打断",
	"boss":"躲开重击，震环出现时靠近内圈"
}
const HELP_ROWS := [
	["右键 / A / S", "右键移动或追击。A 攻击鼠标附近敌人，S 停步取消动作。"],
	["Q W E R / T", "四个主动技能，左键确认，Esc 取消。T 切换快速施法。"],
	["技能库  K", "升级可立即装新技能。连续 6 秒未造成或受到伤害后自由换装。"],
	["F / 左键点宝箱", "队长倒下就可以开箱，三选一期间战斗暂停。"],
	["B 背包 / C 商店", "随处购买或合成装备。材料按全价抵扣，出售按标价五折。"],
	["1 2 Z X V N", "六格装备的快捷键。左键指定目标，3 / 4 使用生命与法力药剂。"],
	["小地图", "点击移动。探索迷雾发现事件。红色箭头指示追兵方向。"],
	["追猎规则", "每三分钟检查一次，最多两队。首领阵亡后残部继续追击。"],
	["换牌  Shift + 1/2/3", "升级时每局可换一张新技能卡。Enter 确认，Esc 取消。"],
]


func _draw() -> void:
	b = game.battle
	l = game.loadout
	buttons.clear()
	_tip = []
	if b == null: return
	_top()
	_minimap()
	_bottom()
	if b.phase == "ready": _departure()
	elif b.phase == "fight": _prompts()
	if game.screen != "":
		buttons.clear()
		draw_rect(Rect2(0,0,1280,720), Color("030a10c9"))
		if game.screen == "draft": _draft_cards()
		elif game.screen == "equip_pick": _equip_pick()
		elif game.screen == "library": _skill_library()
		else: _overlay()
	elif game.drag_slot >= 0:
		var p: Vector2 = game.cursor
		_panel(Rect2(p-Vector2(29,29), Vector2(58,58)), INK, TEAL)
		_icon(Loot.icon(l.gear[game.drag_slot]),p.x-25,p.y-25,50)
	elif not _tip.is_empty() and not game.gear.visible: _tooltip()


func _clock(t: float) -> String:
	return "%02d:%02d" % [floori(t / 60), int(t) % 60]


func _mode_name() -> String:
	return "烬林 · 荒野追猎"


func _top() -> void:
	draw_rect(Rect2(0,0,1280,60),DEEP)
	draw_rect(Rect2(0,57,1280,3),TRIM)
	for x in [204, 376, 507, 675, 865]:
		draw_rect(Rect2(x,15,1,30),HAIR)
	_gem(Vector2(32,29),14,TRIM)
	_gem(Vector2(32,29),10,DEEP)
	_gem(Vector2(32,29),6,GOLD)
	_label(_mode_name(),54,28,20,PAPER,false,true)
	_label("生存",225,29,15,SUB)
	_label(_clock(b.clock),278,28,23,TEAL,false,true,88)
	_label("击杀",398,29,15,SUB)
	_label(str(b.kills),455,29,19,PAPER,true,true,70)
	_label("击败首领",529,29,15,SUB)
	_label(str(b.boss_kills),629,29,19,GOLD,true,true)
	_label("追猎小队",699,29,15,SUB)
	_label("%d / 2" % b.boss_count,809,29,19,HUNTER if b.boss_count else PAPER,true,true)
	var wait := ceilf(maxf(0, b.next_boss_at-b.clock))
	var full: bool = b.boss_count >= b.BOSS_LIMIT
	_label("满队则跳过" if full else "下次追猎",881,29,15,SUB)
	_label(_clock(wait),969,28,21,TEAL if full else (RED if wait<=15 else GOLD),false,true)
	_button(Rect2(1063,10,84,37),"静音 M" if game.muted else "音效 M","sound",false,14)
	_button(Rect2(1152,10,110,37),"暂停  Esc","back",false,14)


func _map_pos(p: Vector2) -> Vector2:
	return (game.field.map_rect.position + p / b.WORLD_SIZE * MAP.size).round()


func _minimap() -> void:
	var area: Rect2 = game.field.map_rect
	var chart = b.exploration
	_panel(area.grow(7),DEEP,TRIM)
	for i in 3:
		draw_rect(Rect2(area.position+Vector2(i*area.size.x/3,0),Vector2(area.size.x/3,area.size.y)),
			[Color("387368"),Color("598451"),Color("9e884e")][i])
	for o in b.obstacles: draw_circle(_map_pos(o.pos),3,Color("30594e"))
	draw_texture_rect(chart.fog(),area,false)
	for i in 3:
		var x := area.position.x + (i+0.5)*area.size.x/3
		var here: bool = chart.region_at(b.hero.pos) == chart.REGION_NAMES[i]
		_label(chart.REGION_NAMES[i],x,69,12,GOLD if here else SUB,true,here,62)
	for i in [1,2]:
		var edge := area.position+Vector2(i*area.size.x/3,0)
		draw_dashed_line(edge,edge+Vector2.DOWN*area.size.y,Color(TRIM,0.4),1,4)
	for ward in b.supplies.wards:
		var spot := _map_pos(ward.pos)
		var radius: float = chart.WARD_SIGHT if ward.item == 200 else 260.0
		draw_circle(spot,radius*area.size.x/b.WORLD_SIZE.x,Color(TEAL,0.18))
		_gem(spot,3,TEAL)
	var camera: Vector2 = game.VIEW.position - game.field.position
	var rect := Rect2(_map_pos(camera), game.VIEW.size/b.WORLD_SIZE*MAP.size)
	draw_rect(rect,Color("96d8a822"))
	draw_rect(rect,Color("a3d3bc"),false,1)
	var nearest := 11.0
	var info := ""
	for squad in b.squads:
		var seen := _seen_members(squad)
		if seen.is_empty(): continue
		var p := _map_pos(seen[0].pos)
		var color := HUNTER if squad.boss else (PAPER if squad.level <= l.level else Color("f3a34f"))
		if squad.get("elite",false): _gem(p,6,Color("b965e2"))
		if squad.boss: _gem(p,7,INK)
		_gem(p,5 if squad.boss else 3,color)
		for ward in b.supplies.wards:
			if ward.item == 200 and ward.pos.distance_to(seen[0].pos)<=chart.WARD_SIGHT:
				_cut(Rect2(p.x-10,p.y-18,20,15),DEEP,2)
				_label(str(squad.level),p.x,p.y-11,12,color,true,true,19)
				break
		var dist := p.distance_to(game.cursor)
		if dist < nearest:
			nearest = dist
			var title := _hunt_label(squad) if squad.boss else ("精英" if squad.get("elite",false) else "小队")
			info = "Lv.%d  %s  ·  可见 %d 人" % [squad.level,title,seen.size()]
	for ev in chart.events:
		if not ev.found or ev.state in ["failed","done"]: continue
		var p := _map_pos(ev.pos)
		draw_circle(p,7,Color("d893ff") if ev.timed else GOLD,false,2)
		if p.distance_to(game.cursor)<8:
			info = chart.challenge_text(ev,b.clock) if ev.timed else "守卫宝藏  ·  清队加送宝箱"
			if ev.state == "active": info = "挑战进行中  ·  清剿整队"
	for chest in b.chests:
		if not b.visible_at(chest.pos): continue
		var p := _map_pos(chest.pos)
		draw_rect(Rect2(p-Vector2(3,3),Vector2(7,7)),GOLD)
		if p.distance_to(game.cursor) < 6: info = "Lv.%d  宝箱" % chest.level
	var player := _map_pos(b.hero.pos)
	draw_circle(player,5,INK)
	draw_circle(player,3.5,TEAL)
	var footer := Rect2(area.position.x-7,area.end.y+10,area.size.x+14,28)
	_cut(footer,DEEP)
	var note: String = chart.region_at(b.hero.pos)+"  ·  点击地图移动"
	if area.has_point(game.cursor):
		var region: String = chart.region_at((game.cursor-area.position)/area.size*b.WORLD_SIZE)
		note = info if info else region+"  ·  点击前往"
	_label(note,footer.get_center().x,footer.get_center().y,14,GOLD if not info else PAPER,true,false,202)
	# Hovering a marker should never replace an active challenge clock.
	var top := footer.end.y+4
	for ev in chart.events:
		if ev.state != "active": continue
		_cut(Rect2(footer.position.x,top,footer.size.x,28),DEEP)
		_label(chart.challenge_text(ev,b.clock),footer.get_center().x,top+14,14,RED if ev.until-b.clock<=5 else GOLD,true,true,202)
		top += 32
	if b.boss_count > 0:
		for squad in b.squads:
			if not squad.boss: continue
			_tracker(squad,Vector2(footer.position.x,top))
			top += 43


func _hunt_label(squad: Dictionary) -> String:
	return "残部追击" if squad.captain_id < 0 else "追兵"


func _seen_members(squad: Dictionary) -> Array:
	var seen := []
	for member in squad.members:
		if member.hp>0 and b.visible_at(member.pos): seen.append(member)
	return seen


func _tracker(squad: Dictionary, origin: Vector2) -> void:
	# Keep showing the escort even if the commander has already dropped loot.
	var seen := _seen_members(squad)
	_cut(Rect2(origin,Vector2(MAP.size.x+14,38)),Color("0b1d22ed"))
	var center := origin + Vector2(18,16)
	var dir: Vector2 = b.hero.pos.direction_to(squad.pos if seen.is_empty() else seen[0].pos)
	if not dir.is_zero_approx():
		draw_colored_polygon(PackedVector2Array([center + dir*10,center + dir.rotated(2.4)*8,center - dir*3,center + dir.rotated(-2.4)*8]),HUNTER)
	if seen.is_empty():
		_label("追兵来袭  ·  迷雾中",origin.x+37,origin.y+18,14,HUNTER)
		return
	if squad.captain_id < 0:
		_label("%s  ·  可见 %d 人" % [_hunt_label(squad),seen.size()],origin.x+37,origin.y+19,15,GOLD,false,true,167)
		return
	var hp := 0.0
	var maximum := 0.0
	for enemy in seen:
		hp += enemy.hp
		maximum += enemy.max_hp
	_label("Lv.%d  追兵  ·  可见 %d 人" % [squad.level,seen.size()],origin.x+37,origin.y+15,14,PAPER,false,true,167)
	draw_rect(Rect2(origin+Vector2(8,29),Vector2(196,4)),HAIR)
	draw_rect(Rect2(origin+Vector2(8,29),Vector2(196*hp/maximum,4)),HUNTER)


func _portrait() -> void:
	_icon(HEROES[game.hero_index][3],24,607,76)


func _bottom() -> void:
	draw_rect(Rect2(0,583,1280,137),INK)
	draw_rect(Rect2(0,585,1280,135),PANEL)
	draw_rect(Rect2(0,585,1280,2),TRIM)
	_panel(Rect2(18,601,88,88),INNER,TRIM)
	_portrait()
	_label("Lv. %d"%l.level,62,703,15,GOLD,true,true)
	_label(b.hero.name,119,608,18,PAPER,false,true,96)
	_label("攻击 %s  护甲 %.1f"%[l.attack_text(),l.stats.armor],218,609,14,SUB,false,false,146)
	_bar(Rect2(118,626,244,23),b.hero.hp,b.hero.max_hp,Color("228568"),"生命")
	_bar(Rect2(118,651,244,23),b.hero.mp,b.hero.max_mp,Color("30669c"),"法力")
	var levels: Array = Lane.EXPERIENCE.total_xp
	var exp := "经验   %d / %d" % [l.xp,levels[l.level]] if l.level<Lane.MAX_LEVEL else "已满级"
	_label(exp,120,696,14,SUB)
	_label("移速 %d"%l.stats.speed,294,696,14,SUB)
	draw_rect(Rect2(383,600,1,104),HAIR)
	_skill_bar()
	draw_rect(Rect2(778,600,1,104),HAIR)
	_label("装备",800,605,15,SUB,false,true)
	_label("%d 金" % l.gold,918,605,15,GOLD,true,true,109)
	var nearby: bool = l.at_secret_shop()
	_button(Rect2(986,589,133,32),"神秘商店  C" if nearby else "购买与合成  C","forge",nearby,14)
	for i in 6: _item_slot(i)
	for i in 2: _potion_slot(i)
	_button(Rect2(1129,657,133,48),"背包  B  ·  %d" % l.bag.size(),"gear",false,15)


func _item_slot(i: int) -> void:
	var x := 800+i*54
	var r := Rect2(x,627,50,52)
	var id: int = l.gear[i]
	var over := _hit(r,"item",i)
	var edge: Color = GearPanel.TINT[Loot.tier(id)] if id >= 0 else HAIR
	_label(Loot.KEYS[i],x+25,697,15,GOLD if Loot.active(id) else SUB,true,true)
	if game.item_slot == i: edge = TEAL
	_panel(r,INNER if over else INK,TEAL if over else edge)
	if id < 0:
		_gem(Vector2(x+25,653),4,edge)
		if over: _tip = ["空装备栏","六格均可拖拽换装","点击打开背包，或将装备拖动到这里。"]
		return
	_icon(Loot.icon(id),x+4,632,42,Color("ffffff55") if game.drag_slot == i else Color.WHITE)
	if l.item_cd(i)>0:
		draw_rect(r.grow(-4),Color("06101ec7"))
		_label(str(ceili(l.item_cd(i))),x+25,653,17,PAPER,true,true)
	if id in [70,98,99,156,167,174,179,196,199,200,201,202]:
		draw_rect(Rect2(x+26,660,22,17),INK)
		_label(str(l.charges(i)),x+37,668,13,PAPER,true,true)
	if id in [85,134,161,186] and l._worn[i].get("toggle",id!=161):
		draw_circle(Vector2(x+43,634),5,INK)
		draw_circle(Vector2(x+43,634),3,TEAL)
	if over:
		var text := "第 %d 格    ·    拖拽换装" % (i+1)
		if Loot.active(id):
			text = "按 %s   ·   耗蓝 %d   ·   冷却 %.0f 秒" % [Loot.KEYS[i],Loot.cost(id),Loot.cooldown(id)]
		_tip = [Loot.title(id),text,l.item_description(id)]
		if not Loot.mods(id).is_empty(): _tip.append(l.item_effect(i))


func _potion_slot(i: int) -> void:
	super._potion_slot(i)
	if not _tip.is_empty() and Rect2(1129+i*69,600,64,48).has_point(game.cursor):
		_tip[2] = "两种药剂共享 8 秒冷却。每清剿三队或回收一件背包装备，各获得一瓶。"


func _departure() -> void:
	if not game.other_mode.is_empty():
		_button(Rect2(22,385,394,45),"五英雄追猎    ·    自由构筑            F4","mode",false,17)
	_panel(Rect2(22,77,394,297),DEEP,TRIM)
	_label("选择英雄",43,106,22,PAPER,false,true)
	_label("H 切换",148,108,14,TEAL)
	_label("最佳  " + _clock(game.best),299,108,15,GOLD)
	for i in HEROES.size():
		var row: Array = HEROES[i]
		var r := Rect2(43+i*121,132,111,108)
		var active: bool = game.hero_index == i
		var over := _hit(r,"hero",i)
		var color := GOLD if active else (TEAL if over else HAIR)
		_panel(r, Color("393126") if active else INNER, color)
		var center := r.get_center().x
		_icon(row[3],center-26,138,52)
		_label(row[0],center,201,16,PAPER if active else TEXT,true,true)
		_label(row[1],center,222,13,color if active else SUB,true)
		if active: _gem(Vector2(center,132),5,GOLD)
	_label(HEROES[game.hero_index][2],43,260,16,TEAL,false,true,354)
	_label("升级三选一，自由搭配 4 个主动和 2 个被动。",43,286,15,TEXT,false,false,354)
	_button(Rect2(43,308,151,48),"快速施法  T" if game.quick_cast else "手动施法  T","quick",false,15)
	_button(Rect2(204,308,190,48),"出发    空格","go",true,18)


func _start_tip() -> String:
	return "右键移动   ·   A 攻击   ·   " + ("Q 快速施法" if game.quick_cast else "Q 瞄准，左键施放") + "   ·   F 开箱"


func _prompts() -> void:
	var buffs: String = (b.spells.status(b) + "  " + b.item_effects.status(b) + "  " + b.supplies.status(b)).strip_edges()
	if l.immune>0: buffs += "  魔免 %.1f" % l.immune
	if l.drum_buff>0: buffs += "  鼓舞 %.1f" % l.drum_buff
	if not buffs.is_empty():
		var w := clampf(font.get_string_size(buffs,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+26,108,376)
		_cut(Rect2(15,541,w,30),DEEP)
		_label(buffs,15+w/2,556,15,TEAL,true,false,w-12)
	_threat()
	if game.item_slot >= 0:
		var item: int = l.gear[game.item_slot]
		var tell := "选择敌人" if Loot.target(item)=="enemy" else "选择地点"
		if item in [104,174,178]: tell = "选择敌人或自己"
		if item==169: tell = "选择单位或方向"
		_cut(Rect2(410,532,460,36),DEEP)
		_label("%s  ·  %s  ·  Esc 取消" % [Loot.title(item),tell],640,550,16,TEAL,true)
	elif not b.nearest_chest().is_empty() and game.aim_slot < 0:
		_button(Rect2(547,515,186,45),"打开宝箱    F","open",true,17)
	elif game.aim_slot >= 0:
		var ability: Dictionary = b.abilities()[game.aim_slot]
		var tip: String = b.aim_error(game.aim_slot,game.field.aim_point,game.field.hover_id)
		_cut(Rect2(408,532,464,36),DEEP)
		_label("%s   ·   %s   ·   Esc 取消" % [ability.name,tip if tip else "左键施放"],640,550,16,RED if tip else TEAL,true)
	elif l.at_secret_shop():
		_button(Rect2(532,515,216,45),"进入神秘商店    F","forge",true,17)
	elif b.clock < 12 and b.kills == 0:
		_cut(Rect2(418,535,444,33),Color("081b21e0"))
		_label(_start_tip(),640,551,15,PAPER,true)
	if game.toast_left > 0:
		var width := clampf(font.get_string_size(game.toast,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+48,188,640)
		_cut(Rect2(640-width/2,78,width,38),DEEP)
		_label(game.toast,640,97,16,GOLD,true,false,width-20)


func _threat() -> void:
	var enemy: Dictionary = b.enemy(game.field.hover_id)
	if enemy.is_empty() or game.item_slot>=0 or game.aim_slot>=0: return
	var shield: Vector2 = b.item_effects.block_profile(l,enemy)
	var hit: float = (enemy.dmg-minf(shield.x,enemy.dmg)*shield.y)*b.item_effects.physical_multiplier(b)
	var tint := HUNTER if enemy.level>l.level else TEAL
	var x := 18 if game.field.map_rect.position.x>640 else 966
	var champion: bool = enemy.get("champion",false)
	_panel(Rect2(x,79,296,141 if champion else 108),DEEP,GOLD if champion else tint)
	var label := "Lv.%d  %s    %d / %d" % [enemy.level,enemy.name,ceili(enemy.hp),ceili(enemy.max_hp)]
	if b.supplies.camouflaged(b,enemy): label += "  ·  伪装"
	_label(label,x+16,101,16,tint,false,true,260)
	_label("普攻命中约 %d 点   ·   生命上限 %.1f%%" % [roundi(hit),100.0*hit/b.hero.max_hp],x+16,126,14,PAPER,false,false,265)
	draw_rect(Rect2(x+16,144,264,4),HAIR)
	draw_rect(Rect2(x+16,144,264*clampf(hit/b.hero.max_hp,0,1),4),HUNTER)
	if champion:
		_icon(Loot.icon(enemy.hero_item),x+15,155,24)
		_label("%s  ·  %s" % [Loot.title(enemy.hero_item),enemy.hero_skill],x+46,167,15,GOLD,false,true,234)
		_label(enemy.hero_tip,x+16,197,14,TEAL,false,false,266)
	else: _label(COUNTER.get(enemy.kind,""),x+16,166,14,TEAL,false,false,266)


func _overlay() -> void:
	if game.screen == "pause":
		_panel(Rect2(289,81,702,556),DEEP,TRIM)
		_label("狩猎暂停",339,135,29,PAPER,false,true)
		_label(("快速施法" if game.quick_cast else "手动施法")+"   ·   F11 全屏   ·   M 音效",708,136,15,SUB)
		for i in HELP_ROWS.size():
			var y := 196 + i * 39
			draw_rect(Rect2(338,y-20,604,1),HAIR)
			_label(HELP_ROWS[i][0],339,y,15,GOLD,false,true)
			_label(HELP_ROWS[i][1],495,y,15,TEXT,false,false,448)
		_button(Rect2(348,551,248,52),"重新开始","restart")
		_button(Rect2(628,551,301,52),"继续狩猎    Esc","go",true)
	elif game.screen == "confirm":
		_panel(Rect2(397,248,486,210),DEEP,TRIM)
		_label("放弃本局，重新出发？",640,312,23,PAPER,true,true)
		_button(Rect2(431,366,197,52),"取消","back")
		_button(Rect2(652,366,197,52),"重新开始","restart",true)
	else:
		_panel(Rect2(370,170,540,380),DEEP,TRIM)
		_label("狩猎结束",640,227,30,PAPER,true,true)
		_label("生存  " + _clock(b.clock) + "     ·     最佳  " + _clock(game.best),640,288,21,GOLD,true,true)
		draw_rect(Rect2(430,327,420,1),HAIR)
		_label("等级  %d      击杀  %d      队长  %d      首领  %d" % [l.level,b.kills,b.captain_kills,b.boss_kills],640,366,18,TEXT,true)
		_label("清剿小队  %d" % b.cleared_squads,640,407,16,SUB,true)
		_button(Rect2(498,455,284,54),"重新出发    空格","restart",true,18)
