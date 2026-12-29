extends SceneTree
const Battle = preload("res://scenes/hunt/battle.gd")
const Run = preload("res://scenes/hunt/loadout.gd")
var failures := 0
var checks := 0


func _initialize() -> void:
	await process_frame
	var music := root.get_node_or_null("SoundManager/Music") as AudioStreamPlayer
	if music: music.stop()
	for test in [_courier,_recovery,_utilities,_mobility,_death]:
		_check(test.call()==true, test.get_method())
	print("Hunt supplies: %d checks, %d failures" % [checks,failures])
	await create_timer(0.45).timeout
	quit(1 if failures else 0)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _game(items: Array):
	var l := Run.new()
	for i in items.size(): l.claim(items[i],i)
	var b := Battle.new(l,11)
	b.start()
	return b


func _courier() -> bool:
	var b = _game([187,188,189])
	var s = b.supplies
	b.chests.append({"id":1,"pos":b.SPAWN+Vector2(230,0)})
	_check(b.nearest_chest().is_empty() and not b.use_item(1),"upgrade needs courier")
	_check(b.use_item(0) and s.courier==1 and b.loadout.gear[0]<0,"enable courier")
	_check(b.nearest_chest().id==1 and b.open_chest(1).id==1,"remote pickup")
	_check(s.pickup_range(b)==b.CHEST_RANGE and s.delivery==12,"cooldown")
	_check(b.use_item(1) and s.courier==2 and s.pickup_range(b)==480,"upgrade courier")
	_check(not b.use_item(2) and b.loadout.gear[2]==189,"no wasted purchase")
	b = _game([189])
	_check(b.use_item(0) and b.supplies.courier==2,"pre-upgraded courier")
	return true


func _recovery() -> bool:
	var b = _game([197,198,199,204])
	var h: Dictionary = b.hero
	_check(not b.use_item(0) and b.loadout.gear[0]==197, "full health does not consume")
	_check(not b.use_item(1) and b.loadout.gear[1]==198, "full mana does not consume")
	_check(not b.use_item(3) and b.loadout.gear[3]==204, "full health and mana preserve cheese")
	h.hp = 75
	h.mp = 15
	_check(b.use_item(0) and b.use_item(1),"salve and clarity")
	# Isolate the item tick from passive recovery near the spawn.
	b.supplies.tick(b,1.0)
	_check(h.hp==115 and h.mp==18.75,"timed recovery")
	b._hurt(1,"打断",false)
	_check(b.supplies.recovery.is_empty(),"damage cancels consumables")
	_check(b.use_item(2) and b.loadout.charges(2)==2,"bottle charge")
	b.step(3.1)
	_check(h.hp>=248 and h.mp>88 and b.loadout.charges(2)==2,"bottle heals, cannot refill in combat")
	b.step(4)
	_check(b.loadout.charges(2)==3,"refill at spawn")
	h.hp=1
	h.mp=1
	_check(b.use_item(3) and h.hp==h.max_hp and h.mp==h.max_mp,"cheese")
	return true


func _utilities() -> bool:
	var b = _game([193,194,196,200,201,202])
	var s = b.supplies
	var h: Dictionary = b.hero
	var enemy := {"kind":"sniper","captain":false,"boss":false,"pos":h.pos+Vector2(200,0)}
	_check(not s.camouflaged(b,enemy),"gem reveals")
	b.loadout.unequip(1)
	_check(s.camouflaged(b,enemy),"sniper camouflage")
	_check(not b.use_item(3,enemy.pos) and b.loadout.charges(3)==2,"bad ward range")
	_check(b.use_item(3,h.pos) and b.use_item(4,h.pos) and s.wards.size()==2,"wards")
	_check(not s.camouflaged(b,enemy),"sentry reveals")
	b.clock = 241
	s.tick(b,b.DT)
	_check(s.wards.size()==1 and s.camouflaged(b,enemy),"sentry expires")
	var sniper: Dictionary = b.enemies[0]
	sniper.kind="sniper"
	sniper.captain=false
	sniper.pos=h.pos+Vector2(145,0)
	_check(b.use_item(5) and s.revealed(b,sniper) and sniper.item_speed==0.85 and b.loadout.item_cd(5)==60,"dust reveals and slows")
	_check(is_equal_approx(s.attack_factor(b,sniper),1.12),"quelling blade")
	var count: int = b.obstacles.size()
	h.pos = b.obstacles[0].pos + Vector2(100,0)
	_check(b.use_item(0) and b.obstacles.size()==count-1,"cut tree")
	for tree in b.obstacles:
		if tree.kind=="tree":
			h.pos = tree.pos+Vector2(100,0)
			break
	_check(b.use_item(2) and b.loadout.charges(2)==3 and 196 in s.recovery,"consume tree")
	return true


func _mobility() -> bool:
	var b = _game([192,195,203,195])
	var s = b.supplies
	var h: Dictionary = b.hero
	var start: Vector2 = h.pos
	_check(not b.use_item(0,start+Vector2(400,0)) and b.loadout.item_cd(0)==0,"blink range")
	b._hurt(1,"受击",true)
	_check(not b.use_item(0,start+Vector2(100,0)),"blink disabled after damage")
	b.step(3.1)
	_check(b.use_item(0,start+Vector2(0,-135)) and h.pos!=start,"blink")
	_check(b.use_item(1) and not b.use_item(3),"channel once")
	b.step(3.2)
	_check(h.pos==start and not b.use_item(3),"town portal, shared cooldown")
	var speed: float = b.loadout.stats.speed
	_check(b.use_item(2) and s.smoked(b) and b.loadout.stats.speed>speed,"smoke")
	b._hurt(1,"受击",false)
	_check(not s.smoked(b) and b.loadout.stats.speed==speed,"smoke breaks")
	return true


func _death() -> bool:
	var b = _game([205])
	b._hurt(99999,"致命",false)
	_check(b.hero.hp==b.hero.max_hp and b.loadout.gear[0]<0,"aegis consumed")
	b._hurt(99999,"致命",false)
	b.step(0.1)
	_check(b.phase=="lost","no second resurrection")
	return true
