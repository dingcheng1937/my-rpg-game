extends "res://scenes/rpg/party_hud.gd"
const Items = preload("res://scenes/hunt/items.gd")
const Book = preload("res://scenes/hunt/skill_book.gd")
const R = preload("res://scenes/rpg/survival/rogue_book.gd")
const GearArt = preload("res://scenes/rpg/survival/gear_panel.gd")
const Markers = preload("res://scenes/rpg/survival/markers.gd")
var _diamond := Markers.diamond()
const MAGIC := Color("93cfff")
const AMBER := Color("ffae65")
const PLUM := Color("cea3ff")
const NAMES_BY_TYPE := {"self":"自身","enemy":"点选敌人","direction":"指定方向","ground":"指定地点",
	"ally":"点选友军","unit":"点选敌人或友军","passive":"被动","facing":"当前朝向","point":"指定地点"}
const PAUSE_RECT := Rect2(1028,12,112,38)
const GUIDE := Rect2(1150,12,112,38)
const NEXT := Rect2(15,75,230,36)
const HOME := Rect2(250,75,114,36)
const ALLY := Rect2(370,75,110,36)
const MARCH := Rect2(490,75,88,36)
const STOP := Rect2(583,75,82,36)
const HOLD_POS := Rect2(670,75,82,36)
const FIRE := Rect2(757,75,94,36)
const PLANNING := Rect2(856,75,112,36)
const WARNING := Rect2(977,75,288,36)
const TRAVEL := Rect2(1130,75,135,36)
const THREAT_HINTS := {"heal":"治疗 · 打断","rush":"冲锋 · 侧移","snipe":"狙击 · 找掩体","curse":"魔爆 · 离圈","slam":"重击 · 离圈"}
const COMMANDS := ["bag","forge","library","chest","potion","mana"]
const TITLES := ["背包  B","商店  G","技能  K","拾取  F","D","T"]


func _member(i: int, count: int) -> Rect2:
	var pitch := floorf(480.0/maxi(3,count))
	return Rect2(12+i*pitch,615,pitch-6,94)


func _socket(i: int, item := false) -> Rect2:
	return Rect2(504+i*52,612+(52 if item else 0),47,47)


func drop_slot(point: Vector2) -> int:
	var first := _socket(0,true)
	return GearArt.grid_slot(point,first,_socket(1,true).position-first.position)


func _ability_key(i: int) -> String:
	return game.bindings.label(i) if i<4 else "被"


func _quick(i: int) -> Rect2:
	return Rect2(826+92*(i%3),615+50*floori(i/3.0),85,44)


func _companion_box(i: int) -> Rect2:
	var count: int = game.battle.item_effects.summons.size()
	var pitch := minf(108.0,1256.0/maxi(1,count))
	return Rect2(12+i*pitch,565,pitch-3,32)


func _hunt_box(i: int) -> Rect2:
	var offset := 1 if game.battle.incoming!=Vector2.ZERO else 0
	return Rect2(977,75+(offset+i)*41,288,36)


func action_at(p: Vector2) -> Array:
	if PAUSE_RECT.has_point(p): return ["tactical_pause"]
	if GUIDE.has_point(p): return ["help"]
	if HOME.has_point(p): return ["focus"]
	if ALLY.has_point(p): return ["team"]
	if MARCH.has_point(p): return ["attack_aim"]
	if STOP.has_point(p): return ["stop"]
	if HOLD_POS.has_point(p): return ["stance"]
	if FIRE.has_point(p): return ["fire"]
	if game.tactical_pause and PLANNING.has_point(p): return ["tactical_pause"]
	if game.battle.incoming!=Vector2.ZERO and WARNING.has_point(p): return ["warning"]
	if NEXT.has_point(p): return ["camp"]
	var b = game.battle
	if b.boss_count>0:
		var n := 0
		for g in b.squads:
			if not g.boss or g.members.is_empty(): continue
			if _hunt_box(n).has_point(p): return ["hunt",g.id]
			n += 1
	elif TRAVEL.has_point(p) and b.incoming==Vector2.ZERO: return ["travel"]
	for i in b.party.size():
		if _member(i,b.party.size()).has_point(p): return ["select",i]
	for i in b.item_effects.summons.size():
		if _companion_box(i).has_point(p): return ["select",b.item_effects.summons[i].party_index]
	if b.hero.get("temporary",false):
		if Rect2(906,635,174,56).has_point(p): return ["select",b.hero.owner_index]
		return []
	for i in 6:
		if _socket(i).has_point(p): return ["prime",i] if i<4 else ["library"]
		if _socket(i,true).has_point(p): return ["prime",i+4]
		if _quick(i).has_point(p): return [COMMANDS[i]]
	return []


func _duration(seconds: int) -> String:
	return "%02d:%02d" % [floori(seconds/60.0),seconds%60]


func _trim(p: Vector2, width: float, tint := BRASS) -> void:
	draw_rect(Rect2(p.x-width/2,p.y,width,1),tint)
	for i in [-1,0,1]: _gem(p+Vector2(width*i/2,0),4 if i==0 else 2,tint)


func _wrap(value: String, x: float, y: float, width: int, px: int, tint: Color, lines := 3) -> void:
	var s := ""
	var height := 0
	for c in value:
		var overflow := _plain.get_string_size(s+c,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x > width
		if (overflow and c not in "，。、）！：") or c == "\n":
			height += 1
			if height == lines:
				_label(s.left(-1)+"…",x,y,px,tint)
				return
			_label(s,x,y,px,tint)
			y += px+7
			s = ""
		if c != "\n": s += c
	if not s.is_empty(): _label(s,x,y,px,tint)


func _face(h: Dictionary, box: Rect2) -> void:
	var image: Texture2D = h.build.portrait_override()
	draw_texture_rect(image,box,false,Color.WHITE if h.hp>0 else Color("83838d"))


func _short_name(h: Dictionary) -> String:
	return game.battle.Loot.short_name(h)


func _top(b) -> void:
	draw_rect(Rect2(0,0,1280,64),SLATE)
	draw_rect(Rect2(0,59,1280,3),INK)
	draw_rect(Rect2(0,62,1280,2),BRASS)
	_gem(Vector2(36,31),23,BRASS)
	_gem(Vector2(36,31),21,INK)
	draw_texture_rect(ATTACK,Rect2(21,16,30,30),false)
	_label("烬林小队",116,30,21,IVORY,true)
	for x in [183,332,523,686,804,911,1013]:
		draw_rect(Rect2(x,13,1,34),RIM)
	_label("生存",218,30,15,MIST)
	_label(_time(b),280,30,22,MINT,true)
	var remaining := maxi(0,ceili(b.next_boss_at-b.clock))
	var danger := remaining<=20
	_label("第%d轮 %s" % [b.hunts+1,b.next_captain().name],390,25,15,RED if danger else IVORY,true)
	_label(_duration(remaining),477,25,20,RED if danger else AMBER,true)
	_bar(Rect2(350,44,154,5),b.BOSS_INTERVAL-remaining,b.BOSS_INTERVAL,RED if danger else BRASS,false)
	var l = b.loadout
	var xp: Array = l.Lane.EXPERIENCE.total_xp
	var next: int = xp[mini(l.level,xp.size()-1)]
	_label("Lv.%d" % l.level,562,25,18,GOLD,true)
	_label("%d / %d" % [l.xp,next] if l.level < xp.size() else "已满级",633,25,13,MIST)
	_bar(Rect2(540,43,128,7),l.xp-xp[l.level-1],next-xp[l.level-1],MINT.darkened(0.25),false)
	draw_texture_rect(GearArt.COIN,Rect2(696,16,30,30),false)
	_label(str(l.gold),760,30,19,GOLD,true)
	_label("击杀",836,30,15,MIST)
	_label(str(b.kills),883,30,18,IVORY,true)
	_label("首领",942,30,15,MIST)
	_label(str(b.boss_kills),987,30,18,RED,true)
	_button(PAUSE_RECT,"继续  空格" if game.tactical_pause else "时停  空格",true,game.tactical_pause)
	if not game.tactical_pause and game.repause_cd_left > 0.0:
		var frac: float = clampf(game.repause_cd_left / game.REPAUSE_COOLDOWN, 0.0, 1.0)
		draw_rect(Rect2(PAUSE_RECT.position + Vector2(2, 2), Vector2((PAUSE_RECT.size.x - 4) * (1.0 - frac), PAUSE_RECT.size.y - 4)), Color("385950cc"))
		_label("冷却 %.1fs" % game.repause_cd_left, PAUSE_RECT.get_center().x, PAUSE_RECT.get_center().y, 14, GOLD, true)
	_button(GUIDE,"帮助  Esc")


func _portrait_role(h: Dictionary, active: bool) -> String:
	if active: return "主控"
	return "已选" if h.party_index in game.selected else "单独"


func _status(u: Dictionary) -> String:
	if u.hp>0 and u.get("item_cyclone",false): return "吹起"
	if u.hp>0 and u.stun<=0:
		if u.get("boons",{}).has(R.GRAVE): return "薄葬中"
		if u.get("boons",{}).has(R.CALL): return "怒吼中"
		if u.get("boons",{}).has(R.ANGEL): return "守护中"
		if u.get("boons",{}).has(R.TRANCE) and u.order=="idle": return "战斗专注"
		if u.order=="channel": return "引导中"
		if u.order=="idle" and u.hold: return "已停止" if u.stopped else "原地警戒"
		if u.order=="attack_move" and u.target_id>0: return "沿途迎敌"
		if u.windup>0: return "起手"
	return super(u)


func _portrait(h: Dictionary, r: Rect2, active: bool, compact: bool) -> void:
	super(h,r,active,compact)
	if h.hp <= 0: return
	var p := r.position
	draw_rect(Rect2(p+Vector2(3,3),Vector2(27,20)),GOLD if active else INK)
	_label("F%d" % (1+h.party_index),p.x+16,p.y+13,13,INK if active else IVORY,true)
	if h.party_index in game.selected and not active:
		draw_rect(r.grow(-1),MINT,false,1)
	var count: int = game.plans_for(h.party_index).size()
	if count:
		var start := r.end.x-29 if compact else p.x+30
		draw_rect(Rect2(start,p.y+3,27,20),INK)
		_label("+%d" % count,start+14,p.y+13,12,GOLD,true)
	var ord = game.battle.command_queue
	if ord != null and ord.has_method("queued_potion"):
		var pot: String = ord.queued_potion(h.party_index)
		if not pot.is_empty():
			var badge := Rect2(r.end.x - 54, r.end.y - 21, 50, 17)
			var col := Color("6bff9c") if pot == "potion" else Color("7bc8ff")
			draw_rect(badge, INK)
			draw_rect(badge, col, false, 1.4)
			_label("待饮血" if pot == "potion" else "待饮蓝", badge.get_center().x, badge.get_center().y, 11, col, true)


func _socket_art(r: Rect2, icon: Texture2D, key: String, tint: Color, cd: float, active: bool, num := "") -> void:
	var p := r.get_center()
	_plate(r,INK,GOLD if active or _hover(r) else (tint if icon else RIM))
	if icon:
		draw_texture_rect(icon,r.grow(-4),false)
		var tag := Rect2(r.position+Vector2(1,1),Vector2(17,17))
		draw_rect(tag,Color(INK,0.91))
		_label(key,tag.get_center().x,tag.get_center().y,12,tint,true)
		if cd>0:
			draw_rect(r.grow(-2),Color(INK,0.78))
			_label("%.1f" % cd if cd<10 else str(ceili(cd)),p.x,p.y,17,IVORY,true)
		if not num.is_empty():
			draw_rect(Rect2(r.end-Vector2(19,18),Vector2(18,17)),INK)
			_label(num,r.end.x-10,r.end.y-10,12,GOLD,true)
	else:
		_label(key,p.x,p.y,16,tint if _hover(r) else RIM,true)


func _actions(b) -> void:
	if b.hero.get("temporary",false):
		var h: Dictionary = b.hero
		var name_tag: String = b.party[h.owner_index].name+"  ·  "+h.name
		_plate(Rect2(504,615,592,94),INK,RIM)
		_label(name_tag,632,639,19,MINT,true)
		_label("%s   ·   余 %.1f 秒" % [_status(h),maxf(0,h.until-b.clock)],632,668,15,IVORY)
		_bar(Rect2(530,685,204,12),h.hp,h.max_hp,Color("207d60"),false)
		_label("%d / %d" % [ceili(h.hp),ceili(h.max_hp)],813,645,16,IVORY,true)
		_label("攻击 %d" % roundi(h.power),813,678,16,GOLD)
		_button(Rect2(906,635,174,56),"选择主人  F%d" % (h.owner_index+1))
		return
	var l = b.loadout
	for i in 6:
		var id: int = l.slots[i]
		var icon: Texture2D = l.skill_rows[id].icon if id >= 0 else null
		var time: float = b.hero.cd[i] if i<4 else 0.0
		if id==R.SHRAPNEL and b.hero.get("ammo",3)==0: time = maxf(0,b.hero.reload_at-b.clock)
		_socket_art(_socket(i),icon,_ability_key(i),MAGIC if i<4 else PLUM,time,
			i<4 and game.aim_slot==i,str(l.learned_rank(id)) if id>=0 else "")
		if id==R.SHRAPNEL:
			for j in 3:
				var round_slot := Rect2(_socket(i).position+Vector2(4+j*8,36),Vector2(6,8))
				draw_rect(round_slot,INK)
				if j<b.hero.get("ammo",3): draw_rect(round_slot.grow(-1),AMBER)
		var item: int = l.gear[i]
		var amount: int = l._worn[i].get("charges",0)
		_socket_art(_socket(i,true),Items.icon(item) if item>=0 else null,game.bindings.label(i+4),BRASS,
			l.item_cd(i) if item>=0 else 0.0,game.aim_slot==i+4 or game.held.get("slot",-1)==i,str(amount) if amount>0 else "")
		var r := _quick(i)
		var p := r.get_center()
		var highlight: bool = i==3 and not b.loot.nearest(b).is_empty()
		_button(r,TITLES[i] if i<4 else "",true,highlight)
		if i>=4:
			var count: int = l.potions[i-4]
			draw_texture_rect(GearArt.POTIONS[i-4],Rect2(p-Vector2(16,15),Vector2(24,30)),false)
			_label(TITLES[i],p.x-29,p.y,14,GOLD,true)
			_label(str(count),p.x+23,p.y,16,IVORY if count else RED,true)
			if b.current().potion_cd>0:
				draw_rect(r.grow(-2),Color(INK,0.78))
				_label("%.1f" % b.current().potion_cd,p.x,p.y,16,IVORY,true)


func map_target(b, point: Vector2) -> Vector2:
	if _map_pos(map_region(b),b.spawn_point).distance_to(point)<5.0: return b.spawn_point
	return super(b,point)


func _gem(p: Vector2, r: int, tint: Color) -> void:
	draw_texture_rect(_diamond,Rect2(p-Vector2.ONE*r,Vector2.ONE*(2*r)),false,tint)


func _map_obstacle(p: Vector2, tint: Color) -> void:
	draw_rect(Rect2(p-Vector2.ONE*1.5,Vector2(3,3)),tint)


func _map_sight(b, area: Rect2) -> Rect2:
	# Reject distant camps before checking each enemy against every scout.
	# Keep both edges inclusive for the exact radius test in visible_at.
	var bounds := Rect2(b.hero.pos,Vector2.ZERO)
	for u in b.command_units():
		if u.hp>0: bounds = bounds.expand(u.pos)
	for ward in b.supplies.wards:
		if ward.item==200: bounds = bounds.expand(ward.pos)
	return bounds.grow(maxf(b.Exploration.SIGHT,b.Exploration.WARD_SIGHT)+1.0).intersection(area)


func _map(b) -> void:
	super(b)
	var area := map_region(b)
	var home := _map_pos(area,b.spawn_point)
	draw_circle(home,6.0,INK)
	_gem(home,5,AMBER)
	_gem(home,3,IVORY)
	for s in b.item_effects.summons:
		var at := _map_pos(area,s.pos)
		_gem(at,3,GOLD if s.id==b.hero.id else MINT)
	for g in b.squads:
		if g.members.is_empty(): continue
		var at := _map_pos(area,g.members[0].pos if g.boss else g.home)
		if g.boss:
			_gem(at,5,INK)
			_gem(at,4,RED)
		elif g.get("ancient",false):
			_gem(at,5,PLUM)
			_gem(at,3,INK)
		elif g.has("trail_index") and b.loadout.level<6:
			_gem(at,5,MINT if g==b.camps.next_trail(b) else GOLD)
			_gem(at,2,INK)
		elif g.get("dota",false) and g.elite:
			_gem(at,3,AMBER)
		elif not b.visible_at(g.home):
			draw_rect(Rect2(at-Vector2(1,1),Vector2(3,3)),BRASS)
	for c in b.chests: _gem(_map_pos(area,c.pos),3,GOLD)
	for drop in b.loot.ground: _gem(_map_pos(area,drop.pos),3,MINT)
	if b.incoming != Vector2.ZERO:
		var at := _map_pos(area,b.incoming)
		_gem(at,5,RED)
		draw_circle(at,8.0+sin(b.clock*5.0)*2,RED,false,1)


func destination(b) -> Dictionary:
	if b.rogue and b.boss_count==0 and b.loadout.level<6:
		var trail: Dictionary = b.camps.next_trail(b)
		if not trail.is_empty(): return trail
	var best := {}
	var min_dist := INF
	for g in b.squads:
		if g.members.is_empty(): continue
		if g.boss: return g.members.front()
		if g.get("ancient",false): continue
		var distance: float = g.home.distance_to(b.hero.pos)+maxi(0,g.level-b.loadout.level)*95
		if distance >= min_dist: continue
		min_dist = distance
		best = g
	return best


func _bearing(origin: Vector2, point: Vector2) -> String:
	var angle := origin.angle_to_point(point)
	return ["东","东南","南","西南","西","西北","北","东北"][posmod(roundi(angle*4/PI),8)]


func _hunters(b) -> void:
	var n := 0
	for g in b.squads:
		if not g.boss or g.members.is_empty(): continue
		var box := _hunt_box(n)
		var p := box.get_center()
		n += 1
		var lead: Dictionary = g.members.front()
		var alive: bool = g.captain_id>0
		var status := "%s  %d%%" % [lead.name,ceili(100.0*lead.hp/lead.max_hp)] if alive else "残队"
		var info := "%s  ·  %d 人" % [status,g.members.size()]
		var casting := false
		for u in g.members:
			if u.cast=="" or not b.visible_at(u.pos): continue
			info = "%s   %.1f 秒" % [THREAT_HINTS.get(u.cast,u.cast),maxf(0,u.cast_left)]
			casting = true
			break
		_plate(box,Color("351f25ed") if casting else Color(INK,0.91),GOLD if _hover(box) else (RED if casting else RIM))
		_label("第 %d 队" % g.get("wave",n),p.x-100,p.y,14,RED,true)
		_label(info,p.x+39,p.y,15,GOLD if casting else IVORY,true)
		if alive: _bar(Rect2(box.position.x+8,box.end.y-5,box.size.x-16,3),lead.hp,lead.max_hp,RED,false)


func battle_overlays() -> Array[Rect2]:
	# This strip overlaps the world. Reserve the same geometry used for hit
	# testing before the field lays out health bars and cast warnings.
	var boxes: Array[Rect2] = []
	if not game.panel.is_empty() or game.gear.visible: return boxes
	var b = game.battle
	boxes.append(NEXT.merge(PLANNING if game.tactical_pause else FIRE))
	if b.incoming!=Vector2.ZERO: boxes.append(WARNING)
	elif b.boss_count==0: boxes.append(TRAVEL)
	for i in b.boss_count: boxes.append(_hunt_box(i))
	var count: int = b.item_effects.summons.size()
	if count>0: boxes.append(_companion_box(0).merge(_companion_box(count-1)))
	return boxes


func _guide_strip(b) -> void:
	var target := destination(b)
	var title := "搜寻营地"
	if not target.is_empty():
		var dir := _bearing(b.hero.pos,target.pos)
		title = "%s  Lv.%d   ·   %s  %d" % ["追兵" if target.boss else "营地",target.level,dir,roundi(b.hero.pos.distance_to(target.pos))]
		if target.has("trail_index") and b.loadout.level<6:
			title = "第 %d / 5 营   ·   %s  %d" % [target.trail_index,dir,roundi(b.hero.pos.distance_to(target.pos))]
		elif target.get("dota",false) and target.elite:
			title = "%s Lv.%d  ·  %s" % [target.members[0].name,target.level,dir]
	for key in [NEXT,HOME,ALLY]:
		_plate(key,Color(INK,0.90),GOLD if _hover(key) else RIM)
	_label(title,130,93,15,RED if target.get("boss",false) else GOLD,true)
	_label("回中  Home",307,93,14,MIST,true)
	_label("全选  Ctrl A",425,93,14,MINT,true)
	for box: Rect2 in [MARCH,STOP,HOLD_POS]:
		var active: bool = (box == MARCH and game.attack_aim) or (box == HOLD_POS and b.hero.hold)
		var color := RED if box == MARCH else MIST
		_plate(box,Color("39292b") if active else Color(INK,0.9),color if active or _hover(box) else RIM)
		var caption := "攻击  A" if box==MARCH else ("收手  S" if box==STOP else "停止  H")
		_label(caption,box.get_center().x,93,14,color,true)
	var ready: bool = b.rest_blocker().is_empty()
	_plate(FIRE,Color(INK,0.90),GOLD if _hover(FIRE) else RIM)
	_label("篝火  J",804,93,14,GOLD if ready else MIST,true)
	if game.tactical_pause:
		_plate(PLANNING,INK,GOLD)
		_label("时停布令中",912,93,15,GOLD,true)
	if b.incoming != Vector2.ZERO:
		_plate(WARNING,Color("351f25"),RED)
		_label("%s将从%s来袭    ·    %d 秒" % [b.next_captain().name,_bearing(b.hero.pos,b.incoming),
			ceili(b.next_boss_at-b.clock)],1121,93,16,RED,true)
	if b.boss_count>0: _hunters(b)
	elif b.incoming==Vector2.ZERO:
		var available: bool = not game.tactical_pause and b.can_speed_up()
		_plate(TRAVEL,Color("30564b") if b.fast_travel else Color(INK,0.90),GOLD if _hover(TRAVEL) or b.fast_travel else RIM)
		_label("快进 ×6    L" if b.fast_travel else "赶路快进  L",1197,93,15,GOLD if b.fast_travel else (MINT if available else RIM),true)
	if not b.item_effects.summons.is_empty():
		_companions(b)
		return
	var a = b.current()
	var labels := PackedStringArray()
	if a.loadout.skill_rank(Book.SOUL)>0: labels.append("支配死灵  %d 魂" % a.loadout.souls)
	for text in [a.spells.status(a),a.item_effects.status(a),a.supplies.status(a)]:
		if not text.is_empty(): labels.append(text)
	if not labels.is_empty():
		var message: String = _short_name(b.hero)+"    "+"    ".join(labels)
		var w := minf(1050,_plain.get_string_size(message,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+26)
		_plate(Rect2(14,565,w,29),Color(INK,0.93),RIM)
		_label(message,14+w/2,579,14,MINT)


func _companions(b) -> void:
	for i in b.item_effects.summons.size():
		var s: Dictionary = b.item_effects.summons[i]
		var r := _companion_box(i)
		var color := GOLD if s.id==b.hero.id else MINT
		var selected: bool = s.party_index in game.selected
		_plate(r,WASH if selected else INK,color if selected or _hover(r) else RIM)
		var text: String = s.name
		if r.size.x>=66: text = "%d·%s" % [s.owner_index+1,s.name]
		if r.size.x>=98: text += "  %ds" % ceili(s.until-b.clock)
		_label(text,r.get_center().x,r.position.y+13,13,color,true)
		_bar(Rect2(r.position+Vector2(4,24),Vector2(r.size.x-8,4)),s.hp,s.max_hp,color,false)


func _tip_box(enemy: bool) -> Rect2:
	# A battlefield tooltip must not obscure the unit, its telegraph or the
	# pursuit timers. Keep inventory and portrait tips close to the hotbar.
	if enemy: return Rect2(15 if game.cursor.x>=640 else 861,204,404,156)
	return Rect2(clampf(game.cursor.x,212,1068)-202,432,404,156)


func _tip(title: String, body: String, notes: String, tint: Color, enemy := false) -> void:
	var box := _tip_box(enemy)
	var x := box.get_center().x
	var y := box.position.y
	_plate(box,Color(INK,0.97),tint)
	_label(title,x,y+25,19,tint,true)
	_wrap(body,x,y+57,368,15,IVORY,3)
	_label(notes,x,y+134,14,MIST)


func _member_tip(h: Dictionary) -> void:
	var stats: Dictionary = h.build.stats
	var source := "DOTA 6.83d" if h.build.profile.style in ["opening","rogue"] else "烬林"
	var body := "力量 %d    敏捷 %d    智力 %d\n攻击 %s    护甲 %.1f    移速 %d\n射程 %d    攻击间隔 %.2f 秒    前摇 %.2f 秒" % [
		stats.strength,stats.agility,stats.intelligence,h.build.attack_text(),stats.armor,stats.speed,
		stats.range,stats.period,stats.attack_point]
	var note := "F%d 选中   ·   B 背包   ·   G 商店   ·   K 技能库" % (h.party_index+1)
	if h.hp<=0: note = "可在篝火休整时复活，或在清完一轮追兵后救援"
	_tip("%s    Lv.%d    ·    %s" % [h.name,h.build.level,source],body,note,MINT)


func _enemy_tip(u: Dictionary) -> void:
	if u.has("camp_code"):
		var tag := "追猎随从" if u.boss else ("营地守将" if u.camp_hero else "野怪")
		if u.magic_immune: tag = "远古 · 魔免"
		var armor: float = u.armor-u.get("aura_loss",0)-(u.get("gush_armor",0) if u.get("gush_until",0.0)>game.battle.clock else 0)
		var details := "生命 %d/%d   攻击 %d   护甲 %.1f" % [ceili(u.hp),u.max_hp,roundi(u.dmg),armor]
		var hint: String = u.camp_hint
		if u.has("camp_gear") and not u.camp_gear.is_empty():
			var gear := PackedStringArray()
			for item in u.camp_gear: gear.append(Items.title(item))
			hint += "\n装备  " + "、".join(gear)
		_tip("%s   Lv.%d   ·   %s" % [u.name,u.level,tag],hint,details,PLUM if u.magic_immune else RED,true)
		return
	if not u.has("hero_id") and not u.has("neutral"):
		var box := _tip_box(true)
		box.size.y = 88
		var x := box.get_center().x
		var skill: String = THREAT_HINTS.get(u.special,"")
		if u.has("hero_skill"): skill = u.hero_skill+"  ·  "+Items.title(u.hero_item)
		_plate(box,Color(INK,0.97),RED)
		_label("%s   Lv.%d   ·   烬林%s" % [u.name,u.level,"随从" if u.boss else "营地"],x,box.position.y+24,18,RED,true)
		_label("生命 %d/%d    护甲 %.1f    %s" % [ceili(u.hp),u.max_hp,u.armor-u.get("aura_loss",0),skill],x,box.position.y+61,14,IVORY)
		return
	var stats := "生命 %d/%d   法力 %d/%d   攻击 %d   护甲 %.1f" % [
		ceili(u.hp),u.max_hp,ceili(u.mp),u.max_mp,roundi(u.dmg),u.armor-u.get("aura_loss",0)]
	var body := ""
	if u.has("hero_id"):
		var gear := PackedStringArray()
		for item in u.build.gear:
			if item>=0: gear.append(Items.title(item))
		body = "%s。%s。装备  %s" % [u.hero_skill,u.hero_tip,"、".join(gear)]
	elif u.kind=="khan":
		body = "战争践踏  ·  见到脚下红圈就分散，或用眩晕和吹风打断。消耗 %d 法力，冷却 %d 秒。" % [game.battle.Wilds.STOMP.cost,game.battle.Wilds.STOMP.cooldown]
	else:
		body = "半人马可汗的同伴。拉开距离逐个击破，留意可汗的战争践踏。"
	_tip("%s   Lv.%d    ·    DOTA 6.83d" % [u.name,u.level],body,stats,RED,true)


func _held_prompt(b) -> void:
	var held: Dictionary = game.held
	var dest: Dictionary = game.placement()
	var label: String = b.Loot.label(b.hero)+"  ·  "+Items.title(held.item)
	var action := "此处不能放置，"+("左键取消" if held.click else "松手取消")
	var color := MIST if dest.is_empty() else MINT
	if dest.has("slot"):
		var id: int = b.loadout.gear[dest.slot]
		action = "移到 "+game.gear.gear_keys[dest.slot]+" 格"
		if held.slot==dest.slot:
			action = "点另一格换位，点队友递交，点地放下" if held.click else "松手保留原位"
			color = MIST
		elif id>=0: action += "，与"+Items.title(id)+"交换"
	elif not dest.get("error","").is_empty():
		action = dest.error
		color = RED
	elif dest.has("target"):
		if dest.target<0: action = "左键在此放下" if held.click else "松手在此放下"
		else:
			var h: Dictionary = b.party[dest.target]
			var slot: int = h.build.free_slot(held.item)
			action = "交给 %s  ·  %s 格" % [b.Loot.label(h),game.gear.gear_keys[slot]]
	if dest.get("target",-1)>=0 and dest.target<b.party.size():
		draw_rect(_member(dest.target,b.party.size()),color,false,2)
	var text := "%s    →    %s     ·     右键或 Esc 取消" % [label,action]
	var width := _plain.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+54
	_plate(Rect2(640-width/2,522,width,39),Color(INK,0.96),color)
	_label(text,640,541,16,IVORY)
	var icon := GearArt.drag_rect(game.cursor,34)
	_plate(icon,INK,color)
	draw_texture_rect(Items.icon(held.item),icon.grow(-2),false)
	if dest.has("slot") and held.slot!=dest.slot:
		draw_rect(_socket(dest.slot,true).grow(1),MINT,false,3)


func _prompt(b) -> void:
	_guide_strip(b)
	if game.held.get("active",false):
		_held_prompt(b)
		return
	var hint: String = game.toast
	if not hint.is_empty() and hint==game.item_notice and game._toast_left>1.65 and game.aim_slot<0 and not game.attack_aim:
		_hint_bar(hint)
		return
	var l = b.loadout
	if game.attack_aim:
		hint = "攻击    ·    左键点地沿途迎敌，点敌锁定    ·    右键取消"
	elif game.aim_slot>=0:
		var i: int = game.aim_slot
		var title: String = l.skill_rows[l.slots[i]].name if i<4 else Items.title(l.gear[i-4])
		var target: String = l.skill_rows[l.slots[i]].target if i<4 else Items.target(l.gear[i-4])
		hint = "%s  ·  %s    左键%s    右键取消" % [b.hero.name,title,NAMES_BY_TYPE.get(target,"确认")]
		if i>=4 and Items.Effects.can_self_cast(l.gear[i-4]):
			hint = "%s  ·  左键%s    双按 %s 对自己使用    右键取消" % [title,"点敌或地面" if l.gear[i-4]==169 else "点敌或自己",game.bindings.label(i)]
		if target in ["ally","unit"]:
			hint = "%s  ·  %s或队员头像   双按 %s 对自己施放   右键取消" % [title,NAMES_BY_TYPE[target],game.bindings.label(i)]
		elif i<4 and VIEW.has_point(game.cursor):
			var reason: String = b.current().aim_error(i,game.screen_to_world(game.cursor),game.field.hover_id)
			if not reason.is_empty(): hint = title+"  ·  "+reason+"    右键取消"
	elif (hint.is_empty() or hint==game._opening_hint("survival")) and not b.hero.get("temporary",false) and not game._pointed_loot().is_empty():
		var source: Dictionary = game._pointed_loot()
		hint = "右键  ·  %s 前往" % b.Loot.label(b.hero)
		hint += "拾取"+Items.title(source.piece.item) if source.has("piece") else "开箱"
	elif not b.loot.nearest(b).is_empty() and hint.is_empty(): hint = "F  拾取主控附近的高亮物品    ·    右键可走近拾取"
	elif game.tactical_pause and hint.is_empty(): hint = "可切换队员分别下令    ·    再按空格或 P 同时执行"
	elif hint.is_empty() and b.order_log.is_empty(): hint = "右键移动或集火    ·    Tab 切换主控    ·    %s 施法" % _ability_key(0)
	if _hover(map_frame(map_region(b))):
		hint = "左键确认攻击移动    ·    右键取消" if game.attack_aim else "左键拖动查看  ·  右键前往       铜点营地  ·  金色宝箱  ·  红色追兵"
		if b.rogue and not game.attack_aim: hint = "右键前往   ·   绿菱形起始营   橙色守将   紫色魔免远古   红色追兵"
	if _hover(MARCH): hint = "A 后左键点地    ·    沿途遇敌就打，清完继续前进"
	if _hover(STOP): hint = "S 取消移动和未出手的攻击或施法    ·    随后恢复警戒"
	if _hover(HOLD_POS): hint = "H 严格停止    ·    不攻击也不追击，直到下一次指令"
	if _hover(FIRE):
		hint = "全队恢复、复活阵亡队友、补至两瓶药剂" if b.rest_blocker().is_empty() else b.rest_blocker()+"    ·    点击查看篝火"
	if _hover(NEXT): hint = "点击查看目标    ·    Home 回到主控"
	if _hover(HOME): hint = "Home 回中并跟随主控    ·    双击头像可单次定位"
	if _hover(PAUSE_RECT) or (game.tactical_pause and _hover(PLANNING)):
		hint = "空格或 P 时停布令    ·    再按一次恢复行动"
	if b.boss_count>0:
		var n := 0
		for g in b.squads:
			if not g.boss or g.members.is_empty(): continue
			if _hover(_hunt_box(n)):
				if g.captain_id>0 and g.has("record"):
					_enemy_tip(g.members.front())
					return
				hint = "点击查看追兵  ·  首领倒下掉箱，清完随从可救一名阵亡队友"
			n += 1
	elif _hover(TRAVEL) and b.incoming==Vector2.ZERO: hint = "脱战可选 6 倍速    ·    遭遇敌人或收到预警时自动恢复"
	for h in b.party:
		if _hover(_member(h.party_index,b.party.size())):
			if game._friendly_aim():
				_hint_bar(("左键对 %s 施放" % h.name) if h.hp>0 else "请选择存活队员")
				return
			_member_tip(h)
			return
	for i in (0 if b.hero.get("temporary",false) else 6):
		if _hover(_socket(i)):
			var id: int = l.slots[i]
			if id < 0:
				hint = "空槽  ·  每人四个主动位、两个被动位，按 K 查看已学技能"
				break
			var s: Dictionary = l.skill_rows[id]
			var info := "被动  ·  装配后生效"
			if i < 4:
				info = "%s    ·    %d 法力    ·    %s 秒冷却" % [NAMES_BY_TYPE.get(s.target,"主动"),b.cost(i),s.cd[l.ranks[i]-1]]
			if id==R.SHRAPNEL:
				info = "50 法力    ·    余 %d / 3 发" % b.hero.get("ammo",3)
				if b.hero.get("ammo",3)<3: info += "    ·    %.1f 秒后补弹" % maxf(0,b.hero.reload_at-b.clock)
			_tip("%s   Lv.%d" % [s.name,l.learned_rank(id)],s.desc,info,PLUM if i>=4 else MAGIC)
			return
		if _hover(_socket(i,true)):
			var id: int = l.gear[i]
			if id < 0:
				hint = "装备位  ·  按 B 打开共用背包，按 G 购买或合成装备"
				break
			var info := "被动  ·  穿戴生效"
			if Items.active(id):
				info = "%s %s  ·  %d 法力" % [game.bindings.label(i+4),NAMES_BY_TYPE.get(Items.target(id),"主动"),Items.cost(id)]
			var amount: int = l.charges(i)
			if amount>0 or Items.initial_charges(id)>0: info += "  ·  剩 %d 次" % amount
			if l.item_cd(i)>0: info += "  ·  冷却剩 %.1f 秒" % l.item_cd(i)
			elif Items.cooldown(id)>0: info += "  ·  冷却 %s 秒" % String.num(Items.cooldown(id),1).trim_suffix(".0")
			_tip(Items.title(id)+"    ·    右键拿起",l.item_description(id),info,GOLD)
			return
		if _hover(_quick(i)):
			hint = ["暂停整理全队装备  ·  点头像切换队员，编队不变","为%s购买装备  ·  可用金币补齐缺件" % b.hero.name,"查看已学技能  ·  脱战后可换槽","只取主控可及的高亮目标  ·  右键箱名或物品走近","为主控恢复生命","为主控恢复法力"][i]
	if game.aim_slot<0 and not game.attack_aim and game.field.hover_id>0 and action_at(game.cursor).is_empty():
		var foe: Dictionary = b.enemy(game.field.hover_id)
		if not foe.is_empty() and foe.hp>0 and b.visible_at(foe.pos):
			_enemy_tip(foe)
	if not hint.is_empty(): _hint_bar(hint)


func _hint_bar(hint: String) -> void:
	var w := minf(1180,_plain.get_string_size(hint,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+55)
	_plate(Rect2(640-w/2,522,w,39),Color(INK,0.93),BRASS)
	_label(hint,640,541,16,IVORY)


func _draw() -> void:
	if game == null or game.battle == null: return
	var b = game.battle
	_top(b)
	draw_rect(Rect2(0,604,1280,116),SLATE)
	draw_rect(Rect2(0,604,1280,2),BRASS)
	var count: int = b.party.size()
	for i in count: _portrait(b.party[i],_member(i,count),i==b.hero.party_index,count>3)
	_actions(b)
	_map(b)
	if game.panel.is_empty() and not game.gear.visible: _prompt(b)
