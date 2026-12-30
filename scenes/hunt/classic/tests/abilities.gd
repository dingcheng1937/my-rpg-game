extends "res://scenes/hunt/classic/tests/mechanics.gd"


func _initialize() -> void:
	await process_frame
	_cross()
	_embers()
	_spells()
	_pursuit()
	_death()
	_ultimate()
	_stomp_edge()
	_rerun()
	print("6.83d heroes: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _kit(b, skills: Array, tier := 1) -> void:
	var run: Run = b.loadout
	run.level = 16
	for id in skills:
		if id>=0: run.known[run.group_for(id)] = mini(tier,run.skill_rows[id].power.size())
	run.slots.assign(skills)
	run.sync_skills()
	b.skill_changed()
	b.hero.mp = b.hero.max_mp
	b.hero.hp = b.hero.max_hp
	b.hero.dir = Vector2.RIGHT


func _cross() -> void:
	var b = _new(1)
	var r: Run = b.loadout
	var h: Dictionary = b.hero
	var u: Dictionary = b.enemies[0]
	_kit(b,[Run.RAZE,Run.MIDDLE,Run.FAR,Run.NOVA,Book.EMBERS,Run.SOUL])
	var mana: float = h.mp
	var p: Vector2 = h.pos-Vector2(200,0)
	_check(b.cast_at(1,p),"Lina can cast middle")
	_steps(b,40)
	_check(h.mp==mana and h.stacks==0 and h.cast=="w","no gain before release")
	b.stop()
	_steps(b,2)
	_check(h.stacks==0 and h.cd[1]==0 and u.hp==u.max_hp,"interrupted raze")
	_check(b.cast_at(1,p),"reissue")
	_steps(b,41)
	_check(h.mp==mana-75 and h.stacks==1 and h.dir==Vector2.RIGHT,"face away from cursor")
	_check(u.hp==u.max_hp-100 and h.cd==[0.0,10.0,0.0,0.0],"actual hit and separate cd")
	_check(r.assign_skill(Run.MIDDLE,0,true),"swap")
	b.skill_changed()
	_check(h.cd==[10.0,0.0,0.0,0.0],"cooldown follows distance")
	_check(r.assign_skill(-1,0,true),"unload")
	b.skill_changed()
	b.stop()
	_steps(b,60)
	_check(r.assign_skill(Run.MIDDLE,0,true),"restore")
	b.skill_changed()
	_check(absf(h.cd[0]-9)<0.0001,"remaining CD")
	for i in 3:
		var v: Dictionary = b.enemies[3+i]
		v.pos = h.pos+Vector2(90,15*i)
		b.deal(v,99999.0)
	var dmg: float = r.stats.dmg
	_check(r.souls==0 and b.magic.flights.size()==3,"souls are travelling")
	_steps(b,55)
	_check(r.souls==3 and r.stats.dmg==dmg+6,"3 souls grant 6")
	_check(r.assign_skill(Run.SOUL,4,true),"swap passive")
	b.skill_changed()
	_check(r.souls==3 and h.stacks==1,"passive swap preserves counters")
	_check(b.cast_at(3,h.pos),"requiem")
	_steps(b,101)
	_check(b.magic.outgoing==2 and u.weak_until>b.clock and h.stacks==2,"2 lines and debuff")
	b.deal(b.enemies[7],99999)
	_check(r.assign_skill(-1,4,true),"discard souls")
	b.skill_changed()
	_check(r.souls==0 and r.stats.dmg==dmg and b.magic.flights.is_empty(),"cancel flights on unequip")
	_steps(b,601)
	_check(h.stacks==0 and r._embers==0,"expires")
	_check(b.cast_at(0,p),"cast to be replaced")
	_steps(b,10)
	r.known[Book.SEAL] = 1
	r.assign_skill(Book.SEAL,0,true)
	b.skill_changed()
	_check(h.cast=="" and h.cd[0]<=0,"rebinding cancels windup")
	_check(r.learned_rank(Run.FAR)==r.learned_rank(Run.RAZE),"all distances use group rank")


func _embers() -> void:
	var b = _new()
	_kit(b,[Book.WAVE,Book.SEAL,Book.BLOOM,Book.THUNDER,Book.EMBERS,Run.AURA])
	var h: Dictionary = b.hero
	var u: Dictionary = b.enemies[0]
	var ordinary: float = b.loadout.stats.ias
	_steps(b,1)
	_check(u.aura_loss==3,"presence active")
	u.pos.x += 400
	_steps(b,239)
	_check(u.aura_loss==3,"ordinary linger")
	_steps(b,3)
	_check(u.aura_loss==0,"armor returned")
	b.stop()
	for slot in [0,1,2]:
		_check(b.cast_at(slot,h.pos+Vector2(0,130)),"cross-hero activation")
		_steps(b,32) # includes turning 90 degrees before release
		_check(h.stacks==slot+1,"cast itself stacks even on miss")
	_check(b.loadout.stats.ias==ordinary+120,"three stacks effect")
	_steps(b,605)
	_check(h.stacks==0 and b.loadout.stats.ias==ordinary,"return to normal")


func _spells() -> void:
	var b = _new()
	_kit(b,[Book.WAVE,Book.SEAL,Run.RAZE,Book.THUNDER,Run.AURA,-1],4)
	var h: Dictionary = b.hero
	var u: Dictionary = b.enemies[0]
	u.stun=0
	u.speed=0
	u.next_cast=500
	u.timer=500.0
	_check(b.cast_at(1,u.pos),"ground cast")
	_steps(b,26)
	_check(b.magic.effects.is_empty() and h.cd[1]==0,"seal windup")
	_steps(b,1)
	_check(b.magic.effects.size()==1 and h.cd[1]==7,"seal released")
	b.stop()
	_steps(b,29)
	_check(u.hp==u.max_hp,"seal waits")
	_steps(b,1)
	_check(u.hp==u.max_hp-240 and absf(u.stun-2.5)<0.0001,"seal hits after 30")
	_check(b.cast_at(0,u.pos),"dragon")
	_steps(b,27)
	b.stop()
	_steps(b,50)
	_check(u.hp==u.max_hp-560,"one dragon hit")
	h.mp=h.max_mp
	_check(not b.cast_at(3,u.pos,u.id),"650 MP cannot pay for max Laguna")
	b.loadout.claim(128,1)
	b.sync_stats()
	h.mp=h.max_mp
	_check(b.cast_at(3,u.pos,u.id),"laguna")
	_steps(b,41)
	_check(u.hp==u.max_hp-560,"laguna delay")
	_steps(b,1)
	_check(u.hp==u.max_hp-1510,"laguna after 15")
	h.cd[3]=0.0
	b.loadout.claim(30,0)
	b.sync_stats()
	h.mp=h.max_mp
	_check(b.cost(3)==640 and b.cast_at(3,u.pos,u.id),"upgraded")
	_steps(b,27)
	_check(u.hp==u.max_hp-2460 and absf(h.max_mp-h.mp-640)<0.001,"scepter immediate pure")
	var c = _new(1)
	_kit(c,[Book.SEAL,Book.THUNDER,-1,-1,-1,-1])
	var point: Vector2 = c.hero.pos+Vector2(0,315)
	_check(c.cast_at(0,point),"approach")
	_steps(c,10)
	_check(c.hero.cast=="" and not c.approach.is_empty() and c.hero.pos.y>c.SPAWN.y,"walk in first")
	_steps(c,120)
	_check(c.hero.cd[0]>0,"release on arrival")
	var d = _new(1)
	_kit(d,[Book.SEAL,Book.THUNDER,-1,-1,-1,-1])
	var victim: Dictionary = d.enemies[0]
	d.cast_at(1,victim.pos,victim.id)
	_steps(d,4)
	victim.pos.x+=700
	_steps(d,1)
	_check(d.hero.cast=="" and d.hero.mp==d.hero.max_mp,"lose sight during targeted windup")


func _pursuit() -> void:
	var b = _new()
	_kit(b,[Book.SEAL,Book.THUNDER,Book.WAVE,Run.NOVA,Run.SOUL,Run.AURA])
	b.stop()
	var group: Dictionary = b._create_squad(b.hero.pos+Vector2.RIGHT*131,5,true)
	var h: Dictionary = group.members[0]
	_check(h.name=="影魔" and not h.melee and h.max_hp==h.build.stats.max_hp and h.max_hp>587 and h.max_hp<1880,"actual SF equipment")
	for i in range(1,4): group.members[i].stun=100.0
	var old: float = h.mp
	_steps(b,35)
	_check(h.cast=="中影压" and h.mp==old,"AI faces at mid")
	b.stun_enemy(h,0.3)
	_check(h.cast=="" and h.mp==old and b.interrupts==1,"interrupt enemy with no cost")
	var before: float = b.hero.hp
	_steps(b,64)
	_check(h.fired==1 and h.mp<old-70 and b.hero.hp<before-160,"real first spell")
	_check(h.cd[1]>0 and b.hero.cd[1]==0 and h.build.souls==0,"separate cooldown")
	var base_gold: int = b.loadout.gold
	b.deal(h,50000)
	_steps(b,2)
	_check(b.boss_count==1 and b.boss_kills==1 and b.chests.size()==1 and group.captain_id==-1,"escort survives")
	_check(b.loadout.xp==760 and b.loadout.gold-base_gold==300,"one boss reward")
	_steps(b,60)
	_check(b.loadout.souls==12,"only hero gives 12")
	for m in group.members: b.deal(m,50000)
	_steps(b,120)
	_check(b.boss_count==0 and b.loadout.souls==15 and b.chests.size()==1,"escorts one each")
	var d = _new(1)
	var pack: Dictionary = d._create_squad(d.hero.pos+Vector2.RIGHT*130,8,true)
	var lina: Dictionary = pack.members[0]
	lina.timer = 500.0 # isolate the area hit from auto attacks
	for i in range(1,4): pack.members[i].stun=200
	d.stop()
	_steps(d,34)
	_check(lina.name=="火女" and lina.cast=="光击阵","Lina opens with stun")
	var first: Vector2 = lina.aim
	d.hero.pos.y+=125
	_steps(d,54)
	_check(d.hero.stun==0 and d.hero.hp==d.hero.max_hp and first!=d.hero.pos,"sidestep")
	var memory: Vector2 = pack.trail
	d.hero.pos += Vector2(-840,180)
	_steps(d,3)
	_check(not pack.found and pack.trail==memory and lina.cast!="神灭斩","last sight only")
	d.hero.pos.y+=115
	_steps(d,180)
	_check(pack.trail==memory and not pack.found,"no omniscient chase")
	d.loadout.claim(128,0)
	d.sync_stats()
	d.hero.hp = d.hero.max_hp
	var health: float = d.hero.hp
	d.magic.release(d,lina,Book.THUNDER,d.hero)
	_steps(d,15)
	_check(d.hero.hp==health and d.loadout._worn[0].cd>16,"spell block")
	d.loadout.immune=5.0
	d.sync_stats()
	d.magic.release(d,lina,Book.THUNDER,d.hero)
	_steps(d,15)
	_check(d.hero.hp==health,"magic immunity")
	var last: Dictionary = d._create_squad(d.hero.pos+Vector2(0,850),32,true)
	_check(last.members[0].level==25 and last.members[0].build.level==25,"level cap")
	d.clock=539.99
	d.next_boss_at=540
	_steps(d,2)
	_check(d.boss_count==2 and d.next_boss_at==720,"two packs max")


func _death() -> void:
	var b = _new()
	_kit(b,[Run.NOVA,-1,-1,-1,Run.SOUL,-1])
	b.loadout.souls=7
	b.loadout.claim(205,0)
	b.sync_stats()
	b._hurt(999999,"验收",true)
	_check(b.hero.hp==b.hero.max_hp and b.loadout.souls==7 and b.magic.death_waves==0,"aegis prevents death")
	b._hurt(999999,"验收",true)
	_steps(b,1)
	_check(b.dying and b.magic.death_waves==1 and b.loadout.souls==4,"real death")
	_steps(b,90)
	_check(b.phase=="lost" and b.enemies[0].hp<b.enemies[0].max_hp and not b.enemies[0].has("weak_until"),"death damage without debuff")


func _ultimate() -> void:
	for souls in [0,7]:
		var b = _new()
		_kit(b,[Run.NOVA,-1,-1,-1,Run.SOUL if souls else -1,-1])
		var victim: Dictionary=b.enemies[0]
		b.loadout.souls=souls
		b.loadout._rebuild()
		_check(b.cast_at(0,b.hero.pos),"active requiem")
		_steps(b,100)
		_check(b.hero.cast!="" and not victim.has("weak_until"),"1.67 second windup")
		_steps(b,1)
		_check(b.magic.outgoing==(4 if souls else 0) and b.loadout.souls==souls,"seven vs empty")
		_check(victim.weak_until>b.clock and b.hero.cd[0]>0,"weakens even without souls")
		b.stop()
		_steps(b,82)
		_check((victim.hp<victim.max_hp)==(souls==7),"only waves deal damage")


func _stomp_edge() -> void:
	for cancel in [false,true]:
		var b = _new(1)
		var k: Dictionary=b.camp.members[0]
		k.stun=0
		k.pos=k.home
		k.timer=30
		b.stop()
		b.hero.pos=k.pos+Vector2.LEFT*62
		_steps(b,1)
		_check(k.stomp_left>0 and k.mp==200,"Khan begins on a lone hero")
		if cancel:
			b.stun_enemy(k,1.0)
		else:
			b.move_to(k.pos+Vector2.LEFT*180)
		_steps(b,30)
		_check(b.hero.hp==b.hero.max_hp and b.hero.stun<=0,"cancelled or outside")
		if cancel:
			_check(k.mp==200 and k.stomp_cd==0 and b.interrupts==1,"interrupted stomp costs nothing")
		else:
			_check(k.mp==100 and k.stomp_cd==20 and b.stomps==1,"escaped stomp still spent")
			_check(b.hero.pos.distance_to(k.pos)>250*b.SCALE,"escaped 250 radius on foot")


func _rerun() -> void:
	var previous := {}
	for fps in [30,60,120]:
		var b = _new()
		_kit(b,[Run.MIDDLE,Book.SEAL,Book.WAVE,Book.THUNDER,Book.EMBERS,Run.SOUL])
		b.cast_at(0,b.hero.pos)
		for frame in fps*3: b.step(1.0/fps)
		var result := {"hp":b.enemies[0].hp,"mana":b.hero.mp,"clock":b.clock,"cd":b.hero.cd,
			"shots":b.shots,"hits":b.hits,"stacks":b.hero.stacks}
		_check(previous.is_empty() or previous==result,"same simulation across frame rates")
		previous = result
