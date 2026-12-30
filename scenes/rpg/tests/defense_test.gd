extends SceneTree
## Focused boundary tests. The separate route replay uses only player actions.
const Battle = preload("res://scenes/rpg/defense_battle.gd")
const DT := 1.0/60.0
var checks := 0
var failures := 0


func _initialize() -> void:
	_defense()
	_camps()
	_lord()
	_outcome()
	print("RPG defense: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _leave(b, first: int) -> void:
	for i in range(first,3):
		b.command_for(b.party[i],"move",b.fire_pos+Vector2(-740,130*i))


func _defense() -> void:
	var b := Battle.new()
	_check(b.party.size()==3 and b.phase=="fight" and b.economy.gold==1200,"new defense")
	_leave(b,0)
	b.step(100.0)
	_check(b.phase=="lost" and b.base_hp==0 and b.loss_reason=="据点陷落","unguarded base falls off camera")
	_check(b.party.all(func(h):return h.hp>0),"survivors still lose on breach")
	var frozen := b.clock
	b.step(60.0)
	_check(b.clock==frozen,"end stops spawning")
	b = Battle.new()
	var post := b.fire_pos+Vector2(70,0)
	b.command_for(b.party[0],"ability",post)
	_leave(b,1)
	b.select_member(1)
	b.step(140.0)
	_check(b.wave==2 and b.base_hp==b.BASE_HP and b._waves.is_empty(),"guard independently defends two waves")
	_check(b.party[0].pos.distance_to(post)<2 and b.party[0].hp>0,"guard returned")
	_check(b.next_heavy() and b.threat_eta()>0,"warn before arrival")
	b.step(43.0)
	_check(b.base_hp<b.BASE_HP and not b.fire_safe(),"archers punish static defense")
	b.step(100.0)
	_check(b.phase=="lost","unattended post eventually falls")
	b = Battle.new()
	_check(b.request_wave() and not b.request_wave(),"call the next wave, never stack requests")
	_check(b.clock==0 and b.wave==1 and b.economy.gold==1200,"no fast-forward or free income")
	_clear(b,b._waves[0])
	_check(b.request_wave() and b.wave==2,"next request after full clear")


func _clear(b, group: Dictionary) -> void:
	for u in group.members: b.strike(b.party[1],u,100000.0,"pure")
	b.step(DT)


func _camps() -> void:
	for far_first in [false,true]:
		var b := Battle.new()
		var first: Dictionary = b.far_camp if far_first else b.near_camp
		var second: Dictionary = b.near_camp if far_first else b.far_camp
		b.step(20.0)
		b.strike(b.party[1],first.members[0],10000.0,"pure")
		b.step(DT)
		_check(b.economy.gold==1200 and b.chests.is_empty(),"captain alone gives no reward")
		_clear(b,first)
		_check(b.economy.gold==3200 and b.in_combat,"first clear pays during the march")
		_check(b.near_cleared!=b.far_cleared and b.far_cleared==far_first,"independent camps")
		_check(b.fire_safe(),"distant combat does not prevent supplies")
		_clear(b,second)
		b.step(1)
		_check(b.economy.gold==5200 and not b.can_summon(),"both rewards once, still too early")
		for i in 9:
			if b._waves.is_empty(): b._send_wave()
			var group: Dictionary = b._waves[0]
			var archers: int = group.members.filter(func(u): return u.artillery).size()
			if i==2: _check(archers==1,"far camp weakens the next heavy wave")
			if i==5: _check(archers==2,"reinforcements cut only once")
			if i==6:
				_check(b.can_summon() and b.summon_boss() and not b.summon_boss(),"optional early challenge once")
			_clear(b,group)
		_check(b.boss_count==1 and b.economy.gold==6000,"no duplicate lord or farmable wave rewards")


func _lord() -> void:
	var b := Battle.new()
	b.wave = 8
	b._send_wave()
	_check(not b.boss.is_empty() and b.phase=="fight" and not b.near_cleared,"skipping both camps is legal")
	for u in b._waves[0].members:
		_check(u.pos.distance_to(b.boss_pos)>b.BOSS_RADIUS,"attack column outside the flag")
	_check(not b.request_wave(),"no extra waves on demand after the lord appears")
	b.step(4)
	_check(b.boss.pos==b.boss_pos and not b.objective.active,"no raid by the lord")
	var ranger := b.party[1]
	var mage := b.party[2]
	b.strike(ranger,b.boss,10000,"pure")
	_check(b.boss.hp==b.boss.max_hp,"cannot shoot lord from outside")
	ranger.pos = b.boss_pos+Vector2(-140,0)
	b.step(0.5)
	_check(b.objective.active and b.boss.victim==ranger.id,"player initiates")
	mage.pos = b.boss_pos+Vector2(180,0)
	ranger.pos = b.fire_pos
	b.step(0.2)
	_check(b.boss.victim==mage.id,"switch target inside flag")
	b.strike(mage,b.boss,1000,"pure")
	b._shoot(mage,b.boss,50000,300)
	mage.pos = b.fire_pos
	b.step(DT)
	_check(b.objective.state=="return" and b.boss.cast=="","local retreat cancels cast")
	b.step(9)
	_check(b.boss.hp==b.boss.max_hp and b.boss.pos.distance_to(b.boss_pos)<1,"lord recovered despite late arrow")
	_check(b.phase=="fight" and b.in_combat and b.boss_count==1,"siege continues through reset")
	mage.pos = b.boss_pos+Vector2(-220,0)
	b.step(1)
	_check(b.objective.active,"second challenge possible")
	mage.pos = b.boss_pos+Vector2(-380,0)
	b.boss.pos = b.boss_pos+Vector2(-245,0)
	b.boss.next_cast = b.clock
	for i in 110:
		b.step(DT)
		if b.boss.pos.distance_to(b.boss_pos)>b.BOSS_RADIUS+0.01:
			_check(false,"rush beyond flag boundary")
			return
	_check(b.boss.pos.distance_to(b.boss_pos)<=b.BOSS_RADIUS+0.01,"rush stays inside flag")


func _outcome() -> void:
	for mode in ["normal","breach","last_shot","wipe"]:
		var b := Battle.new()
		b._send_wave()
		b._spawn_lord()
		b.party[1].pos = b.boss_pos+Vector2(160,0)
		b.step(0.3)
		if mode=="last_shot":
			b._shoot(b.enemies[0],b.members[b.BASE_ID],2000,800)
		b.strike(b.party[1],b.boss,10000.0,"pure")
		if mode=="wipe":
			for h in b.party: h.hp = 0
		if mode=="breach": b.base_hp = 0
		b.step(DT)
		if mode=="last_shot":
			_check(b.phase=="fight","wait for shot already released")
			_check(not b.command_for(b.party[1],"move",b.fire_pos),"no new orders after final blow")
			b.step(2)
		_check(b.phase==("won" if mode=="normal" else "lost"),"death priority "+mode)
		_check(b.boss_dead and not b._waves.is_empty(),"lord alone is the target")
		if mode=="wipe": _check(b.loss_reason=="小队全员阵亡","wipe reason")
