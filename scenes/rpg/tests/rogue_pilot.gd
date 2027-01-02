extends RefCounted
## A player-command driver. Never writes a unit stat, timer, seed, hand, drop
## or spawn. It navigates to camp markers and targets only visible enemies.
const B = preload("res://scenes/rpg/survival/battle.gd")
const R = B.Rogue
const ITEMS = B.Items
const ROUTES := {
	"counter":[R.HELIX,R.SHELL,R.BLOOD,R.CALL,R.POLARITY,R.ANGEL],
	"carry":[R.HEADSHOT,R.FERVOR,R.BLOODLUST,R.GUSH,R.AIM,R.TRANCE,R.ASSASSINATE],
	"pack":[R.WOLVES,R.INNER_BEAST,R.OFFERING,R.TRANCE,R.BLOODLUST,R.WARD],
}
var style: String
var b: B
var learned := []
var seen := []
var casts := {}
var switches := 0
var downs := 0
var opened := 0
var previous_dead := 0
var first_ult := 0.0
var first_five := 0.0
var first_picks := []
var trail_xp := []
var trail_levels := []
var drafted := {}
var order_tick := 0
var next_purchase := 0
var returning := false
var last_rest := -1
var last_shop := 0.0
var first_round := 0.0
var rescues := 0
var kills_paid := {}
var duplicate := false


func _init(seed_value: int, count: int, route: String, world: B = null) -> void:
	b = world if world else B.new(seed_value,false,count,B.ROGUE)
	style = route
	for a in b.actors:
		a.killed.connect(_record_kill)
		a.cue.connect(_cast_released.bind(a.hero))


func _cast_released(kind: String, _p: Vector2, _to: Vector2, _amount: float, h: Dictionary) -> void:
	if not kind.begins_with("cast_"): return
	var id: int = h.action
	casts[id] = casts.get(id,0)+1
	if id>=R.CULL and first_ult==0: first_ult = b.clock


func _record_kill(id: int, _kind: String, _grade: String) -> void:
	if kills_paid.has(id): duplicate = true
	kills_paid[id] = true


func _select(index: int) -> void:
	if b.hero.party_index!=index and b.select_member(index): switches += 1


func _pick() -> bool:
	var g := b.growth
	var best := -INF
	var choice := []
	var opening := style=="trail"
	var favored: Array = ROUTES.get(style,[])
	seen.append(g.choices.duplicate())
	if g.choices.size()!=3: return false
	for id in g.choices:
		var school := R.school(id)
		var preferred := 0 if school==0 else (1 if school==1 else 2)
		if id in [R.WOLVES,R.SHELL,R.WORD,R.WARD,R.ANGEL,R.TRANCE,R.OFFERING]: preferred = 2
		if id in [R.CULL,R.POLARITY]: preferred = 0
		var pos := favored.find(id)
		for h in b.party:
			var rank: int = g.rank_after(h,id)
			if rank==0: continue
			var score := float(80-5*pos if pos>=0 else 0)
			var slot: int = g.suggested(h,id)
			if id in [R.BLOOD,R.WARD,R.HELIX,R.INNER_BEAST,R.SHRAPNEL,R.ARC,R.SHELL,R.WOLVES,R.OFFERING]: score += 8
			if slot<0:
				slot = g.sockets(id).back()
				score -= 120
			if rank>1: score += 4
			if h.party_index==preferred: score += 10
			if id>=R.CULL and first_ult==0 and id in [R.ANGEL,R.TRANCE]: score += 25
			if id>=R.CULL and first_ult==0 and h.mp>=g.rows[id].cost[0]: score += 15
			if opening:
				score = -g.choices.find(id)*15+(5 if h.party_index==preferred else 0)
				if id in [R.ANGEL,R.TRANCE]:
					score = 50+minf(1,h.mp/g.rows[id].cost[0])*30
				if g.suggested(h,id)<0: score -= 100
			score -= h.build.known.size()
			if score>best:
				best = score
				choice = [id,h.party_index,slot]
	if choice.is_empty() or not g.learn(b,choice[0],choice[1],choice[2]): return false
	learned.append(choice[0])
	drafted[choice[0]] = choice[1]
	return true


func _orders(a, foe: Dictionary) -> void:
	var h: Dictionary = a.hero
	var dist: float = h.pos.distance_to(foe.pos)
	var skills: Array = h.build.slots.slice(0,4)
	var order: Array = [R.WOLVES,R.OFFERING,R.SHELL,R.CALL,R.BONDS,R.SHRAPNEL,R.WARD,R.POLARITY,
		R.CULL,R.ANGEL,R.TRANCE,R.GRAVE,R.SEAL,R.GUSH,R.BLOODLUST,R.WORD,R.STORM,R.CASK,R.VACUUM,R.ARC,R.ASSASSINATE]
	for id in order:
		var slot := skills.find(id)
		if slot<0 or h.cd[slot]>0 or h.mp<a.cost(slot): continue
		if first_ult==0 and id<R.CULL and skills.any(func(key): return key>=R.CULL): continue
		var aim := foe
		var active: bool = b._by_squad[foe.squad_id].active
		match id:
			R.WOLVES,R.OFFERING:
				if dist>275: continue
			R.CALL,R.POLARITY:
				if dist>a.radius(slot): continue
			R.SHRAPNEL:
				if dist>248 or h.get("ammo",3)<1 or b.rogue_magic.events.any(func(e): return e.id==R.SHRAPNEL and e.pos.distance_to(foe.pos)<140): continue
			R.CULL:
				if foe.hp>250 or dist>a.reach(slot): continue
			R.TRANCE,R.ANGEL:
				if not active: continue
			R.WARD,R.GRAVE,R.SHELL,R.WORD,R.BLOODLUST:
				aim = b.party[1] if id==R.BLOODLUST and b.party.size()>1 else b.party[0]
				if aim.hp<=0 or h.pos.distance_to(aim.pos)>a.reach(slot): continue
				if id==R.GRAVE and aim.hp>aim.max_hp*0.25: continue
				if id in [R.WARD,R.WORD] and aim.hp>aim.max_hp*0.83: continue
				if dist>248: continue
			_:
				if dist>a.reach(slot): continue
		if b.command_for(h,"skill_%d"%slot,aim.pos,aim.id):
			_select(h.party_index)
			return
	if not a.chasing or a.target_id!=foe.id: b.command_for(h,"attack",foe.pos,foe.id)


func _shop() -> void:
	if b.clock<last_shop+0.8: return
	last_shop = b.clock
	for i in range(b.loadout.bag.size()-1,-1,-1):
		if b.loadout.bag[i].has("loot_value"): b.loadout.sell(i)
	var count := b.party.size()
	var steps := [[0,42],[2,107],[0,58],[1,62],[1,58],[1,113],[0,171],[1,131],[0,136],[2,154],[1,136],[0,131],[2,136],[1,140],[2,131],
		[0,158],[1,141],[0,154],[2,140],[0,140],[1,144]]
	if count==1: steps = [[0,42],[0,107],[0,58],[0,131],[0,136],[0,154],[0,140],[0,141]]
	if count>3:
		for i in range(3,count): steps.insert(6,[i,131])
	if next_purchase>=steps.size(): return
	var pair: Array = steps[next_purchase]
	var a := b.actors[mini(pair[0],count-1)]
	var l = a.loadout
	var slot: int = l.gear.find(-1)
	if slot<0: slot = l.gear.find(42)
	if slot<0:
		next_purchase += 1
		return
	if a.hero.hp>0 and l.offer(pair[1]).price<=l.gold and l.forge(pair[1]) and l.equip(l.bag.size()-1,slot):
		a.sync_stats()
		next_purchase += 1


func _loot() -> bool:
	for a in b.actors:
		if a.hero.hp<=0 or a.nearest_chest().is_empty(): continue
		_select(a.hero.party_index)
		var chest := b.open_chest(a.nearest_chest().id)
		if chest.is_empty(): continue
		var item: int = chest.cards[0]
		for option in chest.cards:
			if ITEMS.price(option)>ITEMS.price(item): item = option
		if b.loot.claim(b,chest.cards.find(item),b.Loot.BAG).is_empty(): return false
		opened += 1
		break
	return true


func _targeting() -> Array:
	var trail := b.camps.next_trail(b)
	var base: Vector2 = b._living()[0].pos
	var goal := Vector2.INF
	var foe := {}
	var best := INF
	var distance := INF
	var farm: bool = style!="trail" and b.boss_count==0 and b.next_boss_at-b.clock>22 and b.loadout.level<25
	if not trail.is_empty(): goal = trail.home
	elif farm:
		for g in b.squads:
			if g.boss or g.get("ancient",false): continue
			var d: float = base.distance_to(g.home)+maxi(0,g.level-b.loadout.level)*180
			if d>=distance: continue
			distance = d
			goal = g.home
	for g in b.squads:
		if not g.active and goal!=g.home: continue
		for u in g.members:
			if not b.visible_at(u.pos) or u.get("item_invulnerable",false): continue
			var score: float = u.pos.distance_to(base)
			if g.boss: score -= 800
			elif g.active: score -= 360
			if u.kind in ["sniper","healer",b.Camps.PRIEST]: score -= 115
			if u.cast!="": score -= 70
			if score<best:
				best = score
				foe = u
	return [foe,goal]


func _play_commands() -> void:
	var plan := _targeting()
	var foe: Dictionary = plan[0]
	var goal: Vector2 = plan[1]
	if style!="trail" and first_five>0 and b.boss_count==0:
		if (b.next_boss_at-b.clock<19 and last_rest!=b.hunts) or b._living().size()<b.party.size(): returning = true
		if returning:
			goal = b.spawn_point
			if b.rest():
				last_rest = b.hunts
				returning = false
				return
			if b.away_from_fire().is_empty() and not foe.is_empty(): goal = Vector2.INF
			elif not b.away_from_fire().is_empty(): foe = {}
	elif b.boss_count>0: returning = false
	for a in b.actors:
		var h := a.hero
		if h.hp<=0 or h.stun>0 or h.cast!="" or not a.approach.is_empty(): continue
		var mek: int = h.build.gear.find(107)
		if mek>=0 and h.build.item_cd(mek)<=0 and h.mp>=225 and b._living().any(func(u): return u.hp<u.max_hp*0.72):
			if b.command_for(h,"item_%d"%mek,h.pos,-1):
				_select(h.party_index)
				continue
		var pipe: int = h.build.gear.find(171)
		if pipe>=0 and h.build.item_cd(pipe)<=0 and h.mp>=100 and b.boss_count>0 and not foe.is_empty():
			if b.command_for(h,"item_%d"%pipe,h.pos,-1):
				_select(h.party_index)
				continue
		if a.potion_cd<=0:
			if h.hp<h.max_hp*0.60 and h.potions>0: b.command_for(h,"potion")
			elif h.mp<h.max_mp*0.54 and a.loadout.potions[1]>0: b.command_for(h,"mana")
		if first_ult==0 and b.growth.picks>=5:
			for id in [R.ANGEL,R.TRANCE]:
				var slot: int = h.build.slots.find(id)
				if slot>=0 and b.command_for(h,"skill_%d"%slot,h.pos,h.id):
					_select(h.party_index)
					break
			if h.cast!="": continue
		if not foe.is_empty():
			_orders(a,foe)
		elif goal.is_finite():
			var dest: Vector2 = goal+b._offset(h.party_index)*0.60
			if h.pos.distance_to(dest)>24 and (not a.moving or a.destination.distance_to(dest)>18):
				b.command_for(h,"move",dest)
	for s in b.item_effects.summons:
		if s.hp<=0: continue
		if not foe.is_empty() and s.kind!="ward":
			if s.target_id!=foe.id: b.command_for(s,"attack",foe.pos,foe.id)
		elif goal.is_finite() and s.pos.distance_to(goal)>120 and s.order!="move":
			b.command_for(s,"move",goal)


func resolve_rewards() -> bool:
	var dead := b.party.size()-b._living().size()
	downs += maxi(0,dead-previous_dead)
	previous_dead = dead
	while b.rescues>0:
		var index: int = b.party.filter(func(h): return h.dead).front().party_index
		if not b.rescue(index): return false
		rescues += 1
	while not b.growth.pending.is_empty():
		if not _pick(): return false
	return true


func tick() -> bool:
	if b.phase!="fight" or not resolve_rewards(): return false
	if b.cleared_squads>trail_xp.size() and first_five==0:
		trail_xp.append(b.loadout.xp)
		trail_levels.append(b.loadout.level)
		if trail_xp.size()==5:
			first_five = b.clock
			first_picks = [switches,downs,b.rests]
	if style!="trail" and first_five>0:
		if not _loot(): return false
		_shop()
	_play_commands()
	order_tick += 1
	b.step(0.2)
	if first_round==0 and b.defeated_hunts>0: first_round = b.clock
	return true


func report() -> String:
	var picks := learned.map(func(id): return R.rows()[id].name)
	return "%s %d x%d · five %.1fs %s %s · ultimate %.1fs · switches/deaths/rests %s · %.1fs Lv.%d · %d/%d hunts · %d kills/%d boxes · %s"%[
		style,b.seed_used,b.party.size(),first_five,trail_xp,trail_levels,first_ult,first_picks,b.clock,b.loadout.level,
		b.defeated_hunts,b.hunts,b.kills,opened,",".join(picks)]
