extends SceneTree
## Godot --headless --path . --script res://scenes/hunt/tests/skill_runtime_test.gd
const Book = preload("res://scenes/hunt/skill_book.gd")
const Run = preload("res://scenes/hunt/loadout.gd")
const Battle = preload("res://scenes/hunt/battle.gd")
var checks := 0
var failures := 0


func _initialize() -> void:
	await process_frame
	var music := root.get_node_or_null("SoundManager/Music") as AudioStreamPlayer
	if music: music.stop()
	_catalogue()
	_all_casts()
	_socket_changes()
	_passives()
	_gear_combinations()
	_stacks_and_centers()
	_aim_and_scepter()
	print("Hunt skill runtime: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _catalogue() -> void:
	var icons := {}
	var passives := 0
	_check(Book.ALL.size() == 30,"30 distinct skills")
	for skill: Dictionary in Book.ALL:
		if skill.target == "passive": passives += 1
		_check(skill.icon != null and not icons.has(skill.icon),skill.name+" distinct icon")
		icons[skill.icon] = true
		var ranks := 3 if skill.get("ultimate",false) else 4
		_check(skill.power.size()==ranks and skill.cd.size()==ranks and skill.cost.size()==ranks,
			skill.name+" all levels have values")
	_check(passives == 9,"9 passive skills")


func _fight(role: int):
	var l := Run.new()
	l.start_build(role,88)
	for id in Book.ALL.size(): l.known[id] = 1
	var b := Battle.new(l,88)
	b.obstacles.clear()
	b.hero.timer = 60.0
	b.hero.dir = Vector2.RIGHT
	for u in b.enemies:
		u.stun = 30.0
		u.max_hp = 10000.0
		u.hp = u.max_hp
		u.armor = 0.0
	b.enemies[0].pos = b.hero.pos + Vector2.RIGHT*60
	b.enemies[1].pos = b.hero.pos + Vector2(88,60)
	b.start()
	return b


func _equip(b, slots: Array) -> void:
	b.loadout.slots = slots
	b.loadout.sync_skills()
	b.skill_changed()


func _all_casts() -> void:
	for role in 3:
		var b = _fight(role)
		var h: Dictionary = b.hero
		var u: Dictionary = b.enemies[0]
		for id in Book.ALL.size():
			var skill: Dictionary = b.loadout.skill_rows[id]
			var reference: Dictionary = Book.ALL[id].duplicate()
			reference.windup = b.loadout.profile.get("casts",{}).get(id,reference.windup)
			_check(skill==reference,"hero overrides only the configured windup")
			if skill.target == "passive": continue
			for slot in 4:
				h.pos = b.SPAWN
				h.mp = 1000.0
				h.hp = 200.0
				u.pos = h.pos + Vector2.RIGHT*60
				u.hp = u.max_hp
				u.afflictions = {}
				b.spells.refresh(b)
				var sockets := [-1,-1,-1,-1,-1,-1]
				sockets[slot] = id
				b.loadout.known[id] = skill.power.size() if slot == 2 else 1
				_equip(b,sockets)
				var label := "%d %d %s" % [role,slot,skill.name]
				_check(b.abilities()[slot] == skill,label+" definition")
				_check(b.cast_at(slot,u.pos,u.id),label+" cast")
				b._hero_step(skill.windup)
				_check(h.cast.is_empty() and h.mp < 1000 and h.cd[slot] > 0,label+" release")
				for tick in 155:
					if b.effects.is_empty(): break
					b.clock += b.DT # do not freeze delayed spells on the release tick
					b._advance_spells(b.DT)
				_check(b.effects.is_empty(),label+" expiration")
				match id:
					Book.BLOOM: _check(h.hp > 200, label+" heal")
					Book.BARRIER:
						b._hurt(50,"physical",false)
						_check(h.hp == 200, label+" shield")
					_: _check(u.hp < u.max_hp,label+" damage")


func _socket_changes() -> void:
	var b = _fight(2)
	var h: Dictionary = b.hero
	var target: Dictionary = b.enemies[0]
	_equip(b,[Book.LEAP,-1,Book.SEAL,Book.THUNDER,Book.EMBERS,Book.VOLLEY])
	_check(not b.can_aim(1),"empty slot")
	_check(b.cast_at(2,target.pos),"cast seal on E")
	b.step(0.32)
	_check(h.stacks == 1 and not b.effects.is_empty(),"seal launched and passive triggered")
	var cd: float = h.cd[2]
	target.stun = 0.0
	_equip(b,[Book.LEAP,-1,Book.BLOOM,Book.THUNDER,Book.SIPHON,Book.VOLLEY])
	_check(h.stacks == 0 and h.cd[2] == 0.0,"discard old stacks without transferring cooldown")
	b.step(0.51)
	_check(target.stun > 1.4 and target.hp == target.max_hp-120,"seal still detonates under old rules")
	_equip(b,[Book.SEAL,Book.LEAP,Book.BLOOM,Book.THUNDER,Book.SIPHON,Book.VOLLEY])
	_check(absf(h.cd[0] - cd + 0.5) < 0.03 and not b.can_aim(0),"cooldown kept while stowed")
	h.mp = h.max_mp
	h.dir = Vector2.UP
	_check(b.cast_at(1,h.pos + Vector2.UP*100) and b.leaping(),"ranger leaps on W")
	b.step(0.3)
	_check(b.cast_at(2,h.pos) and not b.queued_cast.is_empty(),"queue a new cast")
	_equip(b,[Book.SEAL,Book.VAULT,Book.CHAIN,Book.THUNDER,Book.SIPHON,Book.VOLLEY])
	_check(h.cast.is_empty() and b.queued_cast.is_empty(),"removing queued and winding-up skills cancels both")
	_equip(b,[-1,Book.VAULT,Book.CHAIN,Book.THUNDER,Book.SIPHON,Book.VOLLEY])
	b.loadout.claim(144,0)
	b.sync_stats()
	h.mp = 500
	_check(b.use_item(0),"refresher")
	_equip(b,[-1,Book.VAULT,Book.SEAL,Book.THUNDER,Book.SIPHON,Book.VOLLEY])
	_check(h.cd[2] == 0,"refresher covers stowed skills")


func _passives() -> void:
	for role in 3:
		var b = _fight(role)
		var h: Dictionary = b.hero
		var u: Dictionary = b.enemies[0]
		var other: Dictionary = b.enemies[1]
		h.hp = 100.0
		_equip(b,[-1,-1,Book.SLASH,-1,Book.SIPHON,Book.VOLLEY])
		for i in 3: b._hit(u,100,false)
		_check(u.hp == u.max_hp-335 and h.plumes == 0,"third attack and melee/ranged bonus")
		_check(absf(h.hp-116.75)<0.01,"siphon includes third attack")
		_equip(b,[-1,-1,Book.SLASH,-1,Book.AMBUSH,Book.SPLASH])
		var before: float = u.hp
		b._hit(u,100,false)
		_check(before-u.hp == 124 and other.hp < other.max_hp,"ambush and splash")
		_equip(b,[-1,-1,Book.SLASH,-1,Book.FOCUS,Book.GRIT])
		h.mp = 100.0
		b._hit(u,100,false)
		_check(h.mp == 104 and b.spells.absorb(b,100) == 88,"mana and mitigation")
		_equip(b,[-1,-1,Book.SLASH,-1,Book.ECHO,Book.REAP])
		_check(b.cast_at(2,u.pos),"E slash")
		b._hero_step(0.25)
		before = u.hp
		b._hit(u,100,false)
		_check(before-u.hp == 130,"echo attack")
		before = h.hp
		b.deal(other,10000)
		_check(h.hp == before+12,"restore on kill")
	var ranged = _fight(0)
	_equip(ranged,[-1,-1,-1,-1,Book.SIPHON,Book.AMBUSH])
	ranged.hero.hp = 100.0
	ranged._shoot(ranged.hero,ranged.enemies[0],100,600)
	_equip(ranged,[-1,-1,-1,-1,-1,-1])
	ranged._advance_bolts(0.2)
	_check(absf(ranged.hero.hp-106.2)<0.01,"projectile keeps passives from launch")


func _gear_combinations() -> void:
	for role in 3:
		var b = _fight(role)
		var enemy: Dictionary = b.enemies[0]
		var nearby: Dictionary = b.enemies[1]
		b.loadout.claim(55,0)
		_equip(b,[Book.BREACH,-1,-1,-1,Book.VOLLEY,Book.SIPHON])
		b.hero.hp = 100.0
		for i in 3: b._hit(enemy,100,false)
		_check(is_equal_approx(b.hero.hp,167.0),"mask and siphon both leech from all 335 damage")
		_equip(b,[Book.BREACH,-1,-1,-1,Book.VOLLEY,Book.SPLASH])
		b.hero.hp = 100.0
		var before: float = nearby.hp
		for i in 3: b._hit(enemy,100,false)
		_check(is_equal_approx(b.hero.hp,150.25) and absf(before-nearby.hp-60.3)<0.01,
			"switching to splash keeps mask and does not leech twice")
		b.loadout.claim(142,1)
		b.sync_stats()
		var armor: float = b.loadout.stats.armor
		enemy.armor = 7.0
		_check(b.use_item(1,enemy.pos,enemy.id) and is_equal_approx(b.loadout.stats.armor,armor-7),
			"medallion also costs the wearer seven armor")
		_check(b.cast_at(0,enemy.pos,enemy.id),"can cast breach on a marked target")
		before = enemy.hp
		b._hero_step(0.2)
		_check(is_equal_approx(before-enemy.hp,85.0) and enemy.afflictions.medallion==7.0,
			"breach and medallion share one armor penalty and keep longer duration")


func _stacks_and_centers() -> void:
	for role in 3:
		var b = _fight(role)
		var h: Dictionary = b.hero
		var l = b.loadout
		var u: Dictionary = b.enemies[0]
		var far: Dictionary = b.enemies[1]
		_equip(b,[Book.VAULT,Book.BLOOM,Book.BARRIER,Book.LEAP,Book.EMBERS,Book.VOLLEY])
		var ias: float = l.stats.ias
		var speed: float = l.stats.speed
		var origin: Vector2 = h.pos
		var landing := origin + Vector2.RIGHT*150
		h.mp = 1000
		u.pos = origin
		far.pos = landing
		b._hit(u,10,false)
		var hp: float = u.hp
		_check(b.cast_at(0,landing),"vault with cross-class passives")
		b._hero_step(0.15)
		_check(u.hp < hp and far.hp == far.max_hp,"vault hits origin only")
		h.pos = origin
		hp = u.hp
		_check(b.cast_at(3,landing),"leap with cross-class passives")
		b._hero_step(0.45)
		_check(u.hp == hp and far.hp < far.max_hp,"leap hits landing only")
		for slot in [1,2]:
			_check(b.cast_at(slot,h.pos),"self cast grants embers")
			b._hero_step(0.25)
		_check(h.stacks == 3 and h.plumes == 1,"embers capped without overwriting volley")
		_check(l.stats.ias == ias+120 and is_equal_approx(l.stats.speed,speed*1.15),"stacked speed on every hero")
		_equip(b,[Book.VAULT,Book.BLOOM,Book.BARRIER,Book.LEAP,Book.VOLLEY,Book.EMBERS])
		_check(h.stacks == 3 and h.plumes == 1,"moving equipped passives preserves charges")
		_equip(b,[Book.VAULT,Book.BLOOM,Book.BARRIER,Book.LEAP,-1,-1])
		_check(h.stacks == 0 and h.plumes == 0 and l.stats.ias == ias and l.stats.speed == speed,
			"removing both passives resets both effects")


func _aim_and_scepter() -> void:
	var b = _fight(1)
	_equip(b,[Book.THUNDER,Book.STAR,Book.VORTEX,Book.LEAP,-1,-1])
	_check(not b.cast_at(0,b.hero.pos),"targeted Q needs an enemy")
	_check(b.cast_at(3,b.hero.pos+Vector2.RIGHT*140) and b.leaping(),"ground R works without enemy")
	b.step(0.45)
	_check(b.hero.pos == b.SPAWN + Vector2.RIGHT*140,"R landed at chosen position")
	var reach: float = b.reach(0)
	var power: int = b.power(1)
	var star: float = b.radius(1)
	var vortex: float = b.radius(2)
	b.loadout.claim(30,0)
	b.sync_stats()
	_check(b.reach(0)>reach and b.power(1)==power+120,"scepter follows Q and W")
	_check(b.radius(1)==star+35 and b.radius(2)==vortex+40,"scepter areas follow skill IDs")
