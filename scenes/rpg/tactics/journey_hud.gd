extends "res://scenes/rpg/tactics/tactics_hud.gd"

const Items = preload("res://scenes/hunt/items.gd")
const ROUTE := Rect2(947,74,317,98)
const GOAL := Rect2(957,83,167,36)
const FIRE := Rect2(1132,83,122,36)
const REWARD := Rect2(957,127,167,36)
const REST := Rect2(1132,127,122,36)
const CANCEL := Rect2(415,434,214,46)
const CONFIRM := Rect2(651,434,214,46)
const LATER := Rect2(534,465,212,42)
const PIN := Vector2(0,-9)


func _goal_label(b) -> String:
	if b.mode != "journey": return super(b)
	return "赤旗守卫" if b.camp_cleared else "岗哨守卫"


func _win_title(b) -> String:
	return "已攻克赤旗营地" if b.mode == "journey" else super(b)


func _result_summary(b, survivors: int) -> String:
	if b.mode != "journey": return super(b, survivors)
	return "存活 %d / %d 人      休整 %d 次      远征用时 %s" % [survivors, b.party.size(), b.rests, _time(b)]


func _recipient(i: int, n: int) -> Rect2:
	return Rect2(640 - 64 * n + 128 * i + 4, 285, 120, 151)


func action_at(p: Vector2) -> Array:
	var b = game.battle
	if b.mode != "journey" or game.paused or b.phase != "fight": return super(p)
	if game.journey_dialog == "rest":
		if CANCEL.has_point(p): return ["dismiss"]
		if CONFIRM.has_point(p): return ["confirm_rest"]
		return []
	if game.journey_dialog == "reward":
		if LATER.has_point(p): return ["dismiss"]
		for i in b.party.size():
			if _recipient(i,b.party.size()).has_point(p) or _member(i,b.party.size()).has_point(p):
				return ["equip",i]
		return []
	if GOAL.has_point(p): return ["goal"]
	if FIRE.has_point(p): return ["fire"]
	if REST.has_point(p): return ["rest"]
	if REWARD.has_point(p) and b.camp_cleared and b.reward_owner < 0: return ["reward"]
	if ROUTE.has_point(p): return ["ignore"]
	return super(p)


func map_region(b) -> Rect2:
	if b.mode != "journey": return super(b)
	# Zoom to the road, returning to the full chart for off-road exploration.
	# Keep the same transform for symbols, fog, camera and mouse orders.
	var middle: Vector2 = (b.fire_pos+b.elite_pos)*0.5
	var area := Rect2(middle-MAP.size*7, MAP.size*14)
	if not area.has_point(VIEW.get_center()-game.field.position): return super(b)
	for h in b.party:
		if h.hp > 0 and not area.grow(-48).has_point(h.pos): return super(b)
	return area


func map_target(b, point: Vector2) -> Vector2:
	if b.mode == "journey":
		var area := map_region(b)
		# Click the map pin to reach the landmark itself, not the ground
		# at its raised label. This is particularly important for resting.
		var pins: Array[Vector2] = [b.fire_pos]
		if not b.camp.members.is_empty(): pins.append(b.camp_pos)
		if b.camp_cleared: pins.append(b.elite_pos)
		for pos in pins:
			if point.distance_to(_map_pos(area,pos)+PIN) <= 7: return pos
	return super(b,point)


func _map(b) -> void:
	super(b)
	if b.mode != "journey": return
	var area := map_region(b)
	# Raise the symbols above the party's dots so the active hero stays visible.
	var flame := _map_pos(area, b.fire_pos) + PIN
	_gem(flame,7,INK)
	_gem(flame,5,Color("f77839"))
	_gem(flame + Vector2.DOWN,3,GOLD)
	if not b.camp.members.is_empty():
		var post := _map_pos(area, b.camp_pos) + PIN
		_gem(post,6,INK)
		_gem(post,4,IVORY)
		_gem(post,2,INK)
	if b.camp_cleared:
		var flag := _map_pos(area, b.elite_pos) + PIN
		for offset: int in [-3,3]:
			var mark := flag + Vector2.RIGHT * offset
			_gem(mark,6,INK)
			_gem(mark,4,RED)


func _waypoint(rect: Rect2, key: String, title: String, delta: Vector2, tint: Color) -> void:
	var y := rect.get_center().y
	_plate(rect, WASH.lightened(0.1) if _hover(rect) else WASH, GOLD if _hover(rect) else RIM)
	var x := rect.position.x
	_label(key,x + 17,y,15,tint,true)
	draw_rect(Rect2(x+32,y-8,1,16),RIM)
	_label(title,rect.get_center().x + 1,y,15,IVORY,true)
	var p := Vector2(rect.end.x-18,y)
	if delta.length() < 45:
		_gem(p,4,tint)
		return
	var d := delta.normalized()
	var side := Vector2(-d.y,d.x)
	draw_line(p-d*7,p+d*6,tint,2,true)
	draw_line(p+d*7,p+side*6,tint,2,true)
	draw_line(p+d*7,p-side*6,tint,2,true)


func _route(b) -> void:
	_plate(ROUTE, Color("08151dea"), BRASS)
	var next: Vector2 = b.elite_pos if b.camp_cleared else b.camp_pos
	_waypoint(GOAL,"G","赤旗营地" if b.camp_cleared else "林道岗哨",next-b.hero.pos,RED if b.camp_cleared else IVORY)
	_waypoint(FIRE,"B","篝火",b.fire_pos-b.hero.pos,GOLD)
	var ready: bool = not game.tactical_pause and b.rest_blocker().is_empty()
	_button(REST,"F   休整",ready,ready)
	if b.reward_owner >= 0:
		draw_texture_rect(Items.icon(b.MAIL),Rect2(965,132,26,26),false)
		_label("%d 号已穿锁子甲" % (b.reward_owner+1),1059,145,14,GOLD,true)
	elif b.camp_cleared:
		var claim: bool = b.reward_available() and not game.tactical_pause
		_button(REWARD,"E   分配锁子甲",claim,claim)
	else:
		var alive := 0
		var gathered := 0
		for h in b.party:
			if h.hp <= 0: continue
			alive += 1
			if h.pos.distance_to(b.fire_pos) <= b.FIRE_RADIUS: gathered += 1
		_label("战斗中" if b.in_combat else "篝火旁   %d / %d 人" % [gathered, alive],1040,145,15,RED if b.in_combat else MIST)


func _prompt(b) -> void:
	if b.mode != "journey":
		super(b)
		return
	if game.journey_dialog == "rest":
		_rest_dialog(b)
		return
	if game.journey_dialog == "reward":
		_reward_dialog(b)
		return
	_route(b)
	super(b)


func _route_hint(b) -> String:
	if b.mode != "journey": return ""
	if _hover(GOAL): return "查看当前目标    右键点击地面或敌人，指挥选中队员前进"
	if _hover(FIRE): return "查看篝火    Ctrl + A 全选，右键点篝火旁的空地集合"
	if _hover(REST):
		if game.tactical_pause: return "先按 P 恢复战斗，再确认休整"
		var reason: String = b.rest_blocker()
		return reason if reason != "" else "全队恢复并复活阵亡队友，林道岗哨的守卫也会返回"
	if _hover(REWARD) and b.camp_cleared:
		if b.reward_owner >= 0: return "%s 的锁子甲    %s" % [b.party[b.reward_owner].name,Items.desc(b.MAIL)]
		return "脱战后把锁子甲交给一名存活队员，本局只能领取一次"
	return ""


func _rest_dialog(b) -> void:
	var fallen := 0
	var missing := 0
	var used := 0
	for h in b.party:
		if h.hp <= 0: fallen += 1
		else: missing += roundi(h.max_hp)-ceili(h.hp)
		used += 2-h.potions
	draw_rect(Rect2(0,0,1280,720),Color("020c17b8"))
	_plate(Rect2(370,191,540,322),SLATE,BRASS,8)
	_label("在篝火旁休整？",640,239,25,GOLD,true)
	_plate(Rect2(409,278,462,56),INK,RIM)
	var labels := ["复活 %d 人" % fallen,"恢复 %d 生命" % missing,"补充 %d 瓶药" % used]
	for i in labels.size():
		_label(labels[i],486+154*i,306,16,MINT,true)
		if i>0: draw_rect(Rect2(409+154*i,294,1,24),RIM)
	_label("全队回满生命与法力，每人补至两瓶药剂。",640,365,16,IVORY)
	_label("林道岗哨重新驻防，首营奖励不会重复发放。",640,396,16,GOLD)
	_button(CANCEL,"暂不休整   Esc")
	_button(CONFIRM,"确认休整   Enter",true,true)


func _reward_dialog(b) -> void:
	var n: int = b.party.size()
	var width := maxi(526,128*n+56)
	draw_rect(Rect2(0,0,1280,720),Color("020c17b8"))
	_plate(Rect2(640-width/2.0,145,width,390),SLATE,BRASS,8)
	draw_texture_rect(Items.icon(b.MAIL),Rect2(519,174,50,50),false)
	_label("锁子甲",633,198,24,GOLD,true)
	_label(Items.desc(b.MAIL),722,200,15,MINT,true)
	_label("点选存活队员或按头像编号，确认后本局不能更换。",640,251,16,IVORY)
	for h in b.party:
		var box := _recipient(h.party_index,n)
		var cx := box.get_center().x
		var dead: bool = h.hp <= 0
		var over := not dead and _hover(box)
		_plate(box,INK if dead else (WASH.lightened(0.15) if over else WASH),GOLD if over else RIM)
		draw_texture_rect(h.build.portrait_override(),Rect2(cx-31,297,62,62),false, MIST.darkened(0.5) if dead else Color.WHITE)
		draw_rect(Rect2(cx-51,293,22,22),GOLD if over else INK)
		_label(str(h.party_index+1),cx-40,304,14,INK if over else GOLD,true)
		_label(h.name,cx,380,16,RED if dead else IVORY,true)
		_label("阵亡" if dead else "护甲 %.1f" % h.build.stats.armor,cx,410,14,RED if dead else MINT)
	_button(LATER,"稍后分配   Esc")
