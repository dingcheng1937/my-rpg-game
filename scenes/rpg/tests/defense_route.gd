extends RefCounted
## A repeatable player for the headless routes and rendered replay. Only
## commands, visible targets and the same supply/forge actions as the HUD.
const Formation = preload("res://scenes/rpg/tactics/formation.gd")
var split: bool
var early: bool
var stage := ""
var arrival := -1
var defended_while_away := false
var used_heal := false
var log_lines: Array[String] = []


func _init(hold_line: bool, challenge_early := false) -> void:
	split = hold_line
	early = challenge_early


func _record(b, label: String) -> void:
	log_lines.append("%6.1f s  %-10s base=%d  hp=%s  gold=%d" % [b.clock,label,b.base_hp,
		b.party.map(func(h): return roundi(h.hp)),b.economy.gold])


func _go(b, team: Array, point: Vector2) -> void:
	var goals := Formation.destinations(b,team,point)
	for h in team: b.command_for(h,"move",goals[h.id])


func _fight(b, team: Array, foes: Array) -> void:
	var target := {}
	var best := INF
	for u in foes:
		if u.hp<=0 or not b.visible_at(u.pos) or u.get("item_invulnerable",false): continue
		var value: float = u.hp
		if u.kind in ["sniper","healer"]: value -= 1000
		if u.get("siege",false): value += u.pos.distance_to(b.fire_pos)*2.0
		if value < best:
			target = u
			best = value
	if target.is_empty():
		for h in team:
			if h.order!="idle" or h.hp<=0: continue
			if h.pos.distance_to(b.fire_pos)>205 and foes[0].get("siege",false):
				b.command_for(h,"move",b.fire_pos+Vector2(95,30*h.party_index))
		return
	for h in team:
		if h.hp<=0 or h.order=="cast" or h.stun>0: continue
		var distance: float = h.pos.distance_to(target.pos)
		if h.build.ranger and target.get("ward",0.0)>0 and b.economy.item_id(h,0)==98:
			b.command_for(h,"item_0",target.pos,target.id)
		if h.build.ranger and b.is_boss_unit(target) and target.cast=="slam":
			if b.economy.item_id(h,0)==169 and b.command_for(h,"item_0",h.pos+Vector2(0,120)):
				continue
			if b.command_for(h,"ability",b.ability_point(h,h.pos+Vector2(0,150))):
				continue
		if h.hero_id==b.Profiles.MAGE and distance<180 and (target.cast!="" or foes.size()>=3):
			if b.command_for(h,"ability",target.pos): continue
		if distance<=(90.0 if h.build.melee else 235.0) and b.command_for(h,"cast",target.pos):
			continue
		b.command_for(h,"attack",target.pos,target.id)


func _cover(b, team: Array) -> void:
	var front: Vector2 = b.fire_pos+Vector2(115,0)
	if stage!="defend":
		stage = "defend"
		_go(b,team,front)
	var attackers: Array = b.enemies.filter(func(u):return u.get("siege",false))
	if not attackers.is_empty():
		_fight(b,team,attackers)
		arrival = b.wave
	elif arrival>0:
		_record(b,"wave "+str(arrival))
		_go(b,team,front)
		arrival = -1


func _aid(b) -> void:
	var mage: Dictionary = b.party[2]
	if b.party.any(func(h):return h.hp>0 and h.hp<h.max_hp*0.60):
		if b.economy.item_id(mage,0)==107 and b.command_for(mage,"item_0"):
			used_heal = true
	for h in b.party:
		if h.hp>0 and h.hp<h.max_hp*0.53: b.command_for(h,"potion")


func decide(b) -> void:
	if b.phase!="fight" or b.boss_dead: return
	var team: Array = b.party.slice(1) if split else b.party
	if stage=="":
		_record(b,"start")
		if split: b.command_for(b.party[0],"ability",b.fire_pos+Vector2(70,0))
		stage = "near"
		_go(b,team,b.near_pos)
	_aid(b)
	if not b.near_cleared:
		_fight(b,team,b.near_camp.members)
		return
	if stage=="near":
		_record(b,"near")
		stage = "far"
		b.economy.claim_mail(b,0)
		b.economy.buy(b,2,104 if early else 107)
		_go(b,team,b.far_pos)
	if not b.far_cleared:
		_fight(b,team,b.far_camp.members)
		if split and b.party[0].guarding and b.party[0].taken>0: defended_while_away = true
		return
	if stage=="far":
		_record(b,"far")
	if b.economy.item_id(b.party[1],0)<0:
		b.economy.buy(b,1,169 if split else 98)
	# Wait for the all-clear before leaving, including on the optional
	# seventh-wave challenge. The clock and enemies keep moving as usual.
	if early and b.can_summon() and b._waves.is_empty(): b.summon_boss()
	if b.boss.is_empty() or (stage!="flag" and not b._waves.is_empty()):
		_cover(b,team)
		return
	if stage!="flag":
		if split:
			if stage!="resupply":
				stage = "resupply"
				_go(b,team,b.fire_pos)
				return
			if team.any(func(h): return h.pos.distance_to(b.fire_pos)>b.FIRE_RADIUS): return
			for h in team:
				b.economy.rest(b,h.party_index)
		_record(b,"depart")
		stage = "flag"
		_go(b,team,b.boss_pos)
	if early and b.boss.cast=="slam":
		b.command_for(b.party[2],"item_0",b.boss.pos,b.boss.id)
	_fight(b,team,[b.boss])
