extends "res://scenes/hunt/hud.gd"
## The numbers on the map and the tracker use the same authored order.
## Combat, skill, equipment and reward controls are shared with the hunt.

const SCROLL := preload("res://Sprites/Ui/Skill Icon/Items & Weapon/Scroll.png")
const JADE := Color("214b45")


func _details(id: int, rank: int) -> String:
	var row: Dictionary = Book.ALL[id]
	var slot: int = l.slots.find(id)
	if row.target == "passive" or (slot in [0,1,2,3] and rank == l.known.get(id,0)):
		return super._details(id,rank)
	# A draft card can preview a rank that the hero cannot cast yet.
	var cost: int = l.balance.skill_cost(id,row.cost[rank-1])
	return "%s   ·   %d 法力   ·   %s 秒冷却" % [TARGET_LABELS[row.target],cost,str(float(row.cd[rank-1])).trim_suffix(".0")]


func _marker(at: Vector2, number: int, done: bool, hover: bool) -> void:
	var color := TEAL if done else GOLD
	draw_circle(at,12,INK)
	draw_circle(at,10,PAPER if hover else color)
	if done:
		draw_line(at+Vector2(-5,0),at+Vector2(-1,4),INK,2)
		draw_line(at+Vector2(-1,4),at+Vector2(5,-4),INK,2)
	else:
		_label(str(number),at.x,at.y,14,INK,true,true,17)


func _top() -> void:
	var run = b.adventure
	draw_rect(Rect2(0,0,1280,60),DEEP)
	draw_rect(Rect2(0,57,1280,3),TRIM)
	_icon(CREST,17,11,36)
	_label(run.title,64,28,22,PAPER,false,true,90)
	_label(_clock(b.clock),163,29,17,SUB,false,true,64)
	for x in [238,858,1048]:
		draw_rect(Rect2(x,13,1,32),HAIR)
	_label("目标",256,29,15,SUB)
	var progress := "%d / %d" % [run.completed,run.required]
	if run.unlocked: progress = "达成"
	_label(progress,315,29,17,TEAL if run.unlocked else GOLD,true,true,48)
	var two_rows: bool = run.objectives.size() > 4
	var width: float = 168.0 if two_rows else 504.0 / run.objectives.size()
	for i in run.objectives.size():
		var goal: Dictionary = run.objectives[i]
		var x: float = 361 + (i % 3 if two_rows else i)*width
		var y := (16 if i < 3 else 42) if two_rows else 29
		var over := _map_pos(goal.pos).distance_to(game.cursor) <= 11
		_marker(Vector2(x,y),i+1,goal.done,over)
		_label(goal.title,x+17,y,16,TEAL if goal.done else (GOLD if over else TEXT),false,over,width-35)
	var defeated: bool = b.phase == "won"
	var color := TEAL if defeated else (RED if run.unlocked else SUB)
	_icon(FACES.boss,875,10,38,Color.WHITE if run.unlocked else Color("859597"))
	_label(run.boss_name,925,17,16,PAPER,false,true,113)
	var status := "还需 %d 项" % (run.required-run.completed)
	if run.unlocked: status = "已击败" if defeated else "前往挑战"
	_label(status,925,40,14,color,false,false,113)
	_button(Rect2(1063,10,84,37),"静音 M" if game.muted else "音效 M","sound",false,14)
	_button(Rect2(1152,10,110,37),"暂停  Esc","back",false,14)


func _minimap() -> void:
	var area: Rect2 = game.field.map_rect
	var run = b.adventure
	_panel(area.grow(7),DEEP,TRIM)
	draw_rect(area,Color("598451"))
	for o in b.obstacles: draw_circle(_map_pos(o.pos),3,JADE)
	draw_texture_rect(b.exploration.fog(),area,false)
	# The route markers are known before the terrain is explored. Enemies
	# and treasure still respect the visibility rules of the battlefield.
	for road: PackedVector2Array in run.paths:
		for i in range(1,road.size()):
			draw_line(_map_pos(road[i-1]),_map_pos(road[i]),Color(GOLD,0.42),1)
	for ward in b.supplies.wards:
		var radius: float = b.exploration.WARD_SIGHT if ward.item == 200 else 260.0
		var spot := _map_pos(ward.pos)
		draw_circle(spot,radius*area.size.x/b.WORLD_SIZE.x,Color(TEAL,0.18))
		_gem(spot,3,TEAL)
	var camera: Vector2 = game.VIEW.position - game.field.position
	var rect := Rect2(_map_pos(camera), game.VIEW.size/b.WORLD_SIZE*MAP.size)
	draw_rect(rect,Color("96d8a822"))
	draw_rect(rect,Color("a3d3bc"),false,1)
	var hint := "点击小地图前往目标"
	if l.near_shop: hint = "神秘商店    F / C"
	for squad in b.squads:
		if squad.boss: continue
		var seen := _seen_members(squad)
		if seen.is_empty(): continue
		var p := _map_pos(seen[0].pos)
		_gem(p,4,RED if squad.level > l.level else PAPER)
		if p.distance_to(game.cursor) < 7: hint = "Lv.%d 小队  ·  可见 %d 人" % [squad.level,seen.size()]
	for chest in b.chests:
		if not b.visible_at(chest.pos): continue
		var p := _map_pos(chest.pos)
		draw_rect(Rect2(p-Vector2(3,3),Vector2(7,7)),GOLD)
		if p.distance_to(game.cursor) < 6: hint = "Lv.%d 宝箱" % chest.level
	var boss: Dictionary = b.enemy(run.boss_id)
	if not boss.is_empty():
		var p := _map_pos(boss.pos)
		_gem(p,14,INK)
		_gem(p,12,HUNTER)
		_icon(FACES.boss,p.x-9,p.y-9,18)
		if p.distance_to(game.cursor) <= 12: hint = "挑战  " + run.boss_name
	for i in run.objectives.size():
		var goal: Dictionary = run.objectives[i]
		var p := _map_pos(goal.pos)
		var over := p.distance_to(game.cursor) <= 11
		_marker(p,i+1,goal.done,over)
		if over: hint = goal.title + ("  ·  已完成" if goal.done else "  ·  前往")
	if b.exploration.shop_found:
		var p := _map_pos(run.shop_pos)
		_gem(p,10,INK)
		_gem(p,8,GOLD)
		_gem(p,4,JADE)
		if p.distance_to(game.cursor) <= 11: hint = "神秘商店  ·  前往"
	var player := _map_pos(b.hero.pos)
	draw_circle(player,6,INK)
	draw_circle(player,4,TEAL)
	var footer := Rect2(area.position.x-7,area.end.y+10,area.size.x+14,28)
	_cut(footer,DEEP)
	_label(hint,footer.get_center().x,footer.get_center().y,14,GOLD,true,false,202)
	if not boss.is_empty() and b.visible_at(boss.pos):
		var origin := Vector2(footer.position.x,footer.end.y+4)
		_cut(Rect2(origin,Vector2(footer.size.x,38)),DEEP)
		_label(run.boss_name,origin.x+10,origin.y+14,14,RED,false,true,106)
		_label("%d / %d" % [ceili(boss.hp),ceili(boss.max_hp)],origin.x+160,origin.y+14,13,TEXT,true,false,90)
		draw_rect(Rect2(origin+Vector2(9,26),Vector2(194,5)),HAIR)
		draw_rect(Rect2(origin+Vector2(9,26),Vector2(194*boss.hp/boss.max_hp,5)),HUNTER)


func _departure() -> void:
	var run = b.adventure
	_panel(Rect2(22,82,394,370),DEEP,TRIM)
	_icon(SCROLL,42,103,30)
	_label("选择英雄",83,116,21,PAPER,false,true)
	_label("H 切换",180,117,14,TEAL)
	if game.maps.size() > 1:
		_button(Rect2(248,98,147,37),"切至%s   Tab" % game.next_map_title(),"switch_map",false,14)
	for i in HEROES.size():
		var row: Array = HEROES[i]
		var r := Rect2(43+i*121,151,111,115)
		var active: bool = game.hero_index == i
		var over := _hit(r,"hero",i)
		var color := GOLD if active else (TEAL if over else HAIR)
		_panel(r,Color("393126") if active else INNER,color)
		var cx := r.get_center().x
		_icon(row[3],cx-28,160,56)
		_label(row[0],cx,229,16,PAPER if active else TEXT,true,true)
		_label(row[1],cx,250,13,GOLD if active else SUB,true)
		if active: _gem(Vector2(cx,r.position.y),5,GOLD)
	_label(HEROES[game.hero_index][2],43,290,16,TEAL,false,true,352)
	draw_rect(Rect2(43,312,352,1),HAIR)
	_label("任选 %d 项目标，解锁首领「%s」。" % [run.required,run.boss_name],43,335,16,PAPER,false,true,352)
	_label("小地图上的金色编号与上方目标一一对应。",43,360,15,SUB,false,false,352)
	_button(Rect2(43,382,151,49),"快速施法  T" if game.quick_cast else "手动施法  T","quick",false,15)
	_button(Rect2(204,382,190,49),"出发    空格","go",true,18)


func _overlay() -> void:
	match game.screen:
		"pause": _adventure_help()
		"won","lost": _adventure_result(game.screen == "won")
		_: super._overlay()


func _adventure_help() -> void:
	var run = b.adventure
	var rows := [
		["本图目标","任选 %d 项不同目标，解锁并击败「%s」。" % [run.required,run.boss_name]],
		["小地图","点击编号前往目标。绿色对勾表示完成，红色头像标记首领。"],
		HELP_ROWS[0],HELP_ROWS[1],HELP_ROWS[2],HELP_ROWS[3],
		["B 背包 / C 商店","随时购买基础装备。在神秘商店附近可购买高级材料。"],
		HELP_ROWS[5],
	]
	_panel(Rect2(289,81,702,556),DEEP,TRIM)
	_label(run.title + "  ·  暂停",339,135,27,PAPER,false,true,338)
	_label(("快速施法" if game.quick_cast else "手动施法")+"   ·   F11 全屏   ·   M 音效",694,136,15,SUB)
	for i in rows.size():
		var y := 199 + i*43
		draw_rect(Rect2(338,y-22,604,1),HAIR)
		_label(rows[i][0],339,y,15,GOLD,false,true)
		_label(rows[i][1],495,y,15,TEXT,false,false,448)
	_button(Rect2(348,551,248,52),"重新开始","restart")
	_button(Rect2(628,551,301,52),"继续冒险    Esc","go",true)


func _adventure_result(won: bool) -> void:
	var run = b.adventure
	var accent := GOLD if won else RED
	_panel(Rect2(368,148,544,424),DEEP,accent)
	_label(run.title,640,188,18,accent,true,true)
	_label("冒险成功" if won else "英雄倒下了",640,231,31,PAPER,true,true)
	var summary: String = "击败了「%s」" % run.boss_name if won else b.last_event
	_label(summary,640,273,17,TEAL if won else RED,true,false,446)
	draw_rect(Rect2(414,305,452,1),HAIR)
	var stats := [
		["用时",_clock(b.clock)],["等级",str(l.level)],
		["击杀",str(b.kills)],["目标","%d / %d" % [run.completed,run.objectives.size()]]
	]
	for i in stats.size():
		var x := 472+i*112
		_label(stats[i][0],x,336,15,SUB,true)
		_label(stats[i][1],x,368,22,PAPER,true,true)
	draw_rect(Rect2(414,395,452,1),HAIR)
	_label("已完成的目标",640,421,14,SUB,true)
	var names := PackedStringArray()
	for goal in run.objectives:
		if goal.done: names.append(goal.title)
	_label("  ·  ".join(names) if not names.is_empty() else "无",640,450,16,TEAL,true,false,462)
	_button(Rect2(498,490,284,54),"重新出发    空格","restart",true,18)
