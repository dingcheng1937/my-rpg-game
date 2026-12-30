extends SceneTree

const Opening := preload("res://scenes/frontline/first_wave.gd")
const Probe := preload("res://scenes/frontline/opening_checks.gd")
const STEP := 1.0 / 60
var checks := 0
var errors := 0


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(label)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var music := root.get_node_or_null("SoundManager/Music") as AudioStreamPlayer
	if music: music.stop()
	for i in 12: await physics_frame
	for group in [_probes,_profiles,_economy,_centaurs,_stats_rolls,_attacks,_attack_cycles,_souls,_shadow,_lina,_orders,_edge_cases]:
		_check(group.call() == true,group.get_method() + " completed")
	print("First wave: %d checks, %d failures" % [checks,errors])
	quit(1 if errors else 0)


func _edge_cases() -> bool:
	var b := Opening.new()
	b.start()
	for v in [b.towers[0],b.cores[0]]:
		b.issue(v.pos)
		_steps(b,160)
		var distance: float = b.hero.pos.distance_to(v.pos)
		var gap := b._radius(b.hero)+b._radius(v)
		_check(b._order=="hold" and not b.hero.moving and distance >= gap and distance < gap+1.5,"Finish at a friendly building "+v.kind)
	_check(b.passive_paid>0 and b.coins==625+b.passive_paid,"Passive income matches wallet")
	b._damage(b.rival,b.hero,99999.0)
	_check(b.buyback(),"Buyback after death")
	var coins := b.coins
	var paid := b.passive_paid
	_steps(b,90)
	_check(b.coins==coins and b.passive_paid==paid,"Buyback forgoes income in the ledger as well")
	b = Opening.new()
	b.start()
	b._damage(b.rival,_find(b,"khan"),99999.0)
	_check(b.observed_camp_deaths==0,"Unseen neutral death is not announced")
	b.hero.pos = b.CAMP
	b._damage(b.hero,_find(b,"outrunner"),99999.0)
	_check(b.observed_camp_deaths==1,"Only witnessed camp deaths count")
	return true


func _probes() -> bool:
	var results := Probe.run()
	_check(results.size()==7,"All scenario measurements")
	for row in results:
		print(row)
		_check(row[3],row[0])
	for i in 2: _check(Probe.run()==results,"Reproducible checks %d"%i)
	var lane := Probe.lane()
	_check(lane.size()==7,"All lane checks")
	for row in lane:
		_check(row[3],row[0])
	return true

func _lina() -> bool:
	for rank in range(1,5):
		var b := Probe.RangeTest.new("ninja_mage")
		b.hero.ranks=[rank,rank,rank,0]
		b.hero.level=16
		b._refresh_stats(b.hero)
		b.hero.regen=0
		var h := b.hero
		var v := b.rival
		var speed: float = h.speed
		var ias: float = h.ias
		var mana: float = h.mp
		var soldier := _find(b,"melee",1)
		var behind := _find(b,"ranged",1)
		soldier.pos = h.pos+Vector2.RIGHT*70
		behind.pos = h.pos-Vector2.RIGHT*126
		b.cast(0,b.center(v))
		b.advance(26)
		_check(h.stacks==0 and h.mp==mana and soldier.hp==550,"Line before release")
		b.advance(1)
		_check(h.stacks==1 and b.cooldowns[0]==8.5 and h.mp==mana-[100,115,130,145][rank-1],"Slave rank costs")
		var wave: Dictionary = b._effects[0]
		_check(is_equal_approx(wave.radius,275*b.SCALE) and is_equal_approx(wave.end_radius,200*b.SCALE),"Tapering width")
		b.advance(44)
		_check(wave.hit.count(v.id)==1 and wave.hit.count(soldier.id)==1 and behind.hp==300,"Single hit per target, never behind")
		_check(v.hp==1200-0.75*[110,180,250,320][rank-1],"Dragon Slave power")
		h.regen=0
		mana=h.mp
		b.cast(1,b.center(v))
		b.advance(27)
		_check(h.stacks==2 and h.stack_left==10 and h.mp==mana-[100,110,120,130][rank-1],"Second stack refreshes on release")
		_check(h.ias==ias+2*[40,55,70,85][rank-1] and is_equal_approx(h.speed,speed*(1.0+2*[0.05,0.06,0.07,0.08][rank-1])),"Fiery Soul IAS and movement")
		var prior: float = v.hp
		b.advance(29)
		_check(v.stun==0 and v.hp==prior,"LSA delay")
		b.advance(1)
		_check(v.hp==prior-0.75*[120,160,200,240][rank-1] and v.stun==[1.6,1.9,2.2,2.5][rank-1],"LSA rank damage and stun")
		for cast_id in 2:
			b.cooldowns[1]=0
			b.cast(1,b.center(h)+Vector2.DOWN*100)
			if cast_id == 0:
				b.advance(5)
				_check(h.cast_left < 0 and h.stacks==2,"90 degree turn precedes windup")
			b.advance(27)
			_check(h.stacks==3 and h.stack_left==10.0,"Missed cast stacks then refreshes at cap")
		b.advance(599)
		_check(h.stacks==3,"Last step of refreshed stacks")
		b.advance(1)
		_check(h.stacks==0 and h.ias==ias and h.speed==speed,"Fiery Soul falls off")
		b._damage(v,h,99999)
		_check(h.stacks==0 and h.stack_left==0 and h.cast_slot==-1,"Lina on death")
	for rank in range(1,4):
		for upgraded in [false,true]:
			var b := Probe.RangeTest.new("ninja_mage")
			var h := b.hero
			var v := b.rival
			h.level=16
			h.ranks[3]=rank
			if upgraded: b.inventory.append(b.Shop.SCEPTER)
			b._refresh_stats(h)
			h.regen=0
			var mana: float = h.mp
			var reach := (900.0 if upgraded else 600.0)*Opening.SCALE
			_check(is_equal_approx(b.reach(3),reach),"Laguna cast range")
			v.pos=h.pos+Vector2.RIGHT*(reach-1)
			v.immune=5.0 if upgraded else 0.0
			v.spell_shield=true
			b.cast(3,b.center(v))
			b.advance(27)
			var cost: int = [280,420,640 if upgraded else 680][rank-1]
			_check(h.mp==mana-cost and v.shield_left==17.0 and v.hp==1200 and b._effects.is_empty(),"Spell block consumes cast")
			h.mp=mana
			b.cooldowns[3]=0
			b.cast(3,b.center(v))
			b.advance(27)
			_check(b.cooldowns[3]==[70,60,50][rank-1],"Laguna cooldown")
			if not upgraded:
				b.advance(14)
				_check(v.hp==1200,"Normal strike waits for missile")
				b.advance(1)
			_check(v.hp==1200-[450,675,950][rank-1]*(1.0 if upgraded else 0.75),"Laguna damage type and speed")
	var fog := Probe.RangeTest.new("ninja_mage")
	fog.hero.ranks[3]=1
	fog.cast(3,fog.center(fog.rival))
	fog.advance(8)
	fog.rival.pos=Vector2(1220,140)
	fog.advance(1)
	_check(fog.hero.cast_slot==-1 and fog.cooldowns[3]==0 and fog.hero.mp==fog.hero.max_mp,"Losing sight cancels before release")
	return true


func _orders() -> bool:
	var b := Opening.new("ninja_mage",6)
	b.start()
	b.hero.pos=Vector2(550,409)
	b.rival.pos=Vector2(696,409)
	b.cast(1,b.center(b.rival))
	for i in 18: b._casting(b.hero,STEP)
	_check(not b._brain._evade(b,b.rival),"No private cast position before release")
	for i in 9: b._casting(b.hero,STEP)
	_check(b._brain._evade(b,b.rival),"Can react to visible release")
	var soldier:=_find(b,"melee",0)
	soldier.pos=Vector2(595,389)
	soldier.hp=275
	b.issue(b.center(soldier),true)
	_check(b.attack_target==-1,"A click cannot target exactly half health")
	soldier.hp=274
	b.issue(b.center(soldier),true)
	_check(b.attack_target==soldier.id,"A click can target below half")
	b = Opening.new()
	b.start()
	b.rival.pos=Vector2(1130,399)
	b.hero.pos=Vector2(112,340)
	var khan:=_find(b,"khan")
	khan.hp=1
	b._brain._farm_after=100
	b._brain.step(b,STEP)
	_check(b._brain._camp<0 and b.rival.target!=khan.id,"No low-health camp awareness in fog")
	b.hero.pos=Vector2(606,216)
	b.rival.pos=Vector2(711,246)
	b._brain._think=0
	b._brain.step(b,STEP)
	_check(b.rival.target==khan.id and b.rival_state=="抢野","Visible last hit beats trade")
	# Real combat cannot substitute a training purchase or spend stash gold.
	_check(not b.buy_for(b.rival,0) and not b.buy(0) and not b.sell(0),"Locked equipment on both sides")
	return true

func _souls() -> bool:
	for level in range(1,5):
		var b := Opening.new()
		b.start()
		b.hero.ranks[1]=level
		b.hero.pos=Vector2(460,400)
		var dmg: float = b.hero.dmg
		var killed := _find(b,"melee",1)
		killed.pos=b.hero.pos+Vector2.RIGHT*150
		b._damage(b.hero,killed,99999)
		_check(b.soul_flights.size()==1 and b.hero.souls==0 and b.hero.dmg==dmg,"Soul launched, not credited")
		for i in 30: b._souls(STEP)
		_check(b.hero.souls==0 and b.soul_flights[0].pos.x<610,"Travelling at 500 units per second")
		b.hero.pos.x-=30
		for i in 35: b._souls(STEP)
		_check(b.hero.souls==0,"Homing follows retreat")
		for i in 15: b._souls(STEP)
		_check(b.hero.souls==1 and b.hero.dmg==dmg+2 and b.soul_flights.is_empty(),"Attack changes only on arrival")
		killed=_find(b,"melee",0)
		killed.pos=b.hero.pos+Vector2.RIGHT*36
		killed.hp=1
		b._damage(b.hero,killed,80)
		for i in 20: b._souls(STEP)
		_check(b.hero.souls==2 and b.hero.denies==1,"Deny grants a soul")
		b.rival.pos=b.hero.pos+Vector2.RIGHT*36
		b._damage(b.hero,b.rival,99999)
		_check(b.hero.souls==2,"Hero kill initially grants no souls")
		for i in 20: b._souls(STEP)
		_check(b.hero.souls==14,"Twelve souls on hero kill")
		b._gain_plumes(b.hero,100)
		_check(b.hero.souls==[15,22,29,36][level-1],"Rank-specific cap")
		b.hero.ranks[2]=level
		var v:=_find(b,"melee",1)
		v.pos=b.hero.pos+Vector2.RIGHT*262
		b.rival.hp=b.rival.max_hp
		b.rival.pos=v.pos
		b._world_step(STEP)
		_check(b.armor_of(v)==v.armor-level-2 and b.armor_of(b.rival)==b.rival.armor-level-2,"Aura size")
		b.hero.pos.x-=100
		for i in 119: b._world_step(STEP)
		_check(b.armor_of(b.rival)<b.rival.armor,"Aura lingers briefly")
		b._world_step(STEP)
		_check(b.armor_of(b.rival)==b.rival.armor and b.armor_of(v)<v.armor,"Hero loses aura after two seconds")
		for i in 120: b._world_step(STEP)
		_check(b.armor_of(v)==v.armor and b.armor_of(b.towers[1])==b.towers[1].armor,"Unit linger ends after four")
	var b := Opening.new()
	b.start()
	b.learn(1)
	b._damage(b.hero,_find(b,"melee",1),99999)
	b._damage(b.rival,b.hero,99999)
	b._souls(STEP)
	_check(b.soul_flights.is_empty() and b.hero.souls==0,"Death destroys incoming soul")
	return true


func _shadow() -> bool:
	for rank in range(1,5):
		for angle in [0.0,PI*0.5,PI,PI*1.75]:
			var b := Probe.RangeTest.new("wind_hunter")
			b.hero.ranks[0]=rank
			b.hero.dir=Vector2.from_angle(angle)
			b.rival.pos=b.hero.pos+b.hero.dir*(450*b.SCALE)
			for slot in 3:
				var hp: float = b.rival.hp
				_check(b.cast(slot,Vector2(999,211)),"Cast without retargeting")
				b.advance(40)
				_check(b.cooldowns[slot]==0 and b.rival.hp==hp,"Raze waits 0.67 seconds")
				b.advance(1)
				_check(b.cooldowns[slot]==10 and b.rival.hp==hp-0.75*(25+75*rank),"Facing, power and independent cooldown")
	for rank in range(1,4):
		for count in [0,1,3,5,15,36]:
			var b := Probe.RangeTest.new("wind_hunter")
			b.hero.ranks=[4,4,4,rank]
			b.hero.souls=count
			b.hero.mp=234
			b.cast(3,b.hero.pos)
			b.advance(100)
			b.stop()
			_check(b.hero.mp==234 and b._effects.is_empty() and b.cooldowns[3]==0,"Interrupt during charge")
			b.cast(3,b.hero.pos)
			b.advance(101)
			var active := floori((count+1)/2.0)
			_check(b._effects.size()==active and b.rival.slow==5,"Requiem stored counter "+str(count))
			_check(b.hero.mp==234-[150,175,200][rank-1] and b.cooldowns[3]==[120,110,100][rank-1],"Requiem rank")
			for e in b._effects: _check(e.power==[80,120,160][rank-1] and e.hit.is_empty(),"Soul line power")
			b._effects.clear()
			b.rival.slow=0
			b.cooldowns[3]=0
			b._damage(b.rival,b.hero,99999)
			var lost := floori(count*0.5)
			_check(b.hero.souls==count-lost and b._effects.size()==floori(lost/2.0),"Death waves from lost souls")
			_check(b.rival.slow==0 and b.cooldowns[3]==0 and b.hero.cast_slot==-1,"Death doesn't trigger active debuff or cooldown")
			b.advance(490)
			_check(b.hero.hp==b.hero.max_hp and b.hero.souls==count-lost,"Revive retains surviving souls")
	return true

func _stats_rolls() -> bool:
	var b := Opening.new()
	for id in ["wind_hunter","ninja_mage"]:
		var mage: bool = id=="ninja_mage"
		b = Opening.new(id)
		b.start()
		var h := b.hero
		for n in range(1,26):
			if n>1: b._grant(h,h.pos,0,b.xp_needed)
			var bonus := (0 if n<15 else (1 if n<=16 else n-15))*2
			var str_val := floori((18+1.5*(n-1)) if mage else (15+2*(n-1)))+bonus
			var agi := floori((16+1.5*(n-1)) if mage else (20+2.9*(n-1)))+bonus
			var intel := floori((27+3.2*(n-1)) if mage else (18+2*(n-1)))+bonus
			_check(h.level==n and [h.strength,h.agility,h.intelligence]==[str_val,agi,intel],"Stats %s %d"%[id,n])
			_check(h.max_hp==150+19*str_val and h.max_mp==13*intel and h.resistance==0.25,"HP/MP/resistance")
			_check(is_equal_approx(h.armor,agi*0.14-1.0) and is_equal_approx(h.hp_regen,0.25+str_val*0.03) and is_equal_approx(h.regen,0.01+intel*0.04),"Regen and armor")
			_check(is_equal_approx(h.speed,(295 if mage else 305)*Opening.SCALE) and h.ias==100+agi,"Movement and IAS")
			_check(is_equal_approx(h.attack_point,(0.75 if mage else 0.5)*100/(100+agi)) and is_equal_approx(h.period,170.0/(100+agi)),"Attack timing")
			_check(h.dmg_min==(intel+13 if mage else agi+15) and h.dmg_max==(intel+31 if mage else agi+21),"Damage interval")
		_check(h.points==15 and b.xp==0,"At level 25 all skill and stat points accounted for")
		b = Opening.new(id)
		b.start()
		var origin := Vector2(540,406)
		b.units = [b.hero,b.rival]
		b.hero.pos = origin
		b.rival.pos = Vector2(1200,397)
		_check(b.visible_at(0,origin+Vector2.RIGHT*520) and not b.visible_at(0,origin+Vector2.RIGHT*530),"Day vision")
		b.clock=240.0
		_check(b.visible_at(0,origin+Vector2.RIGHT*228) and not b.visible_at(0,origin+Vector2.RIGHT*240),"Night vision")
		b.clock=480.0
		_check(b.is_day(),"Day cycle")
	var repeat := []
	for attempt in 3:
		var sequence := []
		b = Opening.new()
		for pair in [[b.hero,35,41],[b.rival,40,58],[_find(b,"melee",0),19,23],[_find(b,"ranged",0),21,26],[_find(b,"khan"),49,55],[_find(b,"outrunner"),18,21]]:
			var low := INF
			var high := -INF
			for i in 1200:
				var roll := b._attack_damage(pair[0],{"kind":"ranged","team":1,"building":false})
				if pair[0].kind=="ranged": roll /= 1.5
				low = minf(low,roll)
				high = maxf(high,roll)
				sequence.append(roll)
			_check(low==pair[1] and high==pair[2],"Seeded damage endpoints "+pair[0].kind)
		if attempt==0: repeat=sequence
		else: _check(sequence==repeat,"Identical rolls on restart")
	return true


func _attacks() -> bool:
	for id in ["wind_hunter","ninja_mage"]:
		var b := Opening.new(id)
		var mage: bool = id=="ninja_mage"
		b.start()
		var h := b.hero
		var v := b.rival
		h.pos = Vector2(580,410)
		v.pos = h.pos + Vector2.RIGHT * 450 * b.SCALE
		var ticks := 39 if mage else 25
		var travel := 27 if mage else 23
		b.issue(b.center(v))
		for i in ticks-1: b._hero_step(STEP)
		_check(b.bolts.is_empty() and h.windup>0 and h.fired==0,"One tick before release")
		b.issue(h.pos+Vector2.DOWN*45)
		_check(h.timer==0 and h.windup<0 and h.fired==0,"Early move cancels")
		b.issue(b.center(v))
		for i in ticks: b._hero_step(STEP)
		_check(h.fired==1 and b.bolts.size()==1 and h.timer>0,"Attack point "+id)
		b.issue(h.pos+Vector2.DOWN*45)
		for i in travel-1: b._projectiles(STEP)
		_check(v.hp==v.max_hp and h.timer>0,"Late move preserves timer and projectile")
		b._projectiles(STEP)
		_check(v.hp<v.max_hp and b.bolts.is_empty(),"Missile arrives at 450")
		b.issue(b.center(v))
		b._hero_step(STEP)
		_check(h.windup<0 and h.fired==1,"Cancelled recovery cannot attack early")
		h.dir=Vector2.LEFT
		var elapsed:=0
		while not b._turn(h,Vector2.RIGHT,STEP) and elapsed<20: elapsed += 1
		_check(elapsed==(11 if mage else 5) and h.dir==Vector2.RIGHT,"180 degree turn "+id)
		var defender:=_find(b,"melee",1)
		defender.pos = h.pos+Vector2.RIGHT*83
		h.aggro_wait = 0
		b.issue(b.center(v))
		_check(defender.target==h.id and defender.aggro==2,"Aggro on order, before projectile")
		defender.target = -1
		b.issue(b.center(v))
		_check(defender.target==-1,"No immediate aggro refresh")
		var caster := _find(b,"ranged",1)
		caster.pos=h.pos+Vector2.RIGHT*140
		for i in 31: b._attack(caster,h,STEP)
		_check(b.bolts.is_empty(),"Scourge ranged creep windup")
		b._attack(caster,h,STEP)
		_check(b.bolts.size()==1 and is_equal_approx(b.bolts[0].speed,900*b.SCALE) and caster.swing_time==0.47,"Scourge ranged creep shot")
		var hp: float = h.hp
		b._ids.erase(caster.id)
		for i in 40: b._projectiles(STEP)
		_check(h.hp<hp,"Caster shot survives shooter removal")
		var ally := _find(b,"ranged",0)
		for i in 29: b._attack(ally,v,STEP)
		_check(b.bolts.is_empty(),"Sentinel ranged creep windup")
		b._attack(ally,v,STEP)
		_check(b.bolts.size()==1 and ally.swing_time==0.67 and ally.mp==500 and caster.mp==500,"Sentinel ranged creep shot and caster mana")
		var melee := _find(b,"melee",0)
		melee.hp = 274.75
		ally.hp = 230
		for i in 60: b._world_step(STEP)
		_check(is_equal_approx(ally.hp,232.0) and is_equal_approx(melee.hp,275.25),"Daytime regeneration of both troop types")
		_check(not b.can_deny(h,melee),"Regeneration moves a damaged troop out of deny range")
	return true


func _attack_cycles() -> bool:
	for id in ["wind_hunter","ninja_mage"]:
		var b := Probe.RangeTest.new(id)
		b.hero.timer=0
		b.rival.hp=5000
		b.rival.max_hp=5000
		b.issue(b.center(b.rival))
		var last := 0
		var fired := 0
		for t in 340:
			b.advance(1)
			if b.hero.fired==fired: continue
			fired = b.hero.fired
			if last>0:
				_check(b.ticks-last==(85 if id=="wind_hunter" else 88),"Uninterrupted attacks keep their period "+id+" "+str(b.ticks-last))
			last=b.ticks
		_check(fired==4,"Four successive attacks "+id)
		b = Probe.RangeTest.new(id)
		b.hero.timer=0
		b.issue(b.center(b.rival))
		b.advance(25 if id=="wind_hunter" else 39)
		var start: Vector2 = b.hero.pos
		var gap := 85 if id=="wind_hunter" else 88
		b.issue(start+Vector2.DOWN*30)
		b.advance(12)
		_check(b.hero.pos.y>start.y and b.hero.swing_left==0 and b.hero.fired==1,"Release grants movement, not an immediate second shot")
		b.issue(b.center(b.rival))
		b.advance(gap-13)
		_check(b.hero.fired==1 and b.rival.hp<1200 and b.hero.windup>0.0,"First missile lands before second release")
		b.advance(1)
		_check(b.hero.fired==2,"Attack-move cycle matches stationary period "+id)
	return true


func _profiles() -> bool:
	for id in ["wind_hunter","ninja_mage"]:
		for level in Opening.PRESETS:
			var b := Opening.new(id,level)
			_check(b.units.size()==16 and b.camp_timers.is_empty(),"One camp, fortifications, two heroes, eight creeps")
			_check(b.coins==625 and b.rival_coins==625 and b.xp==0 and b.rival_xp==0,"Start income")
			for h in [b.hero,b.rival]:
				_check(h.level==level and h.hp==h.max_hp and h.mp==h.max_mp,"Preset resources")
				_check(h.points==(1 if level==1 else 0),"Preset points")
				if level==6: _check(h.ranks==[3,1,1,1],"First ultimate at 6")
				if level==16: _check(h.ranks==[4,4,4,3] and h.bonus_levels==1,"Max ranks at 16")
			b.start()
			for t in 2400: b.step(STEP)
			print("opening ",id," level ",level," | ",b.clock,"s ",b.hero.hp," AI ",b.rival_state," ",b.rival.pos," cs ",b.rival.last_hits," units ",b.units.size())
			_check(b.wave==1 and b.next_wave==0 and not b.siege_pending and not b.rival_siege_pending,"No reinforcements")
			_check(b.inventory.is_empty() and b.rival_inventory.is_empty(),"No shop purchases")
	return true

func _find(b, kind: String, team := 2) -> Dictionary:
	for u in b.units:
		if u.kind==kind and u.team==team and u.hp>0: return u
	return {}


func _steps(b, count: int) -> void:
	for i in count: b.step(STEP)


func _economy() -> bool:
	for denied in [false,true]:
		var b := Opening.new()
		b.start()
		b.hero.pos = Vector2(580,394)
		b.rival.pos = Vector2(700,394)
		var one: Dictionary
		for i in 4:
			one = _find(b,"melee" if i<3 else "ranged",1)
			one.pos = Vector2(635,410)
			if i==0 and denied:
				one.hp = 275.0
				_check(not b.can_deny(b.rival,one),"550 HP at 275 cannot be denied")
				one.hp = 274.0
				_check(b.can_deny(b.rival,one),"550 HP at 274 can be denied")
				b._damage(b.rival,one,9999.0)
				_check(b.xp==20 and b.rival.denies==1 and b.rival_coins==625,"Deny gold and ranged receiver")
			else:
				b._damage(b.hero,one,9999.0)
		_check(b.records[0].xp==(185 if denied else 227),"Total XP after the opening")
		_check(b.hero.level==(1 if denied else 2) and b.xp==(185 if denied else 27),"Level + retained XP")
		_check(b.hero.last_hits==(3 if denied else 4) and b.coins==625+b.records[0].lane,"Last hit ledger")
		if denied:
			b._damage(b.rival,_find(b,"outrunner"),99999.0)
			_check(b.hero.level==2 and b.xp==5 and b.rival_xp==20,"185 + floor(41/2) levels up")
			_check(b.records[0].xp==205 and b.rival_coins>=645 and b.rival_coins<=649,"Small centaur split, bounty to rival only")
			b._damage(b.hero,_find(b,"khan"),99999.0)
			_check(b.xp==64 and b.rival_xp==79 and b.records[0].camp in range(66,79),"Separate 119/2 shares")
			_check(not b.siege_pending and not b.rival_siege_pending,"No bonus siege")
			_steps(b,60*70)
			_check(b.camp_timers.is_empty() and _find(b,"khan").is_empty() and _find(b,"outrunner").is_empty(),"Cleared camp stays empty")
			_check(b.wave==1 and _find(b,"melee",1).is_empty() and _find(b,"siege",0).is_empty(),"No new spawn at 30 or 60")
	for scenario in ["edge","outside","dead","remote"]:
		var b := Opening.new("ninja_mage")
		b.start()
		var small := _find(b,"outrunner")
		b.hero.pos = small.pos + Vector2.LEFT * (1325.0*Opening.SCALE)
		b.rival.pos = small.pos
		if scenario == "outside": b.hero.pos.x -= 1
		if scenario == "dead": b.hero.hp = 0
		if scenario == "remote":
			b.hero.pos.x -= 1
			b.rival.pos.x += 404
		b._damage(b.hero,small,99999)
		_check(b.coins>=645 and b.rival_coins==625,"Bounty independent of XP "+scenario)
		_check(b.xp==(20 if scenario=="edge" else 0),"Hero XP "+scenario)
		_check(b.rival_xp==(20 if scenario=="edge" else (0 if scenario=="remote" else 41)),"Opponent XP "+scenario)
	return true


func _centaurs() -> bool:
	var b := Opening.new()
	b.start()
	var small := _find(b,"outrunner")
	var khan := _find(b,"khan")
	_check(small.hp==550 and small.level==2 and khan.hp==1100 and khan.level==5 and khan.mp==200,"Neutral stats")
	_check(khan.pos.distance_to(b.hero.pos)==khan.pos.distance_to(b.rival.pos),"Equal walk to khan")
	b.hero.pos = small.pos + Vector2(0,85)
	b._unit_step(small,STEP)
	_check(small.target==b.hero.id and khan.target==b.hero.id,"Camp assistance on pull")
	b.rival.pos = small.pos + Vector2.RIGHT*140
	b._damage(b.rival,khan,30)
	_check(small.target==b.rival.id and khan.target==b.rival.id,"Camp switches to attacker")
	b.rival.pos = Vector2(1200,450)
	b._unit_step(small,STEP)
	_check(small.target==b.hero.id,"Lost target switches to nearby hero")
	var soldier := _find(b,"melee",1)
	small.pos = Vector2(640,391)
	soldier.pos = small.pos+Vector2.LEFT*28
	b.hero.pos = small.pos+Vector2(0,92)
	_check(b._select(soldier).id==small.id,"A pulled neutral can meet the lane")
	var health: float = small.hp
	for i in 29: b._unit_step(soldier,STEP)
	_check(small.hp<health and small.target==soldier.id,"Creep can hit a neutral and receive aggro")
	small.pos = small.home+Vector2.DOWN*185
	small.target = b.hero.id
	b.hero.pos = small.pos+Vector2.DOWN*24
	for t in 183: b._unit_step(small,STEP)
	_check(small.returning and small.target==-1,"Leash expires")
	b.hero.pos = Vector2(120,420)
	khan.pos = khan.home
	for t in 150: b._unit_step(small,STEP)
	_check(not small.returning and small.pos.distance_to(small.home)<1,"Return home")
	# Test contact through the actual collision solver, with the other centaur gone.
	b = Opening.new()
	b.start()
	small = _find(b,"outrunner")
	khan = _find(b,"khan")
	small.hp = 0
	b.hero.pos = khan.pos+Vector2.LEFT*80
	b.stop()
	_steps(b,100)
	_check(khan.fired>0 and khan.pos.distance_to(b.hero.pos)>=27.99 and b.hero.hp<b.hero.max_hp,"Khan reaches a melee attack after collision")
	b = Opening.new()
	b.start()
	khan = _find(b,"khan")
	b.hero.pos = khan.pos+Vector2.LEFT*44
	b.rival.pos = khan.pos+Vector2.RIGHT*45
	b._unit_step(khan,STEP)
	_check(khan.stomp_left>0 and khan.mp==200,"Hoof raised without paying")
	b._stun(khan,1)
	_check(khan.stomp_left<0 and khan.stomp_cd==0 and khan.mp==200,"Stun interrupts war stomp")
	khan.stun=0
	b._unit_step(khan,STEP)
	for i in 29: b._unit_step(khan,STEP)
	_check(b.hero.stun==0 and khan.mp==200,"Stomp not early")
	soldier = _find(b,"melee",1)
	soldier.pos = khan.pos+Vector2.DOWN*36
	b.rival.pos += Vector2.RIGHT*64
	b._unit_step(khan,STEP)
	_check(khan.mp==100 and khan.stomp_cd==20 and b.hero.stun==2 and soldier.stun==3,"Stomp on landing")
	_check(b.rival.stun==0 and b.hero.max_hp-b.hero.hp==18.75,"Dodge or take magic damage")
	b._unit_step(khan,STEP)
	_check(khan.stomp_left<0,"Cannot recast on cooldown")
	khan.stomp_cd = 0
	b.hero.immune = 2.0
	b._unit_step(khan,STEP)
	_check(khan.stomp_left<0,"Only one eligible victim")
	b.hero.immune = 0.0
	for i in 31: b._unit_step(khan,STEP)
	_check(khan.mp==0 and khan.stomp_cd==20,"Second stomp spends last mana")
	khan.stomp_cd=0
	b._unit_step(khan,STEP)
	_check(khan.stomp_left<0,"No third stomp")
	return true
