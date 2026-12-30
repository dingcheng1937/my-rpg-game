extends SceneTree
## Godot --headless --path . --script res://scenes/hunt/tests/ranger_test.gd
const Battle = preload("res://scenes/hunt/battle.gd")
const Run = preload("res://scenes/hunt/loadout.gd")
const Main = preload("res://scenes/hunt/main.tscn")
var checks := 0
var failures := 0


func _initialize() -> void:
	await process_frame
	var music := root.get_node_or_null("SoundManager/Music") as AudioStreamPlayer
	if music: music.stop()
	_selection()
	_line_shot()
	_vault()
	_volley()
	_starshot()
	await _scene()
	print("Hunt ranger: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _check(value: bool, label: String) -> void:
	checks += 1
	if value: return
	printerr("Failed: ", label)
	failures += 1


func _selection() -> void:
	var run := Run.new()
	run.claim(18,3)
	run.upgrade(0)
	var b := Battle.new(run, 17)
	for i in [2,1,0,2]:
		run.set_hero(i)
		b.sync_stats()
		_check(b.hero.name == ["烬林术士","铁誓卫士","赤羽游侠"][i], "hero name")
		_check(run.melee == (i == 1) and run.ranger == (i == 2), "hero type")
		_check(b.hero.hp == run.stats.max_hp and b.hero.mp == run.stats.max_mp, "full resources")
		_check(run.ranks[0] == 1 and run.gear[3] == 18, "abilities and equipment persist")
	_check(run.base.primary == "agi" and run.stats.dmg == 44, "agility scales bow damage")
	_check(absf(run.stats.attack_point - 0.2) < 0.01, "short windup")
	_check(b.power(0) == 85 + 26, "agility scales piercing arrow")
	run.set_melee(false)
	b.sync_stats()
	_check(not run.ranger and b.abilities()[0].name == "炎潮", "legacy hero switch")


func _fight():
	var run := Run.new()
	run.set_hero(2)
	run.gain_xp(run.Lane.EXPERIENCE.total_xp[5])
	for i in 4: run.upgrade(i)
	var b := Battle.new(run, 17)
	b.obstacles.clear()
	for u in b.enemies:
		u.stun = 10.0
		u.hp = 2000.0
		u.max_hp = 2000.0
	b.hero.dir = Vector2.RIGHT
	b.start()
	return b


func _line_shot() -> void:
	var b = _fight()
	var h: Dictionary = b.hero
	for i in 3: b.enemies[i].pos = h.pos + Vector2(80 + i*80,0)
	b.obstacles.append({"pos":h.pos + Vector2(205,0), "radius":20.0, "kind":"tree"})
	var tip: Vector2 = b.Ranger.arrow_tip(b,Vector2.RIGHT)
	_check(tip == h.pos+Vector2(185,0), "preview terminates at cover")
	_check(b.cast_at(0,tip), "aim piercing arrow")
	b.step(0.20)
	_check(b.enemies[0].hp < 2000 and b.enemies[1].hp < 2000, "pierces two guards")
	_check(b.enemies[2].hp == 2000, "cover stops arrow")
	_check(h.cd[0] > 0 and h.stacks == 0 and b.effects.is_empty(), "no mage wave or embers")


func _vault() -> void:
	var b = _fight()
	var h: Dictionary = b.hero
	var origin: Vector2 = h.pos
	var landing := origin - Vector2(142,0)
	b.obstacles.append({"pos":origin - Vector2(70,0), "radius":18.0, "kind":"rock"})
	var u: Dictionary = b.enemies[0]
	u.pos = origin + Vector2(60,0)
	u.stun = 0.0
	u.next_cast = 99.0
	b.pursue(u.id)
	h.timer = 1.0
	_check(not b.cast_at(1,b.obstacles[0].pos) and h.cd[1] == 0, "reject rock landing")
	_check(not b.cast_at(1,origin + Vector2(0,220)), "reject distant landing")
	_check(b.cast_at(1,landing), "vault away from a target")
	b.step(0.12)
	_check(h.pos == origin and h.cd[1]==0 and not b.approach.is_empty(),"turn before a backwards vault")
	b.step(0.15)
	_check(h.pos == landing and not b.chasing and h.timer == 0, "vault and reset")
	_check(u.hp < 2000 and u.stun > 0.5, "stun near departure")


func _volley() -> void:
	var b = _fight()
	_check(not b.can_aim(2), "passive cannot be cast")
	for i in 4:
		b._shoot(b.hero,b.enemies[i%2],b.loadout.stats.dmg,480)
		var bolt: Dictionary = b.bolts.back()
		_check(bolt.bonus == (b.power(2) if i == 2 else 0), "third arrow bonus")
		_check(b.hero.plumes == (i+1)%3 and bolt.get("charged",false) == (i == 2), "charge feedback")


func _starshot() -> void:
	var b = _fight()
	var victim: Dictionary = b.enemies[0]
	victim.pos = b.hero.pos + Vector2(190,0)
	b.enemies[1].pos = victim.pos + Vector2(0,120)
	b.enemies[2].pos = victim.pos + Vector2(0,-155)
	var cost: int = b.cost(3)
	var power: int = b.power(3)
	var radius: float = b.Ranger.radius(b,3)
	b.loadout.claim(30,0)
	b.sync_stats()
	_check(b.cost(3) == cost and b.power(3) == power+120, "independent scepter stats")
	_check(b.Ranger.radius(b,3) == radius+35 and b.reach(3) == 285, "scepter area")
	_check(not b.cast_at(3,victim.pos), "requires a target")
	_check(b.cast_at(3,victim.pos,victim.id), "target starshot")
	b.step(0.27)
	_check(victim.hp < 2000 and b.enemies[1].hp < 2000 and b.enemies[2].hp == 2000, "scepter splash")


func _scene() -> void:
	var game = Main.instantiate()
	game.persist = false
	game.muted = true
	root.add_child(game)
	game.set_process(false)
	game.set_process_input(false)
	game._act("hero")
	game._act("hero")
	_check(game.loadout.ranger and game.hero_index == 2, "cycle to ranger")
	game.new_run(17)
	_check(game.battle.hero.name == "赤羽游侠", "replay retains ranger")
	game._act("go")
	game.loadout.gain_xp(Run.Lane.EXPERIENCE.total_xp[5])
	game._next_choice()
	# Rig only the deals. Use the same learn, stash, and equip actions as
	# the player, including one decision for every level gained.
	for id in [9,10,12,13,11]:
		_check(game.screen == "draft","level-up draft")
		game.loadout.choices.assign([id,14,15])
		game._skill_action("choose",0)
		if id in [12,13]: game._skill_action("store",-1)
		else: game._skill_action("put_skill",{9:1,10:4,11:3}[id])
	_check(game.screen == "" and game.loadout.slots == [8,9,-1,11,10,-1],"ranger skills and passive slot")
	var b = game.battle
	var u: Dictionary = b.enemies[0]
	u.pos = b.hero.pos + Vector2(139,0)
	u.hp = 2000.0
	u.max_hp = 2000.0
	u.stun = 3.0
	for i in [0,1,3]:
		game._act("skill",i)
		_check(game.aim_slot == i, "aim ranger skill")
		var point: Vector2 = b.hero.pos - Vector2(60,0) if i == 1 else u.pos
		game.field.aim_slot = i
		game.field.aim_point = point
		game.field.hover_id = u.id if i == 3 else -1
		game.field.advance(0.01)
		await process_frame
		game.cursor = point + game.field.position
		game._click(MOUSE_BUTTON_LEFT)
		for step in 26:
			if b.hero.cd[i]>0: break
			b.step(b.DT)
		_check(b.hero.cd[i] > 0, "release through scene input within turn plus windup")
		game.field.aim_slot = -1
		game.field.advance(0.03)
		await process_frame
	game.queue_free()
	await process_frame
