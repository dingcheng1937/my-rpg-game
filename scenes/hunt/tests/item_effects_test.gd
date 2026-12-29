extends SceneTree
## Godot --headless --path . --script res://scenes/hunt/tests/item_effects_test.gd

const Battle = preload("res://scenes/hunt/battle.gd")
const Run = preload("res://scenes/hunt/loadout.gd")
const Effects = preload("res://scenes/hunt/item_effects.gd")
const Items = preload("res://scenes/hunt/items.gd")
var checks := 0
var failures := 0


func _initialize() -> void:
	await process_frame
	var music := root.get_node_or_null("SoundManager/Music") as AudioStreamPlayer
	if music: music.stop()
	for test in [_all_actives,_charge_and_refresh,_damage,_defenses,_timing,_summons,_control,_auras,
			_self_targeting,_sharing,_travel,_shields,_preview]:
		_check(test.call()==true,test.get_method()+" completed")
	print("Hunt equipment: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: "+label)


func _game(ids: Array, melee := false):
	var l := Run.new(melee)
	for i in ids.size():
		if ids[i]>=0: _check(l.claim(ids[i],i),"equip %d" % ids[i])
	var b := Battle.new(l,721)
	b.start()
	b.hero.mp = 2000.0
	for i in 3:
		var u: Dictionary = b.enemies[i]
		u.pos = b.SPAWN+Vector2(30,i*12-12)
		u.max_hp = 2500.0
		u.hp = 2500.0
	return b


func _all_actives() -> bool:
	for id in range(18,187):
		if Items.scroll(id) or id in Items.REFERENCE: continue
		_check(not Items.mods(id).is_empty() or not Effects.desc(id).is_empty(),"defined %d" % id)
		if not Items.active(id): continue
		for melee in [true,false]:
			var b = _game([-1,-1,-1,-1,-1,id],melee)
			var u: Dictionary = b.enemies[1]
			var piece: Dictionary = b.loadout._worn[5]
			if id in [70,167]: b.item_effects.on_threat(b,u)
			if id == 174: b.item_effects.on_kill(b,b.enemies[0])
			if Effects.target(id) == "enemy":
				var mp: float = b.hero.mp
				_check(not b.use_item(5,u.pos,999999) and b.hero.mp==mp and piece.cd==0,"invalid %d" % id)
			_check(b.use_item(5,u.pos,u.id),"activate %d" % id)
			if Effects.cooldown(id)>0:
				_check(piece.cd>0 and not b.use_item(5,u.pos,u.id),"cooldown %d" % id)
			b.step(0.1)
			_check(b.hero.pos.is_finite(),"valid position %d" % id)
	return true


func _charge_and_refresh() -> bool:
	var b = _game([70,167,179,144,118,72])
	var l = b.loadout
	var u: Dictionary = b.enemies[0]
	_check(not b.use_item(0),"empty wand")
	for i in 21: b.item_effects.on_threat(b,u)
	_check(l.charges(0)==10 and l.charges(1)==17,"caps")
	b.hero.hp -= 180
	_check(b.use_item(0) and l.charges(0)==0 and b.hero.hp==b.hero.max_hp-30,"wand restore")
	_check(b.use_item(2) and l.charges(2)==5 and b.hero.drum>0,"drum")
	_check(b.use_item(4,u.pos,u.id) and u.hp==2100,"dagon")
	b.hero.cd[3] = 42.0
	b.hero.mp = 600
	_check(b.use_item(3) and l.item_cd(3)>0 and l.item_cd(4)==0 and b.hero.cd[3]==0,"refresh")
	for id in [73,74,72]: _check(b.use_item(5) and l.gear[5]==id and l._worn[5].item==id,"treads")
	return true


func _damage() -> bool:
	var b = _game([110,112,133,140,67,154],true)
	var u: Dictionary = b.enemies[0]
	var other: Dictionary = b.enemies[1]
	b._hit(u,100,false)
	_check(u.hp<2400 and other.hp<2500 and u.item_speed<1,"armor, cleave and slow")
	var prior: float = u.hp
	b.clock += 1.01
	b.item_effects.tick(b,0.01)
	_check(u.hp < prior,"poison tick")
	var storm = _game([96,93,91,109,64,99])
	for i in 18: storm._hit(storm.enemies[0],1,false)
	_check(storm.enemies[1].hp<2500 and storm.enemies[0].next_cast>4.0,"chain and feedback")
	var gold = _game([86])
	var before: int = gold.loadout.gold
	_check(not gold.use_item(0,gold.enemies[0].pos,1),"no midas on captains")
	_check(gold.use_item(0,gold.enemies[1].pos,2) and gold.loadout.gold==before+190,"midas")
	return true


func _defenses() -> bool:
	var b = _game([95,128,171,158,69,35])
	var u: Dictionary = b.enemies[0]
	b.use_item(0)
	_check(is_equal_approx(b.item_effects.on_hurt(b,u,100,true),100) and u.hp==2400,"reflect")
	b._hurt(200,"魔法爆发",true)
	_check(b.hero.hp==b.hero.max_hp and b.loadout.item_cd(1)>0,"spell block")
	b.use_item(2)
	var ratio: float = 1.0-b.loadout.stats.resistance
	_check(is_equal_approx(b.item_effects.on_hurt(b,u,405*ratio,true),5*ratio),"barrier before resistance")
	b.use_item(3)
	_check(b.item_effects.block_profile(b.loadout,u)==Vector2(50,1),"crimson replaces passive block")
	var hp: float = b.hero.hp
	b._hurt(60,"盾卫普攻",false)
	_check(is_equal_approx(hp-b.hero.hp,10*b.item_effects.physical_multiplier(b)),"crimson before armor")
	b.use_item(4)
	_check(b.hero.item_disarm and b.item_effects.on_hurt(b,u,100,false)==0,"ghost")
	b.use_item(5)
	_check(b.hero.immune==10 and b.loadout.item_cd(5)==80,"immunity")
	return true


func _shields() -> bool:
	for melee in [false,true]:
		for id in [65,173,147,158]:
			var b = _game([id],melee)
			var small: bool = id in [65,173]
			var block := (20.0 if small else 40.0)*(1.0 if melee else 0.5)
			var profile: Vector2 = b.item_effects.block_profile(b.loadout,b.enemies[1])
			_check(profile.is_equal_approx(Vector2(block,0.6 if small else 0.8)),"shield type and wielder")
			if id==173:
				_check(b.item_effects.block_profile(b.loadout,b.enemies[0]).y==1,"captain always triggers poor man's shield")
			var seen := {}
			for i in 64:
				b.hero.hp = b.hero.max_hp
				b._hurt(82,"盾卫普攻",false)
				var raw: float = (b.hero.max_hp-b.hero.hp)/b.item_effects.physical_multiplier(b)
				seen[roundi(raw)] = true
			_check(seen.size()==2 and seen.has(82) and seen.has(roundi(82-block)),"rolled shield outcomes")
	return true


func _preview() -> bool:
	var b = _game([79,141,58,152,65])
	var l = b.loadout
	_check(l.stats.leech==0 and _game([152],true).loadout.stats.leech==0.16,"offering melee lifesteal")
	_check("闪避" in l.item_effect(1) and "魔抗" in l.item_effect(2) and "格挡" in l.item_effect(4),"secondary contributions")
	_check(b.use_item(1) and "闪避" not in l.item_effect(1),"flutter disables butterfly evasion")
	b.item_effects.on_swing(b)
	b.item_effects.tick(b,0.01)
	_check("回血" not in l.item_effect(0) and l.stats.speed>l.base.speed+65,"broken boots and flutter")
	return true


func _timing() -> bool:
	var b = _game([161,176,117,66,77,79])
	var h: Dictionary = b.hero
	var hp: float = h.hp
	_check(b.use_item(0) and h.hp==hp+475,"armlet on")
	b.item_effects.tick(b,1)
	_check(h.hp==hp+435 and b.use_item(0) and h.hp==hp-40,"armlet cost")
	h.mp = 40.0
	_check(b.use_item(1) and h.mp==190,"soul ring")
	b.clock += 10.1
	b.item_effects.tick(b,0.01)
	_check(h.mp==40,"unused temporary mana expires")
	h.mp = 200.0
	b.use_item(2)
	_check(h.item_hidden,"hidden")
	var bonus: float = b.item_effects.on_swing(b)
	_check(not h.item_hidden and bonus==175 and b.item_effects.on_swing(b)==0,"break invisibility")
	b.use_item(3)
	b.move_to(b.SPAWN+Vector2(60,0))
	b.item_effects.tick(b,0.02)
	_check(not h.item_hidden,"movement breaks amulet")
	return true


func _summons() -> bool:
	var b = _game([124,115,101,85,186])
	var u: Dictionary = b.enemies[1]
	b.use_item(0)
	b.use_item(1)
	var gold: int = b.loadout.gold
	b.use_item(2,u.pos,u.id)
	_check(b.loadout.gold==gold and b.item_effects.summons.size()==5,"companions and no bounty")
	b.step(1.3)
	_check(b.enemies[0].hp<2500,"summons attack")
	b.clock += 60
	b.item_effects.tick(b,0.02)
	_check(b.item_effects.summons.is_empty(),"companions expire")
	return true


func _control() -> bool:
	var b = _game([104,165,184,181,178,183])
	var u: Dictionary = b.enemies[0]
	b.use_item(0,u.pos,u.id)
	_check(b.deal(u,200)==0 and u.item_invulnerable,"cyclone")
	b.clock += 2.51
	b.item_effects.tick(b,0.01)
	_check(not u.item_invulnerable and u.hp==2450,"cyclone landing")
	b.use_item(1,u.pos,u.id)
	b.use_item(2,u.pos,u.id)
	b.use_item(5,u.pos,u.id)
	_check(u.item_silence>0 and u.item_disarm>0 and u.item_speed<0.5,"simultaneous debuffs")
	var hit: float = b.deal(u,100,"physical")
	u.hp += 50
	b.clock += 5.01
	b.item_effects.tick(b,0.01)
	_check(is_equal_approx(u.hp,2500-1.3*hit),"orchid counts post-armor damage even if healed")
	_check(u.item_silence==0 and u.item_disarm==0 and u.item_speed==1,"expire debuffs")
	b.use_item(3,u.pos,u.id)
	b.use_item(4,u.pos,u.id)
	_check(b.deal(u,100,"physical")==0 and is_equal_approx(b.deal(u,100),175.0),"ethereal and veil")
	return true


func _auras() -> bool:
	var b = _game([134,152,163,136,156])
	var u: Dictionary = b.enemies[0]
	var attack: float = b.loadout.stats_for([134,-1,163,136,156,-1]).dmg
	b.hero.hp -= 100
	b.item_effects.tick(b,0.5)
	_check(u.hp==2450 and u.item_attack_speed<1 and b.loadout.stats.dmg>attack,"auras")
	_check(b.hero.hp>b.hero.max_hp-100,"heart")
	b.use_item(0)
	b.clock += 1.1
	b.item_effects.tick(b,0.01)
	_check(u.hp==2450,"burn toggled off")
	b.deal(u,9999)
	_check(b.loadout.charges(4)==9,"bloodstone charges")
	return true


func _self_targeting() -> bool:
	var b = _game([104,169,174,178,69])
	var h: Dictionary = b.hero
	var u: Dictionary = b.enemies[1]
	var feet: Vector2 = h.pos
	var head := feet-Vector2(0,24)
	_check(b.use_item(0,head) and h.item_cyclone and h.stun>2.4,"cyclone self")
	b._hurt(300,"测试",false)
	_check(h.hp==h.max_hp and not b.use_item(1,feet),"invulnerable, unable to act")
	b.step(2.53)
	_check(not h.item_cyclone and h.stun==0,"cyclone expired")
	h.mp = h.max_mp
	var old_pos: Vector2 = u.pos
	var facing: Vector2 = u.dir
	_check(b.use_item(1,u.pos,u.id) and u.pos.is_equal_approx(old_pos+facing*600*Effects.SCALE),"force enemy")
	_check(h.pos==feet,"enemy force leaves hero")
	h.hp = 40
	b.item_effects.on_kill(b,b.enemies[0])
	_check(b.use_item(2,head) and b.loadout.charges(2)==1,"urn self consumes")
	b.item_effects.tick(b,2)
	_check(is_equal_approx(h.hp,140),"urn restores over time")
	b._hurt(1,"测试",false)
	var hp: float = h.hp
	b.item_effects.tick(b,0.25)
	_check(h.hp==hp,"damage cancels urn")
	_check(b.use_item(3,feet) and h.item_disarm and h.hp==hp,"self ethereal no damage")
	_check(not b.use_item(4) and b.loadout.item_cd(4)>0,"ethereal shared cooldown")
	var force = _game([169])
	var dest: Vector2 = force.hero.pos+force.hero.dir*600*Effects.SCALE
	_check(force.use_item(0,force.hero.pos) and force.hero.pos.is_equal_approx(dest),"force self facing")
	return true


func _sharing() -> bool:
	var b = _game([115,115,124,126,144,117])
	var l = b.loadout
	_check(b.use_item(0) and not b.use_item(1),"duplicate manta cooldown")
	_check(b.use_item(2) and not b.use_item(3),"necronomicon all tiers")
	l.unequip(0)
	l.claim(115,0)
	_check(not b.use_item(0),"new copies respect active family cooldown")
	b.hero.mp = 2000
	_check(b.use_item(4),"refresh")
	b.hero.mp = 2000
	_check(b.use_item(0) and b.use_item(3),"refreshed summon items")
	_check(b.item_effects.summons.size()==4,"replace existing projections")
	_check(b.use_item(5),"blade equipped")
	l.unequip(5)
	b.step(0.05)
	_check(b.hero.item_hidden,"timed buff survives swapping")
	b.clock += 14
	b.item_effects.tick(b,0.1)
	_check(not b.hero.item_hidden,"swap never extends stealth")
	var armlet = _game([161])
	var raw: float = armlet.hero.hp
	armlet.use_item(0)
	armlet.loadout.unequip(0)
	armlet.item_effects.tick(armlet,0.0)
	_check(armlet.hero.hp==raw and armlet.loadout.boost.is_empty(),"armlet goes dormant in bag")
	armlet.loadout.equip(0,4)
	armlet.item_effects.tick(armlet,0.0)
	_check(armlet.hero.hp==raw+475,"armlet reapplied once")
	return true


func _travel() -> bool:
	var b = _game([75])
	var point := Vector2(1230,750)
	_check(not b.use_item(0) and b.hero.pos.is_finite(),"missing teleport point")
	_check(b.use_item(0,point) and b.hero.item_disarm,"teleport begins")
	b.step(2.93)
	_check(b.hero.pos==b.SPAWN,"teleport channels")
	b.step(0.1)
	_check(b.hero.pos.is_equal_approx(b._outside(point,b.SPAWN)) and not b.hero.item_disarm,"teleport complete")
	var cancelled = _game([75])
	cancelled.use_item(0,point)
	cancelled.move_to(cancelled.SPAWN+Vector2(0,36))
	cancelled.step(3.1)
	_check(cancelled.hero.pos.distance_to(point)>200 and cancelled.item_effects.travel_cd(cancelled)>45,"interrupt preserves cooldown")
	var shared = _game([75,195])
	_check(shared.use_item(0,point),"boots used before scroll")
	shared.step(3.1)
	_check(not shared.use_item(1),"scroll respects boots cooldown")
	var scroll = _game([75,195])
	_check(scroll.use_item(1),"scroll used before boots")
	scroll.step(3.1)
	_check(not scroll.use_item(0,point),"boots respect scroll cooldown")
	return true
