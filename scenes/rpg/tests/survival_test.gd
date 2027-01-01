extends SceneTree
const Battle = preload("res://scenes/rpg/survival/battle.gd")
const Book = Battle.Book
var checks := 0
var failures := 0


func _check(ok: bool, reason: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	push_error(reason)


func _initialize() -> void:
	await process_frame
	for test in [_opening,_hunts,_warning,_rescue,_orders]:
		_check(test.call()==true,test.get_method()+" completed")
	print("Survival: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _opening() -> bool:
	var b := Battle.new(18)
	var start: int = b.loadout.gold
	_check(b.party.size()==3 and b.enemies.size()>70 and b.phase=="fight","three in open world")
	for u in b.squads[0].members.duplicate():
		for h in b.party: b.command_for(h,"attack",u.pos,u.id)
		for t in 1100:
			b.step(b.DT)
			if u.hp<=0: break
		_check(u.hp<=0,"kill opening guard")
	print("First camp %.2fs · %d xp · %d gold · %s" % [b.clock,b.loadout.xp,b.loadout.gold-start,b.growth.choices])
	_check(b.loadout.gold-start==56 and b.loadout.xp==230 and b.kills==3,"shared income, exactly once")
	_check(b.cleared_squads==1 and b._pending.size()==1 and b.phase=="fight","clearing one camp is not victory")
	_check(b.growth.pending==[2] and b.growth.choices.size()==3,"one choice at level two")
	var before := b.clock
	b.step(10.0)
	_check(b.clock==before,"draft pauses simulation")
	if b.growth.choices.size()!=3: return false
	var id: int = b.growth.choices[0]
	b.select_member(0)
	_check(b.growth.learn(b,id,2) and not b.growth.learn(b,id,2),"assign once to non-selected member")
	_check(b.hero.party_index==0 and b.party[2].build.skill_rank(id)==1 and b.party[1].build.skill_rank(id)==0,"only the recipient learns")
	var chest := b.chests[0].id as int
	b.hero.pos = b.chests[0].pos
	_check(b.open_chest(chest).get("cards",[]).size()==3 and b.open_chest(chest).is_empty(),"only one draft")
	_check(not b.loot.claim(b,0).is_empty() and b.loot.claim(b,0).is_empty() and b.chests.is_empty(),"one claim")
	b.clock += 31
	b.step(0.1)
	_check(b.squads.size()==37 and b._pending.is_empty(),"respawn")
	return true


func _hunts() -> bool:
	var b := Battle.new(18)
	var other := Battle.new(18)
	other.select_member(2)
	for n in range(1,16):
		b.clock = 180.0*n-b.DT
		for a in b.actors: a.clock = b.clock
		b.step(b.DT)
		var g: Dictionary = b.squads.back()
		_check(b.hunts==n and b.boss_count==mini(n,2) and g.level==5+3*(n-1),"timed hunt %d" % n)
		if n==1:
			other.clock = 180.0-b.DT
			other.step(b.DT)
			_check(g.home==other.squads.back().home,"switching portraits cannot change pursuit spawn")
			var u: Dictionary = g.members[0]
			var before: float = u.pos.distance_to(b.hero.pos)
			b.step(0.8)
			_check(u.pos.distance_to(b.hero.pos)<before,"hunters move beyond vision")
		var gold: int = b.loadout.gold
		for u in g.members.slice(0,-1):
			b.actors[1].deal(u,999999,"pure")
		b._sweep()
		_check(b.boss_count==mini(n,2) and b.defeated_hunts==0 and b.loadout.gold>gold,"remaining escort holds a slot")
		while not b.growth.pending.is_empty():
			b.growth.deal(b.party)
			if not _pick(b): return false
	_check(b.boss_kills==15 and b.chests.size()==15 and b.squads.size()==39 and b.cleared_squads==0,"retirement grants no rewards")
	print("Hunts %d · level %d · %d picks · %d pursuers" % [b.hunts,b.loadout.level,b.growth.picks,b.boss_count])
	_check(b.growth.picks==24 and b.loadout.level==25 and b.phase=="fight","growth cap keeps play alive")
	return true


func _pick(b) -> bool:
	var id: int = b.growth.choices[0]
	var slot: int = b.growth.suggested(b.hero,id)
	if slot<0: slot = b.growth.sockets(id)[0]
	return b.growth.learn(b,id,b.hero.party_index,slot)


func _warning() -> bool:
	var b := Battle.new(71)
	b.clock = b.next_boss_at-b.WARNING_SECONDS-0.1
	b.step(0.05)
	_check(b.incoming==Vector2.ZERO,"no early alert")
	b.step(0.1)
	var p := b.incoming
	_check(p!=Vector2.ZERO and b.hunts==0 and b.boss_count==0,"reserve point ahead of arrival")
	b.select_member(1)
	b.step(11.0)
	_check(b.incoming==p and b.boss_count==0,"selection does not reroll alert")
	b.step(1.0)
	_check(b.incoming==Vector2.ZERO and b.squads.back().home==p and b.hunts==1,"arrive at advertised site")
	b.clock = b.next_boss_at-1.0
	b._schedule()
	var unsafe := b.incoming
	b.party[2].pos = unsafe
	b._schedule()
	_check(b.incoming!=unsafe and b.incoming.distance_to(unsafe)>=620.0,"replan around separated member")
	return true


func _rescue() -> bool:
	var b := Battle.new(18)
	b.party[0].hp = 0
	b.clock = 180
	b.step(b.DT)
	_check(b.hero.party_index==1 and b.phase=="fight","surviving ally takes control")
	for u in b.squads.back().members: b.actors[2].deal(u,99999,"pure")
	b._sweep()
	b._tick(b.DT)
	_check(b.rescues==1 and b.rescue(0) and not b.rescue(0),"one rescue")
	_check(b.party[0].hp==b.party[0].max_hp*0.5 and not b.party[0].dead,"returns at half life")
	for h in b.party: h.hp = 0
	b._check_party()
	_check(b.phase=="lost" and b.growth.pending.is_empty() and b.rescues==0,"wipe before offers")
	return true


func _orders() -> bool:
	var b := Battle.new(22)
	var h := b.party[1]
	h.build.claim(169,0)
	var order := {"action":"item_0","point":h.pos+Vector2.UP*90,"target":-1}
	_check(b.command_queue.issue(b,h,order,false,true),"queue force")
	h.build.unequip(0)
	h.build.claim(169,0)
	var pos: Vector2 = h.pos
	b.step(b.DT)
	_check(pos==h.pos and h.build.item_cd(0)==0,"swapped copy cannot execute stale action")
	return true
