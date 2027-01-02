extends "res://scenes/rpg/tests/survival_ui_test.gd"
## The real default scene including portraits, keyboard, paused commands,
## restricted target types and the player's six-slot library.
const R = preload("res://scenes/rpg/survival/rogue_book.gd")


func _initialize() -> void:
	await process_frame
	game = Scene.instantiate()
	game.seed_override = 683
	game.record_path = ""
	root.add_child(game)
	game.set_process(false)
	game.set_process_input(false)
	for test in [_default_start,_allied_orders,_dual_target,_dual_target_zoom,_full_hand,_creatures]:
		_check(test.call()==true,test.get_method()+" completed")
	game.queue_free()
	await process_frame
	print("Survival rogue UI: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _default_start() -> bool:
	var b = game.battle
	_check(game.panel=="start" and b.rogue and b.roster==[5,6,7],"default roster")
	_check(b.party.map(func(h):return h.build.slots[0])==R.STARTERS,"three starters")
	game.gear.view_member(1)
	_check(game.gear.recipient=="火枪" and b.Loot.label(b.party[1])=="F2 火枪","recognisable recipient")
	_check(game.hud.destination(b).trail_index==1,"route starts with first camp")
	var ground = game.field._grove._ground
	for count in range(1,7):
		_key(KEY_1+count-1)
		b = game.battle
		_check(b.party.size()==count and game.selected==range(count),"size %d" % count)
		_check(b.seed_used==683 and game.field._grove._ground==ground,"fixed world")
	_click(game.hud._role_button(5))
	_key(KEY_F3)
	_check(game.battle.roster==[5,6,5,5,6,5],"repeated heroes by key and portrait")
	_key(KEY_F8)
	_check(game.battle.roster==b.EXPEDITION and not game.battle.rogue,"legacy mixed")
	_click(game.hud.PRESET)
	_check(game.battle.roster==b.WOODLAND and not game.battle.rogue,"legacy woodland")
	_key(KEY_F8)
	_check(game.battle.roster==b.ROGUE and game.battle.rogue,"return to roguelike")
	game.gear.view_member(4)
	_check(game.gear.recipient=="F5 火枪","disambiguate repeated snipers")
	return true


func _equip(h: Dictionary, skills: Array) -> void:
	for i in skills.size():
		h.build.known[skills[i]] = 1
		h.build.slots[i+1] = skills[i]
	h.build.sync_skills()
	game.battle.actors[h.party_index].skill_changed()


func _allied_orders() -> bool:
	game.start_run("survival",3)
	_key(KEY_ENTER)
	_key(KEY_F3)
	var b = game.battle
	var h: Dictionary = b.party[2]
	_equip(h,[R.GRAVE,R.SHELL,R.BLOODLUST])
	var start: float = h.mp
	_key(KEY_SPACE)
	_key(KEY_W)
	_click(game.hud._member(1,3))
	var plan: Array = game._queue.plans_for(2)
	_check(game.tactical_pause and game.selected==[2] and h.mp==start and game.aim_slot==-1,"one frozen order")
	_check(plan.size()==1 and plan[0].target==b.party[1].id and plan[0].action=="skill_1","negative ally ID kept")
	_key(KEY_SPACE)
	for t in 9: game._process(0.1)
	_check(h.mp<start and b.party[1].get("boons",{}).has(R.GRAVE),"queued grave delivered")
	_key(KEY_E)
	_click(game.world_to_screen(b.squads.front().members.front().pos) + Vector2.UP * 23)
	_check(game.aim_slot==2 and h.cast=="","friendly spell refuses a foe")
	var shoulder: Vector2 = game.world_to_screen(b.party[0].pos) + Vector2.UP * 22
	_check(game.spell_target(game.screen_to_world(shoulder))==0,"front hero is a real ID")
	_click(shoulder)
	for t in 9: game._process(0.1)
	_check(b.rogue_magic.events.any(func(e):return e.id==R.SHELL and e.target==0),"field click shell on axe")
	_key(KEY_R)
	_key(KEY_R)
	for t in 9: game._process(0.1)
	_check(h.get("boons",{}).has(R.BLOODLUST) and game.aim_slot<0,"double tap self-cast")
	return true


func _dual_target() -> bool:
	game.start_run("survival",3)
	_key(KEY_ENTER)
	_key(KEY_F2)
	var b = game.battle
	var h: Dictionary = b.hero
	_equip(h,[R.WORD])
	var u: Dictionary = b.squads.front().members.front()
	u.pos = b.party[0].pos+Vector2.RIGHT*28
	_key(KEY_W)
	var ally: Vector2 = b.party[0].pos+Vector2.UP*12
	var enemy: Vector2 = u.pos+Vector2.UP*14
	_check(game.spell_target(ally)==0 and game.spell_target(enemy)==u.id,"overlap nearest centre")
	_click(game.world_to_screen(enemy))
	for t in 7: game._process(0.1)
	_check(b.rogue_magic.events.any(func(e):return e.id==R.WORD and e.target==u.id),"word on enemy")
	game.start_run("survival",3)
	_key(KEY_ENTER)
	b = game.battle
	_equip(b.hero,[R.WORD])
	_key(KEY_W)
	_click(game.hud._member(2,3))
	for t in 7: game._process(0.1)
	_check(b.rogue_magic.events.any(func(e):return e.id==R.WORD and e.target==b.party[2].id),"word on ally")
	return true


func _dual_target_zoom() -> bool:
	# An adjacent foe must never steal a dual-use spell aimed at a hero's
	# 22-screen-pixel hit centre, at any supported camera zoom.
	for z in [1.0,game.ROGUE_ZOOM,2.0]:
		game.start_run("survival",3)
		_key(KEY_ENTER)
		_key(KEY_F3)
		var b = game.battle
		_equip(b.hero,[R.WORD])
		var h: Dictionary = b.party[0]
		var u: Dictionary = b.squads[4].members[0]
		u.pos = h.pos+Vector2(0,17)
		b.exploration.update(b)
		game.rogue_zoom = z
		game._pan(game.VIEW.get_center()-h.pos*z)
		var at: Vector2 = game.world_to_screen(h.pos)+Vector2.UP*22
		game.cursor = at
		_key(KEY_W)
		_check(game.spell_target(game.screen_to_world(at))==h.id,"ally wins overlap at zoom %.3f" % z)
		_click(at)
		for t in 9: game._process(0.1)
		_check(b.rogue_magic.events.any(func(e):return e.id==R.WORD and e.target==h.id),"word actually hits ally at zoom %.3f" % z)
	return true


func _full_hand() -> bool:
	game.start_run("survival",6)
	_key(KEY_ENTER)
	var b = game.battle
	var h: Dictionary = b.party.back()
	_equip(h,[R.ARC,R.WORD,R.VACUUM])
	b.growth.pending.assign([6])
	b.growth.deal(b.party)
	game._check_events()
	var hand: Array = b.growth.choices.duplicate()
	_check(game.panel=="draft" and hand.map(R.school)==[6,7,8],"three ultimate roles")
	_click(game.hud._card(1))
	_click(game.hud._recipient(5))
	_check(game.learner==5 and game.chosen==hand[1],"sixth member, full active bar")
	_key(KEY_ESCAPE)
	_click(Vector2(555,222),true)
	_check(game.chosen==-1 and game.learner==-1 and b.growth.choices==hand,"cancel twice, same cards")
	_key(KEY_2)
	_key(KEY_6)
	_click(game.hud._replace(1,4))
	_check(game.panel.is_empty() and b.growth.picks==1 and h.build.slots[1]==hand[1],"replace slot W")
	_key(KEY_K)
	_click(game.hud._reader(5))
	var library: Array = h.build.library_actions()
	_check(b.hero==h and R.ARC in library and hand[1] in library,"recipient retains old skill")
	_click(game.hud._book(library.find(R.ARC)))
	_key(KEY_W)
	_check(h.build.slots[1]==R.ARC and h.build.learned_rank(hand[1])==1,"re-equip from library")
	_key(KEY_K)
	return true


func _creatures() -> bool:
	var b = game.battle
	for code in b.Camps.HERO_SPELLS:
		for pose in ["","out","left","right","cast"]:
			_check(R.Costumes.sprite(code,pose)!=null,"guard art "+code+pose)
	for code in b.Camps.HINTS:
		if code in b.Camps.HERO_SPELLS or code in [b.Camps.COURSER,b.Camps.KHAN]: continue
		var title: String = b.Camps.Data.CREEPS[code].name
		if code in game.field.RogueArt.Guards.SIZES:
			for pose in ["","out","up"]:
				var tex: Texture2D = game.field.RogueArt.Guards.sprite(code,pose)
				_check(tex!=null and tex.get_size()==Vector2(40,40),"guard pose "+title+pose)
			continue
		_check(title in game.field.RogueArt.Creatures.TYPES,"no generic sprite "+title)
	return true
