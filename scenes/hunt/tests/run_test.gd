extends SceneTree
## Exercise the live scene with the same input pipeline as the Windows release.
## -- --preview also writes representative frames to a dedicated QA folder.
const Main = preload("res://scenes/hunt/main.tscn")
const Forge = preload("res://scenes/hunt/forge_panel.gd")
const Loot = preload("res://scenes/hunt/items.gd")
const Book = preload("res://scenes/hunt/skill_book.gd")
const OUT := "res://build/EmberHunt-v4-QA"
var game
var failures := 0
var checks := 0
var preview := false


func _initialize() -> void:
	call_deferred("_test")


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _key(code: Key, ctrl := false) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = code
	event.ctrl_pressed = ctrl
	game._input(event)


func _click(point: Vector2, down := true, right := false) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.button_index = MOUSE_BUTTON_RIGHT if right else MOUSE_BUTTON_LEFT
	event.pressed = down
	game._input(event)


func _drag(a: Vector2, b: Vector2) -> void:
	_click(a)
	var motion := InputEventMouseMotion.new()
	motion.position = b
	game._input(motion)
	_click(b, false)


func _snap(label: String, cursor := Vector2(704,342)) -> void:
	game.cursor = cursor
	game.hud.queue_redraw()
	await process_frame
	await process_frame
	if preview:
		await RenderingServer.frame_post_draw
		var picture := root.get_texture().get_image()
		_check(picture.save_png(OUT.path_join(label+".png")) == OK, label)


func _settle_levels() -> void:
	var left := 50
	while game.screen in ["draft","equip_pick"] and left>0:
		left-=1
		if game.screen=="draft":
			_key(KEY_1)
		else:
			var id: int = game.loadout.fresh_skill
			var free := -1
			for slot in 6:
				if game.loadout.fits_slot(id,slot) and game.loadout.slots[slot]<0:
					free = slot
					break
			_key(game.SLOT_KEYS[free] if free>=0 else KEY_ESCAPE)
	_check(left>0,"level queue drains")


func _catalogue() -> bool:
	var indices := {}
	var names := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 88
	var run = game.Loadout.new()
	var rewards := {}
	for grade in 4:
		for i in 48:
			var draft := Loot.choices(grade,rng)
			_check(draft.size()==3 and draft[0]!=draft[1] and draft[1]!=draft[2] and draft[0]!=draft[2], "three different items")
			for id in draft:
				_check(Loot.tier(id)<=grade, "reward quality exceeds chest level")
				rewards[id] = true
				var icon := Loot.icon(id) as AtlasTexture
				indices[[icon.atlas,icon.region]] = id
				names[Loot.title(id)] = id
	_check(indices.size()==rewards.size() and names.size()==rewards.size(), "no duplicate reward images or names")
	for id in Loot.IDS:
		if id in Loot.REFERENCE:
			_check(not run.claim(id),"record only " + Loot.title(id))
			continue
		_check(run.claim(id,2) and run.gear[2] == id and not Loot.desc(id).is_empty(),"wear " + Loot.title(id))
	var old: int = run.bag.size()
	_check(not run.claim(0) and not run.claim(18,6) and run.bag.size()==old, "invalid gear ignored")
	return true


func _test() -> void:
	preview = "--preview" in OS.get_cmdline_user_args()
	if preview:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
		root.mode = Window.MODE_WINDOWED
		root.size = Vector2i(1280,720)
	game = Main.instantiate()
	game.persist = false
	game.muted = true
	root.add_child(game)
	game.set_process(false)
	game.set_process_input(false)
	game.new_run(18)
	game._draft.seed = 17
	_check(_catalogue(), "catalogue ran")
	await _snap("ready")
	_key(KEY_H)
	_check(game.loadout.melee and game.battle.hero.name=="铁誓卫士", "select warden")
	_key(KEY_H)
	_check(game.loadout.ranger and game.battle.hero.name=="赤羽游侠","select agile archer")
	await _snap("ranger")
	_key(KEY_T)
	_check(game.quick_cast, "quick cast preference")
	_key(KEY_SPACE)
	var arrow_target: Dictionary = game.battle.squads[0].members[0]
	game.cursor = arrow_target.pos+game.field.position+Vector2.UP*24
	_key(KEY_A)
	_check(game.battle.chasing and game.battle.target_id==arrow_target.id,"A near target")
	_key(KEY_Q)
	_check(game.aim_slot==-1 and game.battle.approach.get("slot",-1)==0,"quick cast turns toward cursor without click")
	for i in 5: game._process(0.08)
	_check(game.battle.hero.cd[0]>0.0,"ranger arrow launched")
	await _snap("pierce")
	game.new_run(18)
	_check(game.loadout.ranger and game.quick_cast,"restart keeps hero and cast mode")
	_key(KEY_T)
	await _snap("choose")
	_click(Vector2(88,165))
	_check(game.battle.hero.name=="烬林术士" and not game.quick_cast,"mouse selects mage")
	game._draft.seed = 17
	_key(KEY_C)
	_check(game.gear.forge.active and game.gear.visible,"direct shop hotkey")
	await _snap("forge")
	game.gear.forge._choose(79)
	_click(Forge.WORN.get_center())
	_click(Forge.WORN.get_center(),false)
	_click(Forge.BUY.get_center())
	_click(Forge.BUY.get_center(),false)
	_check(not game.gear.forge._pending.is_empty(),"confirm before consuming opening boots")
	await _snap("confirmation")
	_key(KEY_ESCAPE)
	_key(KEY_B)
	if game.gear.visible: _key(KEY_B)
	_key(KEY_SPACE)
	await _snap("field")
	var b = game.battle
	var l = game.loadout
	_check(b.phase=="fight" and l.ranks[0]==1, "start")
	var guard: Dictionary = b.squads[1].members[1]
	var cursor: Vector2 = guard.pos+game.field.position+Vector2.UP*24
	game.field.hover_id = b.pick(cursor-game.field.position)
	_check(game.field.hover_id==guard.id,"inspect a higher-level guard")
	game.field.queue_redraw()
	await _snap("threat",cursor)
	game.field.hover_id = -1
	_drag(Vector2(933,650),Vector2(987,650))
	_check(l.gear[2]==18 and l.gear[3]==36 and not game.gear.visible, "direct HUD swap")
	_drag(Vector2(933,650),game.gear._bag_rect(0).get_center())
	_check(game.gear.visible and l.gear[2]==48 and l.bag[0].item==18, "HUD to occupied bag")
	_key(KEY_B)
	_check(not game.gear.visible, "close bag")
	await _snap("swapped")
	var first: Dictionary = b.squads[0]
	var captain: Dictionary = first.members[0]
	var point: Vector2 = captain.pos+game.field.position+Vector2.UP*24
	_click(point,true,true)
	_check(b.chasing and b.target_id == captain.id, "attack translated coordinates")
	for i in 8: game._process(0.1)
	_check(game.field.position != game.VIEW.get_center()-b.SPAWN, "camera follows")
	_key(KEY_Q)
	game._process(0.01)
	await _snap("aim")
	_click(captain.pos+game.field.position)
	_check(b.hero.cast=="q" or b.approach.get("slot",-1)==0, "world-space Q accepted")
	for tick in 18:
		if b.hero.cast=="q": break
		game._process(b.DT)
	_check(b.hero.cast=="q" and b.hero.aim.is_equal_approx(captain.pos), "cast in world coordinates")
	for i in 9: game._process(0.1)
	await _snap("combat")
	for i in 100:
		if not b.chests.is_empty(): break
		game._process(0.1)
	_check(b.chests.size()==1 and b.chests[0].squad_id==first.id, "first captain drops loot in real combat")
	if game.screen == "draft":
		await _snap("draft",Vector2(640,326))
		_key(KEY_2)
		_check(game.screen == "equip_pick","first level grants new skill")
		await _snap("equip")
	_settle_levels()
	await _snap("drop")
	_click(b.chests[0].pos+game.field.position+Vector2.UP*14)
	for i in 40:
		if game.gear.visible: break
		game._process(0.1)
		_settle_levels()
	_check(game.gear.visible and b.chests.is_empty(), "approach then open")
	var frozen: float = b.clock
	var hp: float = b.hero.hp
	var shots: Array = b.bolts.duplicate(true)
	var cooldowns: Array = b.hero.cd.duplicate()
	for i in 100: game._process(0.1)
	_check(b.clock == frozen and hp==b.hero.hp and b.bolts==shots and b.hero.cd==cooldowns, "freeze every simulation system")
	await _snap("chest")
	_drag(game.gear._card(1).get_center(),game.gear._gear_rect(2).get_center())
	_check(not game.gear.visible and l.bag.size()==2 and l.bag.back().item==48,"claim and return displaced item")
	_key(KEY_B)
	await _snap("bag")
	_key(KEY_ESCAPE)
	game._process(0.1)
	_check(b.clock>frozen,"resume combat")
	var gained: int = l.gain_xp(500)
	game._process(0)
	_check(gained>0 and game.screen=="draft" and l.pending_levels.size()==gained,"each level generates a draft")
	await _snap("choices",Vector2(620,500))
	_settle_levels()
	_key(KEY_K)
	_check(game.screen=="library" and l.known.size()>=2,"open skill library")
	await _snap("library")
	_key(KEY_ESCAPE)
	_key(KEY_ESCAPE)
	frozen = b.clock
	game._process(0.1)
	_check(game.screen=="pause" and frozen==b.clock, "manual pause")
	await _snap("pause")
	_key(KEY_ESCAPE)
	var map: Rect2 = game.field.map_rect
	_click(map.position+Vector2(4,4))
	_check(b.moving and b.destination.x < 100,"map order")
	b.hero.pos = b._outside(b.WORLD_SIZE*Vector2.RIGHT,b.hero.pos)
	game._process(0)
	_check(game.field.map_rect.position.x < 100,"corner avoidance")
	b.chests.append({"id":888,"pos":b.hero.pos,"level":5,"tier":3,"boss":true})
	_key(KEY_F)
	_check(game.gear.visible,"nearby chest hotkey")
	await _snap("rare")
	_key(KEY_1)
	_check(not game.gear.visible, "number key reward")
	b.hero.hp = 0
	game._process(0.1)
	_check(game.screen=="lost" and game.best==int(b.clock),"death summary")
	await _snap("lost")
	_key(KEY_SPACE)
	_check(game.battle.phase=="ready" and game.battle.kills==0 and game.loadout.level==1,"new run")
	game.new_run(23)
	_key(KEY_SPACE)
	b = game.battle
	b.step(180.0)
	var hunters: Dictionary = b.squads.back()
	var boss: Dictionary = b.enemy(hunters.captain_id)
	for i in 150:
		if b.hero.pos.distance_to(boss.pos)<185: break
		b.step(0.1)
	game._process(0.05)
	await _snap("hunt")
	_check(hunters.active and hunters.boss and b.boss_count==1, "timed pursuit")
	b._hit(boss,99999,true)
	game._process(0.05)
	_settle_levels()
	_click(boss.pos + game.field.position + Vector2.UP * 10)
	for i in 45:
		if game.gear.visible: break
		game._process(0.1)
		_settle_levels()
	_check(game.gear.visible and b.boss_count==1 and hunters.members.size()==3, "open with live pursuers")
	frozen = b.clock
	var position: Vector2 = hunters.members[0].pos
	game._process(0.15)
	_check(b.clock==frozen and position==hunters.members[0].pos, "pursuers freeze during draft")
	_key(KEY_2)
	game._process(0.1)
	_check(b.clock>frozen and hunters.active, "pursuers continue after draft")
	game.new_run(72)
	_key(KEY_SPACE)
	b = game.battle
	l = game.loadout
	for i in 6: l.claim([35,126,134,179,118,192][i],i)
	b.sync_stats()
	_key(KEY_1)
	_key(KEY_2)
	_key(KEY_Z)
	_key(KEY_X)
	_check(l.immune>0 and b.item_effects.summons.size()==2 and l.drum_buff>0 and not l._worn[2].toggle,"four self-use hotkeys")
	_key(KEY_V)
	game._process(0.1)
	_check(game.item_slot==4,"targeted item aim")
	await _snap("summons")
	_key(KEY_ESCAPE)
	_check(game.item_slot<0 and l.item_cd(4)==0,"cancel without cost")
	_key(KEY_N)
	_click(Vector2(796,319))
	_check(b.hero.pos.distance_to(b.SPAWN)>140 and l.item_cd(5)>0,"point-target item")
	_key(KEY_V)
	_click(b.enemies[0].pos+game.field.position+Vector2.UP*24)
	_check(game.item_slot<0 and l.item_cd(4)>0 and b.kills==1,"enemy-target item")
	game._process(0.1)
	await _snap("dagon")
	await _telegraphs()
	await _wilds()
	await _build_previews()
	game.queue_free()
	await process_frame
	print("Hunt scene: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _wilds() -> void:
	game.new_run(61)
	_key(KEY_SPACE)
	var b = game.battle
	var l = game.loadout
	l.gain_xp(l.Lane.EXPERIENCE.total_xp.back())
	game._process(0)
	_settle_levels()
	_check(l.level==25 and l.known.size()>=6,"ranked skills in full run")
	_key(KEY_K)
	game.selected_skill = l.known.keys().back()
	await _snap("library-full")
	_key(KEY_K)
	_key(KEY_F)
	_check(not game.gear.visible,"F without a chest does not open a shop")
	_key(KEY_C)
	_check(game.gear.visible and game.gear.forge.active and game.gear.forge.listing == Loot.IDS,"C opens the complete catalogue on the field")
	await _snap("shop-list")
	_key(KEY_ESCAPE)
	if game.gear.visible: _key(KEY_B)
	game.new_run(61)
	_key(KEY_SPACE)
	b = game.battle
	l = game.loadout
	l.gain_xp(l.Lane.EXPERIENCE.total_xp[7])
	game._process(0)
	_settle_levels()
	var ev: Dictionary = b.exploration.events[1]
	b.clock = 165.0
	b.hero.pos = ev.pos+Vector2.RIGHT*280
	b.exploration.update(b)
	game._process(0)
	await _snap("challenge-found",game.hud._map_pos(ev.pos))
	b.hero.pos = ev.pos+Vector2.RIGHT*150
	b.exploration.update(b)
	game._process(0)
	await _snap("challenge")
	b.clock = 180.0
	b._schedule()
	b.exploration.update(b)
	game._process(0)
	await _snap("challenge-hunt",game.field.map_rect.position+Vector2(10,10))
	# Bring the second scheduled formation into sight, leaving the first in fog.
	b.clock = 360.0
	b.exploration.update(b)
	b._schedule()
	var squad: Dictionary = b.squads.back()
	var offset: Vector2 = b.hero.pos+Vector2(206,35)-squad.pos
	for unit in squad.members: unit.pos += offset
	squad.pos = squad.members[0].pos
	game._process(0)
	await _snap("hunt-full")
	b.deal(squad.members[0],99999,"pure")
	b._sweep()
	game._process(0)
	_settle_levels()
	await _snap("hunt-escort")
	for unit in squad.members: unit.pos += Vector2.LEFT*900
	squad.pos = squad.members[0].pos
	game._process(0)
	await _snap("hunt-fog")


func _build_previews() -> void:
	# Pin the offers to show two reproducible, legal equipment combinations.
	# Choose, equip, cancel and store through the same UI used in real play.
	game.new_run(53)
	game._act("hero",2)
	_key(KEY_SPACE)
	var l = game.loadout
	l.claim(55,0)
	l.claim(142,1)
	game.battle.sync_stats()
	l.gain_xp(l.Lane.EXPERIENCE.total_xp[4])
	l.choices.assign([Book.VOLLEY,Book.SIPHON,Book.BREACH])
	game._process(0)
	_key(KEY_1)
	_key(KEY_1)
	l.choices.assign([Book.SIPHON,Book.ARROW,Book.BREACH])
	_key(KEY_1)
	_key(KEY_2)
	l.choices.assign([Book.BREACH,Book.ARROW,Book.SPLASH])
	_key(KEY_1)
	_key(KEY_W)
	l.choices.assign([Book.SPLASH,Book.SIPHON,Book.HUSH])
	_check(game.screen=="draft" and l.slots[1]==Book.BREACH and l.slots[5]==Book.SIPHON,
		"two synergies equipped for comparison")
	await _snap("draft-links",Vector2(312,600))
	_click(Vector2(312,600))
	_check(game.reroll_pending==0,"selected card opens redraw confirmation")
	await _snap("reroll-confirm",Vector2(501,410))
	_key(KEY_ESCAPE)
	_key(KEY_1)
	_check(game.screen=="equip_pick" and l.fresh_skill==Book.SPLASH,"show passive replacement before committing")
	await _snap("equip-compare",Vector2(721,382))
	_key(KEY_ESCAPE)
	_key(KEY_K)
	game._skill_action("select_skill",Book.SPLASH)
	var socket := Vector2(1066,598)
	await _snap("library-compare",socket)
	_check(game.hud.action_at(socket)==["put_skill",5] and game.hud._swap_hint(Book.SPLASH,5).contains("20% → 15%"),
		"library preview compares the equipped mask and the passive being replaced")
	_key(KEY_K)


func _telegraphs() -> void:
	game.new_run(61)
	game._act("hero",2)
	game._act("go")
	var b = game.battle
	b._create_squad(b.SPAWN+Vector2(-110,0),11,true)
	b.clock = 190.0
	b.next_boss_at = 360.0
	var group: Dictionary = b.squads.back()
	var positions := [Vector2(-110,0),Vector2(-145,90),Vector2(-209,18),Vector2(-73,135),Vector2(-214,-46),Vector2(231,64)]
	for i in group.members.size():
		group.members[i].pos = b.SPAWN + positions[i]
	group.members[0].hp *= 0.44
	for role in ["guard","sniper","caster","healer","boss"]:
		var mob: Dictionary
		for unit in group.members:
			if unit.kind == role:
				mob = unit
				break
		group.spell_at = 0.0
		_check(b._begin_threat(mob),"show "+role+" warning")
		mob.cast_left = minf(mob.cast_time*0.5,0.60)
		game.field.advance(0.01)
		game.field.hover_id = mob.id
		await _snap("warn-"+role,mob.pos+game.field.position)
		b._cancel(mob)
	game.field.hover_id = -1
	b.loadout.stats.crit_chance = 1.0
	b.loadout.stats.crit = 2.0
	b._hit(group.members[0],132,false)
	game.field.advance(0.04)
	await _snap("critical")
