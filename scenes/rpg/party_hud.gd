extends Node2D
## All input is dispatched by the scene. Hit testing and drawing share the same
## geometry, even when the party or modal changes twice in a single frame.
const MAP := Rect2(1120, 614, 140, 96)
const VIEW := Rect2(0, 64, 1280, 540)
const MODES := ["practice", "hunt", "pressure"]
const NAMES := ["练习场", "追猎首营", "追兵来袭"]
const ORDERS := {"move":"移动", "attack":"攻击", "attack_move":"攻移", "cast":"施法", "idle":"待命"}
const SKILL := Rect2(550, 616, 82, 92)
const POTION := Rect2(638, 616, 82, 92)
const STANCE := Rect2(726, 616, 106, 92)
const FOCUS := Rect2(850, 673, 246, 35)
const LESS := Rect2(562, 13, 36, 36)
const MORE := Rect2(678, 13, 36, 36)
const RESTART := Rect2(1044, 12, 96, 38)
const HELP := Rect2(1150, 12, 112, 38)
const RESUME := Rect2(520, 497, 240, 46)
const RETRY := Rect2(520, 518, 240, 46)
const HEALTH = preload("res://Sprites/Items/Potion/LifePot.png")
const ATTACK = preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Guard.png")
const HOLD = preload("res://Sprites/Ui/Skill Icon/Spell/DefenseUpgrade.png")

const INK := Color("08151d")
const SLATE := Color("11272f")
const WASH := Color("1c3940")
const RIM := Color("416168")
const BRASS := Color("a28755")
const GOLD := Color("f8cb78")
const IVORY := Color("fff2d8")
const MIST := Color("b4cbc9")
const MINT := Color("75e4ca")
const RED := Color("ff846f")
var game
var _plain := SystemFont.new()
var _bold := SystemFont.new()


func _ready() -> void:
	_plain.font_names = PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC","SimHei"])
	_bold.font_names = _plain.font_names
	_bold.font_weight = 700
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _tab(i: int) -> Rect2:
	if game.modes.size() == 5:
		return Rect2(72 + 85 * i, 10, 131 if i == 4 else 80, 42)
	if game.modes.size() == 4: return Rect2(178 + 92 * i, 10, 87, 42)
	return Rect2(178 + 122 * i, 10, 116, 42)


func _member(i: int, count: int) -> Rect2:
	var pitch := 516.0 / count
	return Rect2(18 + roundf(i * pitch), 616, floorf(pitch) - 8, 92)


func action_at(p: Vector2) -> Array:
	var b = game.battle
	if game.paused:
		return ["resume"] if RESUME.has_point(p) else []
	for i in game.modes.size():
		if _tab(i).has_point(p): return ["mode", i]
	if b.phase != "fight":
		return ["restart"] if RETRY.has_point(p) else []
	if HELP.has_point(p): return ["help"]
	if RESTART.has_point(p): return ["restart"]
	if LESS.has_point(p) and b.party.size() > 1: return ["size", -1]
	if MORE.has_point(p) and b.party.size() < b.MAX_MEMBERS: return ["size", 1]
	for i in b.party.size():
		if _member(i, b.party.size()).has_point(p): return ["select", i]
	if SKILL.has_point(p): return ["skill"]
	if POTION.has_point(p): return ["potion"]
	if STANCE.has_point(p): return ["stance"]
	if FOCUS.has_point(p): return ["focus"]
	return []


func _label(s: String, x: float, y: float, size: int, color: Color, heavy := false) -> void:
	var f := _bold if heavy else _plain
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var baseline := y + (f.get_ascent(size) - f.get_descent(size)) * 0.5
	draw_string(f, Vector2(x - w * 0.5, baseline).round(), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _gem(p: Vector2, r: int, tint: Color) -> void:
	draw_colored_polygon(PackedVector2Array([p + Vector2.UP * r, p + Vector2.RIGHT * r,
		p + Vector2.DOWN * r, p + Vector2.LEFT * r]), tint)


func _plate(r: Rect2, inside: Color, edge: Color, trim := 4) -> void:
	# Stepped corners and an inset highlight keep narrow bars sharp at 1x.
	for tint in [edge, inside]:
		draw_rect(Rect2(r.position + Vector2(trim, 0), r.size - Vector2(trim * 2, 0)), tint)
		draw_rect(Rect2(r.position + Vector2(0, trim), r.size - Vector2(0, trim * 2)), tint)
		draw_rect(r.grow(-2), tint)
		r = r.grow(-1)
	draw_rect(Rect2(r.position + Vector2(trim, 0), Vector2(r.size.x - trim * 2, 1)), Color("ffffff12"))


func _hover(r: Rect2) -> bool:
	return not game.paused and game.battle.phase == "fight" and r.has_point(game.cursor)


func _button(r: Rect2, text: String, enabled := true, primary := false) -> void:
	var over: bool = enabled and r.has_point(game.cursor) and (primary or _hover(r))
	var fill := Color("30605a") if primary else WASH
	_plate(r, fill.lightened(0.10) if over else fill, GOLD if over else (BRASS if primary else RIM))
	var p := r.get_center()
	_label(text, p.x, p.y, 17 if primary else 15, IVORY if enabled else RIM, true)


func _draw() -> void:
	if game == null or game.battle == null: return
	var b = game.battle
	_top(b)
	draw_rect(Rect2(0,604,1280,116), SLATE)
	draw_rect(Rect2(0,604,1280,2), BRASS)
	draw_rect(Rect2(0,606,1280,3), INK)
	for i in b.party.size():
		_portrait(b.party[i], _member(i, b.party.size()), i == b.hero.party_index, b.party.size() > 3)
	_actions(b)
	_map(b)
	if game.paused: _help()
	elif b.phase != "fight": _result(b)
	else: _prompt(b)


func _time(b) -> String:
	var seconds := maxi(0, floori(b.clock) - (180 if b.mode == "pressure" else 0))
	return "%02d:%02d" % [floori(seconds / 60.0), seconds % 60]


func _goal_label(b) -> String:
	return ["剩余目标", "剩余守卫", "剩余追兵"][MODES.find(b.mode)]


func _top(b) -> void:
	draw_rect(Rect2(0,0,1280,64), SLATE)
	draw_rect(Rect2(0,59,1280,3), INK)
	draw_rect(Rect2(0,62,1280,2), BRASS)
	_gem(Vector2(37,31), 24, BRASS)
	_gem(Vector2(37,31), 21, INK)
	draw_texture_rect(ATTACK, Rect2(22,16,30,30), false)
	if game.modes.size() < 5: _label("烬林小队", 113, 30, 21, IVORY, true)
	var compact: bool = game.modes.size() >= 4
	for i in game.modes.size():
		var r := _tab(i)
		var active: bool = b.mode == game.modes[i]
		var c := r.get_center()
		_plate(r, Color("3b3a2f") if active else (WASH if _hover(r) else INK), GOLD if active or _hover(r) else RIM)
		_label("F%d" % (i + 1), r.position.x + 16, c.y, 13, GOLD if active else MIST, true)
		var caption: String = ["练习","首营","追兵","远征","守备与远征"][i] if compact else NAMES[i]
		_label(caption, c.x + 14, c.y, 16, IVORY if active else MIST, true)
		if active:
			draw_rect(Rect2(c.x - 29, 50, 58, 2), GOLD)
			_gem(Vector2(c.x,52), 5, GOLD)
	for x in [550, 726, 934, 1032]:
		draw_rect(Rect2(x,16,1,30), RIM)
	_session(b)
	_label(_time(b), 982, 30, 19, MINT, true)
	_button(RESTART, "重开  R")
	_button(HELP, "帮助  Esc")


func _session(b) -> void:
	var n: int = b.party.size()
	_button(LESS, "－", n > 1)
	_button(MORE, "＋", n < b.MAX_MEMBERS)
	_label("%d 人" % n, 638, 30, 18, IVORY, true)
	_label(_goal_label(b), 808, 30, 16, MIST)
	_label(str(b.remaining()), 897, 30, 22, GOLD, true)


func _bar(r: Rect2, value: float, maximum: float, tint: Color, show_value: bool) -> void:
	draw_rect(r, INK)
	var fill := r.grow(-1)
	fill.size.x = floorf(fill.size.x * clampf(value / maxf(1,maximum), 0.0, 1.0))
	if fill.size.x > 0:
		draw_rect(fill, tint)
		draw_rect(Rect2(fill.position, Vector2(fill.size.x, 1)), tint.lightened(0.35))
	if show_value:
		var p := r.get_center()
		_label("%d / %d" % [ceili(maxf(value, 0)), roundi(maximum)], p.x, p.y, 13, Color.WHITE, true)


func _status(u: Dictionary) -> String:
	if u.hp <= 0: return "阵亡"
	if u.stun > 0: return "眩晕"
	if u.stopped: return "已停止"
	if u.order == "idle" and u.target_id > 0: return "普攻"
	if u.order == "attack" and u.moving: return "追击"
	if u.order == "cast" and u.moving: return "接近施法"
	return ORDERS.get(u.order, "待命")


func _portrait_role(u: Dictionary, active: bool) -> String:
	if active: return "主控"
	return "原地警戒" if u.hold else "范围普攻"


func _portrait(u: Dictionary, box: Rect2, active: bool, compact: bool) -> void:
	var dead: bool = u.hp <= 0
	var edge := RED if dead else (GOLD if active else (MINT if _hover(box) else RIM))
	_plate(box, INK if dead else (Color("3b382c") if active else WASH), edge)
	var x := box.position.x
	var y := box.position.y
	var cx := box.get_center().x
	var avatar := Rect2(cx - 22, y + 4, 44, 44) if compact else Rect2(x + 7, y + 9, 55, 55)
	var image: Texture2D = u.build.portrait_override()
	if image: draw_texture_rect(image, avatar, false, Color("747781") if dead else Color.WHITE)
	if active:
		draw_rect(Rect2(x + 5, y, box.size.x - 10, 3), edge)
		_gem(Vector2(cx,y), 6, edge)
	var key := Rect2(x + 3, y + 3, 20, 21)
	draw_rect(key, GOLD if active and not dead else INK)
	_label(str(u.party_index + 1), x + 13, y + 13, 14, INK if active and not dead else IVORY, true)
	var order := _status(u)
	var tag := "阵亡" if dead else _portrait_role(u, active)
	var accent := RED if dead else (GOLD if active else MINT)
	var life := Color("aa4645") if u.hp < u.max_hp * 0.3 else Color("207d60")
	if compact:
		_label(tag if order == "待命" else order, cx, y + 56, 13, accent, true)
		_bar(Rect2(x + 6, y + 67, box.size.x - 12, 10), u.hp, u.max_hp, life, false)
		_bar(Rect2(x + 6, y + 80, box.size.x - 12, 6), u.mp, u.max_mp, Color("397bb5"), false)
	else:
		var mid := x + (box.size.x + 60) / 2
		_label(u.name, mid, y + 16, 16, RED if dead else IVORY, true)
		_bar(Rect2(x + 66, y + 30, box.size.x - 74, 17), u.hp, u.max_hp, life, true)
		_bar(Rect2(x + 66, y + 50, box.size.x - 74, 17), u.mp, u.max_mp, Color("285c91"), true)
		_label(tag, x + 35, y + 78, 13, accent, true)
		if not dead: _label(order, mid, y + 78, 13, MIST)


func _tile(box: Rect2, icon: Texture2D, key: String, title: String, left: float, active := false) -> void:
	var p := box.get_center()
	_plate(box, WASH if active or _hover(box) else INK, GOLD if active or _hover(box) else RIM)
	if icon: draw_texture_rect(icon, Rect2(p.x - 21, p.y - 36, 44, 44), false)
	draw_rect(Rect2(box.position + Vector2(2,2), Vector2(21,21)), SLATE)
	_label(key, box.position.x + 12, box.position.y + 12, 14, GOLD, true)
	if left > 0:
		draw_rect(Rect2(p.x - 23, p.y - 37, 48, 48), Color("08151dcc"))
		_label("%.1f" % left, p.x, p.y - 12, 18, IVORY, true)
	_label(title, p.x, p.y + 26, 15, GOLD if active else IVORY, true)


func _actions(b) -> void:
	var h: Dictionary = b.hero
	var q: Dictionary = b.abilities()[0]
	_tile(SKILL, q.icon, "Q", q.name, h.cd[0], game.aim_slot == 0)
	_tile(POTION, HEALTH, "Z", "药剂 ×%d" % h.potions, h.potion_left)
	_tile(STANCE, HOLD if h.hold else ATTACK, "H", "原地警戒" if h.hold else "范围普攻", 0.0)
	var spent: bool = game.slow_left <= 0
	var accent := MIST if spent else (GOLD if game.slowing else MINT)
	_label("按住 Shift", 891, 630, 15, MIST if spent else IVORY, true)
	_label("已用尽" if spent else ("慢时中" if game.slowing else "慢时"), 980, 630, 15, accent, true)
	_label("%.1f 秒" % game.slow_left, 1066, 630, 16, accent, true)
	for i in 6:
		var r := Rect2(850 + i * 42, 649, 36, 12)
		draw_rect(r, INK)
		var w := roundf(34 * clampf(game.slow_left - i, 0.0, 1.0))
		if w > 0:
			draw_rect(Rect2(r.position + Vector2.ONE, Vector2(w,10)), accent.darkened(0.3))
			draw_rect(Rect2(r.position + Vector2.ONE, Vector2(w,2)), accent)
	_button(FOCUS, "回到主控  ·  空格")


func map_region(b) -> Rect2:
	return Rect2(Vector2.ZERO,b.world_extent)


func map_frame(_area: Rect2) -> Rect2:
	return MAP


func map_target(b, point: Vector2) -> Vector2:
	var area := map_region(b)
	var frame := map_frame(area)
	return area.position + (point-frame.position) / frame.size * area.size


func _map_pos(area: Rect2, world: Vector2) -> Vector2:
	var frame := map_frame(area)
	return (frame.position + (world-area.position) / area.size * frame.size).round()


func _map_sight(_battle, area: Rect2) -> Rect2:
	return area


func _map_obstacle(p: Vector2, tint: Color) -> void:
	draw_circle(p, 2, tint)


func _map_background(b, area: Rect2) -> void:
	draw_rect(MAP, Color("213e3c"))
	for i in 3:
		draw_rect(Rect2(MAP.position + Vector2(35 * (i + 1), 0), Vector2(1,96)), Color("ffffff0b"))
		draw_rect(Rect2(MAP.position + Vector2(0, 24 * (i + 1)), Vector2(140,1)), Color("ffffff0b"))
	for tree in b.obstacles:
		if area.has_point(tree.pos):
			_map_obstacle(_map_pos(area,tree.pos), Color("4d6b4d") if tree.kind == "tree" else Color("52656a"))
	if b.mode != "practice":
		var fog: Texture2D = b.exploration.fog()
		var scale_factor: Vector2 = fog.get_size() / b.world_extent
		draw_texture_rect_region(fog,MAP,Rect2(area.position*scale_factor,area.size*scale_factor))


func _map(b) -> void:
	var area := map_region(b)
	var frame := map_frame(area)
	_plate(MAP.grow(5), INK, GOLD if _hover(frame) else BRASS)
	_map_background(b,area)
	var z: float = maxf(0.01, game.field.scale.x)
	var cam := Rect2(_map_pos(area, (VIEW.position - game.field.position) / z), (VIEW.size / z) / area.size * frame.size)
	cam = cam.intersection(frame)
	if cam.has_area():
		draw_rect(cam, Color("ffffff1c"))
		draw_rect(cam, IVORY, false, 1)
	var sight := _map_sight(b,area)
	for enemy in b.enemies:
		if enemy.hp > 0 and sight.has_point(enemy.pos) and b.visible_at(enemy.pos):
			_gem(_map_pos(area,enemy.pos), 3, RED)
	for u in b.party:
		if u.hp > 0: draw_circle(_map_pos(area,u.pos), 2, MINT)
	if b.hero.hp > 0:
		var point := _map_pos(area,b.hero.pos)
		draw_circle(point, 4, INK)
		draw_circle(point, 3, GOLD)


func _prompt(b) -> void:
	var hint: String = game.toast
	if game.aim_slot == 0: hint = "%s  ·  左键确认方向" % b.abilities()[0].name
	if game.aim_slot == 0 and VIEW.has_point(game.cursor):
		var point: Vector2 = game.cursor-game.field.position
		if b.hero.pos.distance_to(point)>b.reach(0):
			if b.skill_id(0)==b.Book.WAVE:
				hint = "炎潮  ·  左键确认后，术士会先走入射程"
			else:
				hint = "%s  ·  超出射程，左键仍会原地出手" % b.abilities()[0].name
	if _hover(MAP): hint = "左键移动视角    右键指挥主控前往"
	elif _hover(LESS) or _hover(MORE): hint = "调整人数会重开本场"
	elif _hover(SKILL): hint = "%s  ·  消耗 %d 法力    左键确认施法" % [b.abilities()[0].name, b.cost(0)]
	elif _hover(POTION): hint = "主控恢复 35% 生命    每名队员独立消耗和冷却"
	elif _hover(STANCE): hint = "切换这名队员的警戒方式    队友不会自行施法或用药"
	else:
		for u in b.party:
			if _hover(_member(u.party_index, b.party.size())):
				hint = "%s  ·  阵亡" % u.name if u.hp <= 0 else "%s   %s    生命 %d / %d    法力 %d / %d" % [
					u.name, _status(u), ceili(u.hp), roundi(u.max_hp), ceili(u.mp), roundi(u.max_mp)]
	if hint.is_empty(): return
	var width := _plain.get_string_size(hint,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x + 40
	_plate(Rect2(640 - floorf(width/2), 557, width, 37), Color("08151df2"), BRASS)
	_label(hint, 640, 575, 16, IVORY)


func _help() -> void:
	draw_rect(Rect2(0,0,1280,720), Color("020c17ae"))
	_plate(Rect2(304,123,672,454), SLATE, BRASS, 8)
	_label("战斗暂停", 640, 162, 25, GOLD, true)
	var rows := [
		["1 – 6  /  头像", "切换主控。队友会继续执行已确认的指令。"],
		["右键  /  A  /  S", "点地移动，点敌追击。A 攻击移动，S 停止。"],
		["Q  /  左键", "瞄准后左键确认。右键或切人取消瞄准。"],
		["H  /  Z", "H 切换警戒与范围普攻，Z 使用生命药剂。"],
		["按住 Shift", "战斗降至四分之一速。全队共用 6 秒，本局不回复。"],
		["中键拖动  /  空格", "拖动视角，按空格回到主控。小地图左键看路，右键移动。"],
		["F1 – F3  /  R", "换场或重开。按 ＋ 或 － 调整人数并重开。"]
	]
	for i in rows.size():
		var y := 213 + i * 39
		draw_rect(Rect2(338,y - 20,604,1), WASH)
		_label(rows[i][0], 420, y, 15, MINT, true)
		_label(rows[i][1], 716, y, 15, IVORY)
	_button(RESUME, "继续战斗    Esc", true, true)


func _result_summary(b, survivors: int) -> String:
	return "存活 %d / %d 人      用时 %s      慢时剩余 %.1f 秒" % [survivors, b.party.size(), _time(b), game.slow_left]


func _win_title(b) -> String:
	return ["练习完成","首营已清除","已击退追兵"][MODES.find(b.mode)]


func _result(b) -> void:
	draw_rect(Rect2(0,64,1280,656), Color("020c1799"))
	_plate(Rect2(310,90,660,494), SLATE, BRASS, 8)
	var won: bool = b.phase == "won"
	var survivors := 0
	for u in b.party:
		if u.hp > 0: survivors += 1
	_label(_win_title(b) if won else "小队全员阵亡", 640, 135, 27, GOLD if won else RED, true)
	_label(_result_summary(b, survivors), 640, 175, 16, IVORY)
	var xs := [414,530,618,698,775,844,909]
	var labels := ["队员","伤害","承伤","耗蓝","施法","用药","指令"]
	var pitch := mini(62,258/b.party.size())
	var y: int = 222 + (6-b.party.size()) * 5
	for j in labels.size(): _label(labels[j],xs[j],y,15,MIST)
	for u in b.party:
		y += pitch
		var row := Rect2(332,y-19,616,38)
		draw_rect(row,WASH if u.party_index%2==0 else INK)
		draw_texture_rect(u.build.portrait_override(),Rect2(342,y-16,32,32),false,Color.WHITE if u.hp>0 else MIST.darkened(0.5))
		var name_text := "%d  %s" % [u.party_index+1,u.name]
		_label(name_text,427,y,15,IVORY if u.hp>0 else RED,true)
		var values := [roundi(u.dealt),roundi(u.taken),roundi(u.mana_spent),u.fired,u.potions_used,u.orders]
		for j in values.size(): _label(str(values[j]),xs[j+1],y,16,MINT if j==0 else IVORY)
	_button(RETRY, "再试一次    R", true, true)
