extends SceneTree
const Scene := preload("res://scenes/hunt/classic.tscn")
const A = preload("res://scenes/hunt/classic/arsenal.gd")
const Book = A.Book
var game
var folder := ""
var checks := 0
var errors := 0


func _initialize() -> void:
	call_deferred("_run")


func _setup() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="): folder = arg.trim_prefix("--capture=")
	if folder!="":
		root.mode = Window.MODE_WINDOWED
		root.size = Vector2i(1280,720)
		DirAccess.make_dir_recursive_absolute(folder)
	game = Scene.instantiate()
	game.persist = false
	root.add_child(game)
	game.muted = true
	game.set_process(false)
	game.cursor = Vector2.ZERO


func _check(valid: bool, label: String) -> void:
	checks += 1
	if not valid:
		errors += 1
		push_error(label)


func _key(code: Key, pressed := true, shift := false) -> void:
	var k := InputEventKey.new()
	k.keycode = code
	k.pressed = pressed
	k.shift_pressed = shift
	game._input(k)


func _click(pos: Vector2, right := false) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT if right else MOUSE_BUTTON_LEFT
	event.position = pos
	event.pressed = true
	game._input(event)
	event.pressed = false
	game._input(event)


func _frame(label := "", cursor := Vector2(544,494)) -> void:
	game.cursor = cursor
	game.field.hover_id = game.battle.pick(cursor-game.field.position)
	game.hud.queue_redraw()
	game.field.advance(0)
	await process_frame
	await process_frame
	if not folder.is_empty() and not label.is_empty():
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		_check(image.save_png(folder.path_join(label+".png"))==OK,label)


func _advance(ticks: int) -> void:
	for i in ticks: game._process(game.STEP)


func _run() -> void:
	_setup()
	await _frame("heroes")
	_check(game.battle.phase=="ready" and game.loadout.hero_id==A.SHADOW,"new mode entry")
	_check(game.hud.action_at(Vector2(367,460))[0]=="mode","back to v4")
	for seed_value in [55,104]:
		_key(KEY_F3)
		_check(game.run_seed==seed_value and not game.loadout.preview_draft,"replay options")
	_key(KEY_F3)
	_check(game.run_seed>=1000 and not game.loadout.preview_draft,"random option")
	_key(KEY_F3)
	_check(game.run_seed==683 and game.loadout.preview_draft,"return to trial")
	await _frame()
	_click(Vector2(310,190))
	_check(game.loadout.hero_id==A.FIRE,"click Lina")
	_key(KEY_SPACE)
	_key(KEY_SPACE,false)
	_key(KEY_B)
	await _frame("bag")
	_key(KEY_B)
	_key(KEY_C)
	await _frame()
	_key(KEY_ESCAPE)
	if game.gear.visible: _key(KEY_ESCAPE)
	_check(not game.gear.visible,"inventory and forge")
	_key(KEY_F1)
	_advance(40)
	_check(game.screen=="pause" and game.battle.clock==0,"clock stops")
	await _frame("pause")
	_key(KEY_ESCAPE)
	var lina = game.battle
	var foe: Dictionary = lina.squads[0].members[0]
	_key(KEY_Q)
	_click(foe.pos+game.field.position)
	_advance(25)
	_check(not lina.approach.is_empty(),"Q walks to 800 range")
	_advance(27)
	_check(lina.hero.cast=="q","fire windup on Q")
	_key(KEY_S)
	_advance(8)
	_check(lina.hero.cast=="" and lina.hero.mp==lina.hero.max_mp,"S cancels before release")
	_key(KEY_Q)
	_click(foe.pos+game.field.position)
	_advance(45)
	_check(lina.magic.effects.size()==1,"moving wave")
	await _frame("dragon")
	_key(KEY_F10)
	_check(game.hero_index==0 and game.battle.clock==0 and game.battle.magic.effects.is_empty(),"swap and reset")
	_key(KEY_SPACE)
	_advance(3)
	_check(game.battle.preview,"preview key down")
	await _frame("facing")
	_key(KEY_SPACE,false)
	_key(KEY_E)
	_advance(49)
	_check(game.battle.hero.cd[2]>9 and not game.battle.preview,"instant facing, no click")
	await _frame("raze")
	await _roster()
	for index in [2,3,4,1,0]: await _cross_build(index)
	await _drills()
	await _wild()
	_frame_rates()
	game.queue_free()
	await process_frame
	print("6.83d live input: %d checks, %d failures" % [checks,errors])
	quit(1 if errors else 0)


func _roster() -> void:
	game.new_run(683)
	await _frame()
	for i in A.Profiles.WOODS.size():
		var pick := Vector2(95+126*i,270)
		var key: String = A.Profiles.WOODS[i]
		var data: Dictionary = A.Profiles.ALL[key]
		_click(pick)
		_check(game.loadout.hero_id==key and game.battle.hero.name==data.name,"click "+key)
		_check(game.loadout.slots[0]==data.opening[0] and game.loadout.known.size()==1,"fresh opening")
		await _frame("pick-"+key)
	_key(KEY_RIGHT)
	_check(game.hero_index==0,"right wraps to first")
	_key(KEY_LEFT)
	_check(game.hero_index==4,"left wraps to last")
	for i in range(2,5):
		game.hero_index=i
		game.new_run(683)
		_key(KEY_F8)
		var b = game.battle
		_check(b.training==2 and b.loadout.slots[0]==b.loadout.profile.opening[0],"practice keeps starter")
		_check(b.loadout.slots[1]==Book.SEAL and b.loadout.level==10,"second drill setup")
		_advance(116)
		_key(KEY_Q)
		_click(game.VIEW.get_center()+Vector2(95,-98))
		_advance(10)
		await _frame("drill-"+b.loadout.hero_id)
		_advance(36)
		_check(b.hero.cd[0]>0 and b.boss_count==1,"cast with pursuit in progress")


func _cross_build(index: int) -> void:
	game.hero_index = index
	game.new_run()
	_key(KEY_ENTER)
	var b = game.battle
	var run = b.loadout
	var gold: int = run.gold
	var first: Array = b.squads[0].members.duplicate()
	for u in first: b.deal(u,10000)
	_advance(2)
	_check(run.level==2 and run.xp==230 and run.gold-gold==56 and b.chests.size()==1,"shield pack rewards")
	_check(game.screen=="draft" and run.choices.size()==3,"draft before chest")
	var now: float = b.clock
	_advance(45)
	_check(b.clock==now,"draft time frozen")
	var desired: int = run.profile.trial
	var option: int = run.choices.find(desired)
	_check(option>=0,"guaranteed demo")
	if option<0: return
	if index==1:
		await _frame("draft")
		_key(KEY_1+option,true,true)
		_check(game.reroll_pending==option,"reroll confirm")
		_key(KEY_ESCAPE)
	_key(KEY_1+option)
	_check(game.screen=="equip_pick","immediate install")
	if desired==A.RAZE:
		_key(KEY_RIGHT)
		_check(game.selected_skill==A.MIDDLE,"choose middle")
		if index==1: await _frame("distances")
	elif index==0:
		await _frame("swap")
	_key(KEY_W)
	_check(game.screen=="" and run.slots[1]==(A.MIDDLE if desired==A.RAZE else Book.SEAL),"cross class W")
	b.hero.pos = b.chests[0].pos
	_key(KEY_F)
	_advance(12)
	_check(game.gear.visible and b.clock==now,"open freezes")
	if index==0: await _frame("chest")
	_key(KEY_1)
	_check(not game.gear.visible,"receive equipment")
	b.stop()
	_advance(365)
	if index==0:
		_key(KEY_K)
		await _frame("library")
		_click(Vector2(326,198))
		_check(game.selected_skill==A.MIDDLE,"click detached middle")
		_key(KEY_R)
		_check(run.slots.slice(0,4)==[A.RAZE,Book.SEAL,A.FAR,A.MIDDLE],"remount R")
		_key(KEY_K)
	elif desired==Book.SEAL:
		_key(KEY_W)
		_click(b.hero.pos+game.field.position+Vector2.RIGHT*50)
		_advance(40)
		_check(b.hero.cd[1]>0 and not b.effects.is_empty(),"guard borrows ground stun")
	else:
		var old: Vector2 = b.hero.dir
		game.cursor = game.VIEW.get_center()-old*214
		_key(KEY_W)
		_advance(41)
		_check(b.hero.dir.is_equal_approx(old) and b.hero.cd[1]>9,"cursor independent")


func _drills() -> void:
	for i in [1,2]:
		_key(KEY_F7 if i==1 else KEY_F8)
		var b = game.battle
		_check(b.training==i and b.loadout.level==4+i*3 and b.boss_count==0,"drill preset")
		_advance(119)
		_check(b.boss_count==0,"wait to spawn")
		_advance(1)
		_check(b.boss_count==1 and b.waves[0].level==2+i*3,"correct arrival")
		var captain: Dictionary = b.squads.back().members[0]
		var name_text: String = captain.name
		for j in 500:
			if captain.cast!="": break
			_advance(1)
		_check(captain.cast!="","enemy opens "+name_text)
		_advance(9)
		await _frame("shadow-hunt" if i==1 else "fire-hunt",captain.pos+game.field.position)
		_key(KEY_1)
		_advance(78)
		_check(b.hero.immune>0,"practice BKB")
		_key(KEY_F9)
		_check(game.battle.training==i and game.battle.clock==180*i-2 and game.battle.waves.is_empty(),"practice replay")
		var best: int = game.best
		game.battle.hero.hp=0
		_advance(80)
		_check(game.best==best and game.screen=="lost","practice cannot overwrite record")
		_key(KEY_ENTER)
		_check(game.battle.phase=="ready" and game.battle.training==0,"back to ready")


func _wild() -> void:
	_key(KEY_ENTER)
	var b = game.battle
	var point: Vector2 = b.camp_home
	_click(point+game.field.position,true)
	for j in 450:
		_advance(1)
		if b.camp.members[0].stomp_left>0: break
	_check(b.camp.active and b.camp.members[0].stomp_left>0,"walk to the centaurs")
	_advance(12)
	await _frame("centaurs",b.camp.members[0].pos+game.field.position)
	_advance(20)
	_check(b.stomps==1 and b.hero.stun>0,"stomp landed")


func _frame_rates() -> void:
	for hero_index in A.Profiles.HUNT.size():
		var reference := []
		for fps in [30,60,120]:
			game.hero_index = hero_index
			game.new_run()
			_key(KEY_SPACE)
			var b = game.battle
			var u: Dictionary = b.squads[0].members[0]
			_click(u.pos+game.field.position,true)
			var track := []
			for frame in fps*9:
				if frame==fps:
					_key(KEY_E if hero_index==0 else KEY_Q)
					if hero_index!=0: _click(u.pos+game.field.position)
				if frame==fps*3: _click(game.VIEW.get_center()+Vector2(-85,-120),true)
				if frame==fps*5: _click(u.pos+game.field.position,true)
				game._process(1.0/fps)
				if (frame+1)%(fps/10)==0:
					track.append([b.clock,b.hero.pos,b.hero.hp,b.hero.mp,b.shots,b.hits,b.hero.cd.duplicate(),u.hp,b.kills,b.hero.cast,b.bolts.size()])
			if fps==30: reference = track
			else: _check(reference==track,"same simulation at %d fps" % fps)
