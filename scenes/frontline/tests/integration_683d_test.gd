extends SceneTree
## Economy and spell transactions. No map, downloads, or gameplay flags required.
const Battle = preload("res://scenes/frontline/battle.gd")
const Shop = Battle.Shop
const DT := 1.0 / 60.0
var checks := 0
var errors := 0

func _initialize() -> void:
	await process_frame
	var music := root.get_node_or_null("SoundManager/Music") as AudioStreamPlayer
	if music: music.stop()
	for i in 12: await physics_frame
	for scenario in [_targeting,_storage,_defense,_death,_lane,_shopping,_bursts,_drum]:
		_test(scenario.call() == true,scenario.get_method())
	print("6.83d integration: %d checks, %d failures" % [checks,errors])
	quit(1 if errors else 0)

func _test(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(label)

func _mage() -> Battle:
	var b := Battle.new()
	b.coins = 12000
	b.rival_coins = 12000
	b.hero.ranks = [4,4,4,3]
	b.hero.level = 16
	b._refresh_stats(b.hero)
	b.start()
	return b

func _targeting() -> bool:
	var b := _mage()
	var h := b.hero
	var v := b.rival
	_test(b.buy(Shop.SCEPTER) and b.cost(3)==640 and is_equal_approx(b.reach(3),900*Battle.Skills.SCALE),"Scepter range and cost")
	h.pos = Vector2(465,500)
	v.pos = h.pos+Vector2(246,0)
	b._activate_immunity(v)
	v.hp = 1200.0
	v.max_hp = 1200.0
	var mana: float = h.mp
	_test(b.cast(3,b.center(v)),"An upgraded bolt can target a spell-immune hero")
	for i in 26: b._casting(h,DT)
	_test(h.mp == mana and h.cast_left>0,"No payment before release")
	b._casting(h,DT)
	_test(h.mp == mana-640 and b.cooldowns[3]==50 and h.stacks==1,"One payment and one stack")
	b.stop()
	v.pos += Vector2(400,0)
	for i in 14: b._spell_step(DT)
	_test(v.hp==1200.0,"No immediate hit")
	b._spell_step(DT)
	_test(v.hp==250.0,"In-flight bolt tracks out of sight and pierces immunity and resistance")
	v.pos = h.pos+Vector2(124,0)
	b.cooldowns[3]=0.0
	h.mp=h.max_mp
	_test(b.cast(1,b.center(v)),"Ground casts remain legal")
	b._casting(h,0.46)
	b._spell_step(0.51)
	_test(v.hp==250.0 and v.stun==0 and h.stacks==2,"Magic immunity prevents damage and stun")
	for i in 3:
		b.cooldowns[0]=0.0
		h.mp=h.max_mp
		b.cast(0,b.center(v))
		b._casting(h,0.46)
		b._buffs(h,0.30)
	_test(h.stacks==3 and h.stack_left>9.6,"Recasts refresh the full stack")
	b._buffs(h,10.0)
	_test(h.stacks==0,"Stack expiry")
	return true

func _storage() -> bool:
	var b := _mage()
	var h := b.hero
	_test(b.buy(Shop.COURIER) and b.use_item(0) and h.courier==1 and b.inventory.is_empty(),"Register ground courier")
	_test(b.buy(Shop.FLIGHT) and b.use_item(0) and h.courier==2,"Upgrade an active courier")
	for part in [31,32,33]: _test(b.buy(part),"Carry a staff component")
	h.pos=Vector2(520,500)
	_test(b.buy(34) and not h.scepter and b.stash==[34],"Shopping remotely puts the piece in storage")
	b._buffs(h,5.9)
	_test(not h.scepter and b.stash==[34],"Delivery takes time")
	var balance := b.coins
	b._buffs(h,0.11)
	_test(h.scepter and b.inventory==[Shop.SCEPTER] and b.stash.is_empty() and b.coins==balance,"Arrival completes the recipe without a second charge")
	_test(not b.sell(0) and b.coins==balance,"No remote sale")
	h.pos = b.BASE
	_test(b.sell(0) and not h.scepter and b.coins==balance+2100,"Selling removes the upgrade")
	_test(b.buy(72) and b.use_item(0) and b.inventory==[73],"Attribute boot toggle")
	var hp: float = h.max_hp
	_test(b.use_item(0) and b.inventory==[74] and h.max_hp==hp-152,"Conversion rebuilds stats")
	return true

func _defense() -> bool:
	var b := _mage()
	_test(b.buy(Shop.BKB),"Buy immunity")
	for i in 7:
		_test(b.use_item(0) and b.hero.immune==maxi(5,10-i) and b.hero.bkb_left==maxi(55,80-5*i),"Immunity duration and cooldown")
		_test(not b.use_item(0),"Shared cooldown")
		b._buffs(b.hero,81)
	_test(b.buy_for(b.rival,Shop.SPELL_SHIELD),"Buy spell block")
	b.rival.pos=b.hero.pos+Vector2(120,0)
	var hp: float = b.rival.hp
	b.cast(3,b.center(b.rival))
	b._casting(b.hero,0.45)
	b._spell_step(0.26)
	_test(b.rival.shield_left==17 and b.rival.hp==hp and b.cooldowns[3]>0,"Spell block consumes the cast")
	b.cooldowns[3]=0.0
	b.hero.mp=b.hero.max_mp
	b.cast(3,b.center(b.rival))
	b._casting(b.hero,0.45)
	b._spell_step(0.26)
	_test(b.rival.hp==maxf(0,hp-950*0.75),"Unblocked normal damage respects magic resistance")
	return true

func _death() -> bool:
	var b := Battle.new()
	b.start()
	b.rival.pos=b.hero.pos+Vector2(90,0)
	b._damage(b.rival,b.hero,20000)
	_test(b.respawn_left==8 and b.coins==595 and b.rival_coins==1031,"First blood and unreliable loss")
	var cost := b.buyback_price()
	_test(b.buyback() and b.coins==595-cost and b.buyback_left==420 and b.hero.hp==b.hero.max_hp,"Buyback commits exactly once")
	_test(not b.buyback(),"Cannot buy back twice")
	b._damage(b.rival,b.hero,20000)
	_test(b.respawn_left==10 and not b.buyback(),"Second death includes penalty and cooldown")
	var other := Battle.new()
	other.start()
	other._grant(other.hero,other.hero.pos,400,0,true)
	other.coins=400
	other._damage(other.rival,other.hero,20000)
	_test(other.coins==400,"Reliable income survives death")
	return true

func _lane() -> bool:
	var b := Battle.new()
	b.start()
	var tower: Dictionary=b.towers[0]
	tower.hp=tower.max_hp*0.10
	_test(not b.can_deny(b.hero,tower),"No deny at ten percent")
	tower.hp=100
	b.issue(b.center(tower),true)
	_test(b.attack_target==tower.id,"A-click targets an allied tower below ten percent")
	b._damage(b.hero,tower,500)
	_test(tower.hp==0 and b.rival_coins==625+80 and b.hero.denies==1,"Tower deny still pays half team gold")
	b.wave=7
	b._spawn_wave(false)
	for unit in b.units:
		if unit.kind=="siege" and unit.team==1:
			_test(not b._spell_target(unit,b.hero),"Siege is mechanical")
			b._damage(b.hero,unit,99999,true)
			_test(unit.hp==unit.max_hp,"Siege immune to spells")
	return true

func _shopping() -> bool:
	for hero in ["ninja_mage","wind_hunter"]:
		var bag := []
		for i in 20:
			var purchase := Shop.lane_purchase(hero,bag,50000)
			if purchase<0: break
			_test(Shop.buy(bag,50000,purchase).ok,"Recipe route can proceed")
		_test(bag.size()==6 and bag.has(Shop.BKB) and bag.has(Shop.SPELL_SHIELD),"Complete six-slot map-based loadout")
	return true

func _bursts() -> bool:
	var b := Battle.new("wind_hunter")
	b.start()
	var h := b.hero
	h.pos=Vector2(450,485)
	h.ranks=[4,4,4,3]
	h.level=16
	b._refresh_stats(h)
	var v := b.rival
	v.pos=h.pos+Vector2(450*Battle.Skills.SCALE,0)
	v.hp=1500
	for i in 3:
		_test(b.cast(i,Vector2.LEFT*1000),"Three independent ranges")
		b._casting(h,0.66)
		_test(b.cooldowns[i]==0 and h.cast_left>0,"0.67 s wind-up")
		b._casting(h,0.011)
		_test(is_equal_approx(v.hp,1500.0-325.0*0.75*(i+1)),"All three ranges overlap on the middle point")
	h.souls=36
	var mana: float = h.mp
	b.cast(3,Vector2.ZERO)
	b._casting(h,1.65)
	_test(h.mp==mana and b._effects.is_empty(),"Ultimate still interruptible")
	b.stop()
	_test(h.mp==mana and b.cooldowns[3]==0,"Cancelling the ultimate costs nothing")
	return true

func _drum() -> bool:
	var b := _mage()
	_test(b.buy(Shop.DRUM) and b.hero.drum_charges==6,"New drum carries six charges")
	var price := b.coins
	_test(not b.buy(Shop.DRUM_SCROLL) and b.coins==price,"Full charges reject accidental duplicate scroll")
	for i in 5: _test(b.buy(0),"Fill the remaining slots")
	var speed: float=b.hero.speed
	_test(b.use_item(0) and b.hero.drum_charges==5 and b.hero.speed>speed,"Drum accelerates the owner")
	_test(b.units.any(func(u): return u.team==0 and u.kind=="melee" and u.drum_buff>0),"Drum reaches the nearby friendly wave")
	_test(b.rival.drum_buff==0 and not b.use_item(0),"Drum does not buff the enemy or bypass cooldown")
	_test(b.buy(Shop.DRUM_SCROLL) and b.hero.drum_charges==6 and b.inventory.size()==6,"Refill in a full inventory")
	b.hero.drum_charges=0
	_test(b.buy(Shop.DRUM_SCROLL) and b.hero.drum_charges==6 and b.hero.drum_cd==30,"Recharging empty drum preserves cooldown")
	return true
