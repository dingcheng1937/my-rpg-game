extends "res://scenes/rpg/tests/survival_preview.gd"
## Visual fixtures for the default departure. Start and first engagement
## use normal controls. Later frames position particular threats in sight.
const R = preload("res://scenes/rpg/survival/rogue_book.gd")


func _initialize() -> void:
	await process_frame
	game = Game.instantiate()
	game.record_path = ""
	game.seed_override = 683
	root.add_child(game)
	game.set_process(false)
	game.set_process_input(false)
	game.cursor = Vector2(745,460)
	var b = game.battle
	await _shot("rogue-start")
	# Match the released input tape through level 6, including the hand
	# drawn after each individual camp. Do not edit experience or the deck.
	var path: String = ProjectSettings.globalize_path("res://").path_join("tools/rpg/"+game.Replay.ROGUE_TAPE)
	if not FileAccess.file_exists(path): path = ProjectSettings.globalize_path("res://").path_join("../"+game.Replay.ROGUE_TAPE)
	var step := 0
	var injected := false
	for line in FileAccess.get_file_as_string(path).split("\n",false):
		if line.begins_with("#"): continue
		var tokens := line.split(" ",false)
		var end := int(tokens[0])
		if end>360: break
		while step<end:
			game._process(0.1)
			step += 1
			if step==24:
				game._render(0)
				await _shot("rogue-bonds")
			if step==205:
				game._render(0)
				await _shot("rogue-fourth")
		if game.panel=="draft" and end in [45,360]:
			await _shot("rogue-draft" if end==45 else "rogue-ultimate")
		for i in range(1,tokens.size()):
			game.set_process_input(true)
			if not game.Replay.feed(root,tokens[i]): failed = true
			game.set_process_input(false)
			game._render(0)
			if step==0 and i==1: await _shot("rogue-party")
			if step==0 and i==3:
				game.cursor = Vector2(930,246)
				game._render(0)
				await _shot("rogue-aim")
			if end in [45,112,360] and i==1:
				await _shot({45:"rogue-learner",112:"rogue-shell",360:"rogue-ult-learn"}[end])
			if end==360: injected = true
	if not injected or b.loadout.level!=6 or b.growth.picks!=5: failed = true
	for t in 15: game._process(0.1)
	_key(KEY_K)
	await _shot("rogue-library")
	_key(KEY_K)
	_key(KEY_F1)
	_key(KEY_HOME)
	game.cursor = Vector2(911,498)
	var at: Vector2 = b.hero.pos
	var guards := {"satyr_tormenter":Vector2(149,83),"Hjai":Vector2(112,-102),
		"centaur_khan":Vector2(-57,-12),"troll_priest":Vector2(241,-87),
		"black_dragon":Vector2(-185,86),"granite_golem":Vector2(-230,-37),
		"wildkin":Vector2(230,115),"kobold_leader":Vector2(-106,-139)}
	for u in b.enemies:
		if not guards.has(u.kind): continue
		u.pos = at+guards[u.kind]
		guards.erase(u.kind)
		u.victim = b.hero.id
		b._mob_step(u,0.0)
		if u.cast!="": b._mob_step(u,u.cast_left*0.48)
	b.exploration.update(b)
	game._render(0)
	await _shot("rogue-camps")
	game.start_run("survival",6)
	await _shot("rogue-six")
	_key(KEY_ENTER)
	b = game.battle
	for id in [R.WOLVES,R.OFFERING,R.WARD]:
		b.RogueMagic.Allies.summon(b.current(),id,1,b.hero.pos+Vector2(180 if id==R.OFFERING else 75,89),false)
	game._render(0)
	await _shot("rogue-summons")
	game.queue_free()
	await process_frame
	quit(1 if failed else 0)
