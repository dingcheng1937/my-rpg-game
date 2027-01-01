extends SceneTree
## Play the same opening twice through the first pursuit, without editing the
## clock, draw, spawns, health, mana, drops or wallet. The bot only issues
## ordinary commands, changes equipment and reads sighted opponents.
const Battle = preload("res://scenes/rpg/survival/battle.gd")
const Book = Battle.Book
const Items = Battle.Items
const SEED := 3558
const MAIL := 42
var checks := 0
var failures := 0
var route: int
var equipment: int
var owner: int
var boxes: int
var bought: float
var countered: bool
var activated: bool
var armored := false
var returning := false
var arrival: int
var healing_target := {}
var first_map: Array = []
var first_wave: Array = []


func _initialize() -> void:
	await process_frame
	for id in [Book.SPLASH,Book.HUSH]:
		_check(_play(id),"route complete")
	print("Survival routes: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _check(ok: bool, msg: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	push_error(msg)


func _play(id: int) -> bool:
	route = id
	equipment = 104 if id==Book.SPLASH else 107
	owner = 2 if id==Book.SPLASH else 0
	bought = -1.0
	boxes = 0
	countered = false
	activated = false
	armored = false
	returning = false
	arrival = 0
	healing_target = {}
	var b := Battle.new(SEED)
	b.actors[2].cue.connect(_on_mage)
	var camps := b.squads.map(func(g): return [g.id,g.level,g.home])
	if first_map.is_empty(): first_map = camps
	_check(first_map==camps,"identical opening camps")
	for turn in 2450:
		if not _choices(b): return false
		_prepare(b)
		if turn%2==0: _orders(b)
		b.step(0.1)
		if b.phase != "fight": break
		if b.hunts==1 and arrival==0:
			arrival = b.loadout.level
			var wave: Array = b.squads.back().members.map(func(u): return [u.kind,u.level])
			if first_wave.is_empty(): first_wave = wave
			_check(first_wave==wave and wave.has(["healer",5]),"same level five healer pursuit")
		if b.defeated_hunts>0: break
	if not _choices(b): return false
	print("%s + %s · bought %.1fs · %d chests · Lv.%d at 180s · cleared %.1fs · %d kills · counter %s · used %s" % [
		Book.ALL[id].name,Items.title(equipment),bought,boxes,arrival,b.clock,b.kills,countered,activated])
	_check(b.growth.picks==b.loadout.level-1,"one pick per level")
	_check(armored and bought>0 and bought<180 and boxes>0,"armor and route item funded before pursuit")
	_check(b.rests>=1,"replenish by returning to the fire on foot")
	_check(activated and countered,"equipment used and healer interrupted")
	_check(b.phase=="fight" and b.defeated_hunts==1 and b.boss_kills==1,"cleared whole pursuit, still fighting")
	return true


func _choices(b: Battle) -> bool:
	while b.rescues>0:
		var index: int = b.party.filter(func(h): return h.dead).front().party_index
		if not b.rescue(index): return false
	var g = b.growth
	while not g.pending.is_empty():
		if g.choices.size()!=3: return false
		if g.picks==0:
			_check(g.choices==[Book.SPLASH,Book.HUSH,Book.BARRIER],"natural opening draw")
			if not g.learn(b,route,1 if route==Book.SPLASH else 2): return false
			continue
		var highest := -INF
		var winner := []
		for id in g.choices:
			for h in b.party:
				var rank: int = g.rank_after(h,id)
				if not rank: continue
				var slot: int = g.suggested(h,id)
				var score := 0.0
				if slot<0:
					slot = g.sockets(id).back()
					score -= 100
				if id == route and rank>1: score += 20
				if id in [Book.ARROW,Book.WAVE,Book.SLASH] and rank>1: score += 10
				if id in [Book.BLOOM,Book.SIPHON,Book.GRIT,Book.REAP,Book.FOCUS]: score += 5
				if id in [Book.HUSH,Book.SPLASH] and id!=route: score -= 6
				score -= h.build.known.size()
				if score>highest:
					highest = score
					winner = [id,h.party_index,slot]
		if winner.is_empty() or not g.learn(b,winner[0],winner[1],winner[2]): return false
	return true


func _prepare(b: Battle) -> void:
	# Both paths protect the front rank from the first clear. Waiting for
	# late-game health items can leave no living tank for the first hunt.
	if not armored and b.cleared_squads>0:
		var tank := b.actors[0]
		var build = tank.loadout
		if build.forge(MAIL) and build.equip(build.bag.size()-1,5):
			armored = true
			tank.sync_stats()
	var l = b.party[owner].build
	# Explicitly select the closest eligible hero for F, then restore the
	# commander. As before, the route stows every choice in the shared bag.
	var chest := {}
	var distance := INF
	var picker := -1
	for a in b.actors:
		if a.hero.hp<=0: continue
		var near := a.nearest_chest()
		if near.is_empty(): continue
		var d: float = a.hero.pos.distance_to(near.pos)
		if d<distance:
			distance = d
			picker = a.hero.party_index
			chest = near
	if chest.is_empty(): return
	var lead: int = b.hero.party_index
	b.select_member(picker)
	chest = b.open_chest(chest.id)
	b.select_member(lead)
	if chest.is_empty(): return
	var item: int = chest.cards[0]
	for option in chest.cards:
		if Items.price(option)>Items.price(item): item = option
	if b.loot.claim(b,chest.cards.find(item),b.Loot.BAG).is_empty():
		_check(false,"claim for selected picker")
		b.loot.close(b)
		return
	boxes += 1
	if bought>=0: return
	# Use the shop's default protection so both routes keep the same armor.
	var quote: Dictionary = l.offer(equipment)
	var index: int = l.bag.size()-1
	if index not in quote.bag: l.sell(index)
	if l.gold<quote.price: return
	if l.forge(equipment) and l.equip(l.bag.size()-1,0):
		b.actors[owner].sync_stats()
		bought = b.clock


func _seek_camps(b: Battle) -> bool:
	return b.rests<2 and b.clock<145


func _return_to_fire(b: Battle) -> bool:
	# Two outings leave time to walk back and replenish potions before
	# the warning. The party must still deal with ambushes on the way.
	if b.boss_count>0:
		returning = false
		return false
	if not returning and b.clock<164 and bought>0:
		returning = (b.clock>=60+70*b.rests and not b.in_combat) or b._living().size()<b.party.size()
	if not returning: return false
	if b.rest():
		b.select_member(0)
		returning = false
		return true
	for a in b.actors:
		var h: Dictionary = a.hero
		if h.hp<=0 or h.stun>0: continue
		if a.potion_cd<=0 and h.hp<h.max_hp*0.75 and h.potions: b.command_for(h,"potion")
		if h.pos.distance_to(b.FIRE_POS)>92:
			if not a.moving or a.destination.distance_to(b.FIRE_POS)>92:
				b.command_for(h,"move",b.FIRE_POS+b._offset(h.party_index)*0.55)
		elif b.in_combat: return false
	return true


func _orders(b: Battle) -> void:
	if _return_to_fire(b): return
	var roaming := not returning and _seek_camps(b)
	var origin: Vector2 = b.hero.pos
	var foe := {}
	var best := INF
	var healer := {}
	var goal := Vector2.INF
	var walk := INF
	for group in b.squads:
		var dist: float = group.home.distance_to(origin)+maxi(0,group.level-b.loadout.level)*80
		if dist<walk and not group.boss:
			goal = group.home
			walk = dist
		for u in group.members:
			if not b.visible_at(u.pos) or u.get("item_invulnerable",false): continue
			if u.boss and u.kind=="healer": healer = u
			var score: float = u.pos.distance_to(origin)
			if not group.active and (score>345 or not roaming): continue
			if group.active: score -= 600
			if group.boss: score -= 1000
			if u.kind=="healer" and u.boss and not countered: score += 400
			if u.kind=="sniper": score -= 120
			if u.cast!="": score -= 70
			if score<best:
				best = score
				foe = u
	for drop in b.chests:
		if drop.pos.distance_to(origin)<300: goal = drop.pos
	for a in b.actors:
		var h: Dictionary = a.hero
		if h.hp<=0 or h.stun>0 or h.cast!="": continue
		if a.potion_cd<=0:
			if h.hp<h.max_hp*0.58: b.command_for(h,"potion")
			elif h.mp<h.max_mp*0.42: b.command_for(h,"mana")
		if foe.is_empty():
			if not roaming: continue
			if goal.is_finite() and (not a.moving or goal.distance_to(a.destination)>20):
				b.command_for(h,"move",goal)
		else: _attack(b,a,foe,healer)


func _on_mage(kind: String, pos: Vector2, _to: Vector2, _value: float) -> void:
	# Emitted immediately before the interrupted enemy's cast is cancelled.
	if kind=="interrupt" and not healing_target.is_empty():
		if healing_target.cast=="heal" and healing_target.pos==pos: countered = true


func _attack(b: Battle, a, foe: Dictionary, healer: Dictionary) -> void:
	var h: Dictionary = a.hero
	var dist: float = h.pos.distance_to(foe.pos)
	# Take a flanking position *before* the heal begins. An attack on a
	# nearer escort can otherwise leave the staff just outside cast range.
	if route==Book.SPLASH and h.party_index==2 and not healer.is_empty() and not countered:
		if healer.cast!="heal" and h.pos.distance_to(healer.pos)>Items.reach(equipment)-15:
			b.command_for(h,"move",healer.pos)
			return
	# Let the healer start its cast to exercise the actual interrupt. A
	# further volley into nearby escorts can otherwise kill it first.
	if route==Book.SPLASH and h.party_index==1 and not healer.is_empty() and not countered:
		if healer.hp<healer.max_hp*0.7 and healer.pos.distance_to(foe.pos)<115:
			if not a.halted: b.command_for(h,"stop")
			return
	if h.party_index==2 and not healer.is_empty() and healer.cast=="heal" and not countered:
		healing_target = healer
		if route==Book.SPLASH:
			if b.command_for(h,"item_0",healer.pos,healer.id):
				activated = h.build.gear[0]==104 and h.build.item_cd(0)>0 and healer.cast==""
				return
		else:
			var slot: int = h.build.slots.find(Book.HUSH)
			if slot>=0 and b.command_for(h,"skill_%d" % slot,healer.pos,healer.id):
				return
	if b.boss_count>0 and h.party_index==0 and route==Book.HUSH and not activated:
		for other in b.party:
			if other.id!=h.id and other.hp>0 and other.hp < other.max_hp-80 and other.pos.distance_to(h.pos)<260:
				var before: float = other.hp
				activated = b.command_for(h,"item_0",h.pos) and other.hp>before
				if activated: return
	if foe.hp>70 and dist<=a.reach(0) and a.can_aim(0) and (b.clock<166 or b.hunts>1):
		if b.command_for(h,"skill_0",foe.pos,foe.id): return
	if not a.chasing or a.target_id!=foe.id: b.command_for(h,"attack",foe.pos,foe.id)
