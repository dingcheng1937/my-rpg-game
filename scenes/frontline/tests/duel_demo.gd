extends SceneTree
## Two live openings, about 50 seconds. Capture at --fixed-fps 30 --write-movie <path>.avi.
## Shop before the clock starts. Every skill point, coin and ingredient comes from play.
const Front = preload("res://scenes/frontline/main.tscn")
const FPS := 30
const BAND := 25
const PENDANT := 26
const BLADE := 0
var game
var seal_warning := false


func _initialize() -> void:
	call_deferred("_run")


func _observe(kind: String, _pos: Vector2, _end: Vector2, _radius: float) -> void:
	if kind == "seal": seal_warning = true


func _run() -> void:
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280,720)
	game = Front.instantiate()
	root.add_child(game)
	game.set_process(false)
	game.set_process_input(false)
	game.muted = DisplayServer.get_name() == "headless"
	var passed := true
	for id in ["wind_hunter","ninja_mage"]:
		game._reset(id)
		var b = game.sim
		seal_warning = false
		b.cue.connect(_observe)
		var ranger: bool = id == "wind_hunter"
		var accessory := BAND if ranger else PENDANT
		var released := [false,false,false,false]
		var stunned := false
		for frame in range(-FPS,640):
			if game.overlay == "pause": game._toggle("pause")
			if frame == -6: await _shop(accessory)
			if frame == 0:
				b.start()
				b.learn(0)
				b.issue(Vector2(548,410) if ranger else Vector2(535,406))
			if frame > 0 and b.hero.hp > 0 and b.hero.cast_slot < 0:
				if b.can_learn(b.hero,1): b.learn(1)
				if ranger: _ranger(b,frame)
				else: _mage(b,frame)
			game._process(1.0/FPS)
			for slot in 4:
				if b.cooldowns[slot] > 0: released[slot] = true
			if seal_warning and b.visible_to(0,b.rival) and b.rival.stun > 0: stunned = true
			await process_frame
		var ok: bool = released[0] and released[1] and b.hero.last_hits > 0 and b.hero.level >= 2
		ok = ok and b.inventory.has(accessory) and b.inventory.has(BLADE) and b.hero.ranks[1] > 0
		if ranger: ok = ok and released[2] and game.classic
		else: ok = ok and stunned
		passed = passed and ok
		print("Opening %s: %s, casts %s, level %d, last hits %d, items %s, stunned %s" % [
			id,ok,released,b.hero.level,b.hero.last_hits,b.inventory,stunned])
	for voice in game.voices: voice.stop()
	game.queue_free()
	for i in 5: await process_frame
	print("Duel preview: ",passed)
	quit(0 if passed else 1)


func _shop(item: int) -> void:
	# Buy the ring and primary stat separately, then pay the remaining scroll price.
	var parts: Array = game.sim.Shop.ITEMS[item].parts
	game._action("shop")
	game._action("category",1)
	game._action("inspect_item",item)
	for frame in range(78):
		if frame == 15: game._action("buy",parts[0])
		if frame == 31: game._action("buy",parts[1])
		if frame == 46: game._action("buy_selected",item)
		if frame == 60:
			game._action("category",0)
			game._action("buy",BLADE)
		game._process(1.0/FPS)
		await process_frame
	game._action("shop")


func _ranger(b, frame: int) -> void:
	# Switch to the classic layout, then close in and release three facing bursts.
	match frame:
		18: game._action("layout")
		100: game._key(KEY_C)
		125: b.issue(Vector2(588,410))
		170: game._key(KEY_X)
		221: game._key(KEY_Z)
		255: b.issue(Vector2(576,445))
		464:
			for u in b.units:
				if u.kind == "ranged" and u.team == 1 and u.hp > 0 and b.visible_to(0,u):
					b.issue(b.center(u))
					break
		590: b.issue(Vector2(391,435))


func _mage(b, frame: int) -> void:
	# Aim both waves through the melee line. Use the seal as soon as the next
	# point is earned, letting the ordinary cast command handle the approach.
	if frame in [155,428]: b.cast(0,Vector2(740,382))
	if b.visible_to(0,b.rival) and b.can_cast(b.hero,1): b.cast(1,b.center(b.rival))
