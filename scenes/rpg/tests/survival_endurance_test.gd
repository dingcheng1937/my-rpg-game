extends "res://scenes/rpg/tests/survival_route_test.gd"
## Continuous fixed steps. Nothing is granted and no simulation time is
## skipped. Hunt until the builds are ready, then hold the clearing.
const ROUNDS := 10
var purchases := [[0,136],[1,131],[2,154],[1,136],[2,136],[0,131],[1,140],
	[2,131],[0,158],[1,141],[0,154],[2,140],[0,140],[1,144],[0,131]]


func _initialize() -> void:
	await process_frame
	_check(_survive(),"continuous simulation completed")
	print("Survival endurance: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _survive() -> bool:
	route = Book.SPLASH
	equipment = 104
	owner = 2
	bought = -1.0
	var b := Battle.new(SEED)
	b.actors[2].cue.connect(_on_mage)
	var launched := 0
	var peak := 0
	var cap_at := 0.0
	for turn in 19000:
		if not _choices(b): return false
		_prepare(b)
		if turn%10==0 and bought>0: _spend(b)
		if turn%2==0: _orders(b)
		b.step(0.1)
		peak = maxi(peak,b.enemies.size())
		if cap_at==0.0 and b.loadout.level==25: cap_at = b.clock
		if b.hunts!=launched:
			launched = b.hunts
			_check(absf(launched*b.BOSS_INTERVAL-b.clock)<0.11,"wave %d on time" % launched)
			_check(b.squads.size()+b._pending.size()==b.Groups.CAMPS+b.boss_count,"camp count stays bounded")
			_check(b._by_id.size()==b.enemies.size() and b._by_squad.size()==b.squads.size(),"retired enemies unregistered")
			_check(b.boss_count<=b.BOSS_LIMIT and b.boss_count>0,"active wave limit")
		if b.phase!="fight" or b.defeated_hunts>=ROUNDS: break
	print("Endurance %.1fs · Lv.25 at %.1f · %d kills · %d chests · %d/%d hunts · peak %d enemies" % [
		b.clock,cap_at,b.kills,boxes,b.defeated_hunts,b.hunts,peak])
	_check(b.hunts==ROUNDS and b.defeated_hunts==ROUNDS and b.boss_kills==ROUNDS,"ten hunts cleared")
	_check(armored and bought>0 and bought<b.BOSS_INTERVAL,"fund both early armor and a first-wave interrupt")
	_check(b.phase=="fight" and b.clock>ROUNDS*b.BOSS_INTERVAL and b.boss_count==0,"open ended after ten")
	_check(b.loadout.level==25 and b.growth.picks==24 and not b.blocked(),"no more drafts after cap")
	_check(b.order_log.size()<=512 and b.enemies.size()<=b.Groups.CAMPS*5,"bounded orders and enemies")
	return true


func _seek_camps(b: Battle) -> bool:
	if b.next_boss_at-b.clock<16 or b.boss_count>0: return false
	return b.loadout.level<25 or b.party[2].build.gear.find(-1)>=0


func _spend(b: Battle) -> void:
	var l = b.loadout
	for i in range(l.bag.size()-1,-1,-1):
		if l.bag[i].has("loot_value"): l.sell(i)
	if purchases.is_empty(): return
	var actor := b.actors[purchases[0][0]]
	var build = actor.loadout
	var id: int = purchases[0][1]
	var slot: int = build.gear.find(-1)
	if slot<0: slot = build.gear.find(MAIL)
	if actor.hero.hp<=0 or slot<0 or build.offer(id).price>l.gold: return
	if build.forge(id) and build.equip(l.bag.size()-1,slot):
		actor.sync_stats()
		purchases.pop_front()
