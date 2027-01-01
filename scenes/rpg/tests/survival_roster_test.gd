extends "res://scenes/rpg/tests/survival_ui_test.gd"
## Use real start controls and the same hit tests as the player, including the
## sixth slot. A change of team size must never reroll an accepted map seed.

func _initialize() -> void:
	await process_frame
	_spawn()
	_departure()
	for count in range(1,7): _opening_size(count)
	_last_slot()
	_strength()
	game.queue_free()
	await process_frame
	print("Survival roster: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _departure() -> void:
	game.seed_override = -1
	game.start_run("survival",3)
	var seed_used: int = game.battle.seed_used
	var ground = game.field._grove._ground
	_click(game.hud._size_button(0))
	_check(game.battle.party.size()==1 and game.battle.roster==[1],"solo vanguard")
	_click(game.hud._role_button(0))
	_check(game.battle.roster==[2],"portrait changes role")
	_key(KEY_F1)
	game.unlocked = true
	_key(KEY_TAB)
	_check(game.battle.party[0].build.known=={Book.SEAL:1},"solo caster alternate")
	_key(KEY_6)
	_check(game.battle.roster==[0,2,0,1,2,0],"slots persist while growing team")
	_key(KEY_TAB)
	for i in [0,2,5]:
		_check(game.battle.party[i].build.known=={Book.WAVE:1},"all mages toggle together")
	for title in ["影魔","火女","铁誓卫士"]:
		_key(KEY_F1)
		_check(game.battle.party.front().name==title,"cycle to "+title)
	_check(game.battle.roster==[1,2,0,1,2,0],"cycle through all roles")
	_check(ground==game.field._grove._ground,"changing roster reuses the rendered terrain")
	_key(KEY_F8)
	_check(game.battle.roster==[5,6,7,5,6,7],"new preset")
	_click(game.hud.PRESET)
	_check(game.battle.roster==[1,3,4,1,2,0],"one click mixed roster")
	ground = game.field._grove._ground
	_key(KEY_F8)
	_check(game.battle.roster==[1,2,0,1,2,0],"keyboard woodland preset")
	_check(game.seed_override==-1 and game.battle.seed_used==seed_used and game.battle.clock==0,"same preview map, zero elapsed")
	_check(ground==game.field._grove._ground,"changing roster reuses the rendered terrain")
	game.seed_override = 18
	game.start_run("survival",3)
	_check(ground!=game.field._grove._ground,"new run renders new terrain")


func _opening_size(count: int) -> void:
	game.start_run("survival",3)
	_click(game.hud._size_button(count-1))
	var b = game.battle
	_check(b.party.size()==count and b.actors.size()==count and game.selected==range(count),"ready %d" % count)
	_check(b.squads[0].members.size()==count and b.loadout.gold==625,"scaled guard count %d" % count)
	_key(KEY_ENTER)
	for u in b.squads.front().members.duplicate():
		if u.hp>0: game._issue("attack",u.pos,u.id)
		for t in 300:
			if u.hp<=0: break
			game._process(0.05)
	_check(b.kills==count and b._living().size()==count and b.cleared_squads==1,"normal clear %d" % count)
	_check(b.loadout.gold==681 and b.loadout.xp==230 and b.growth.pending==[2],"one shared reward %d" % count)
	if game.panel!="draft":
		_check(false,"missing draft")
		return
	var member: Dictionary = b.party.back()
	var id: int = b.growth.choices.front()
	_click(game.hud._card(0))
	var rank: int = b.growth.rank_after(member,id)
	if count==6: _key(KEY_6)
	else: _click(game.hud._recipient(count-1))
	_check(game.panel=="" and rank>0 and member.build.learned_rank(id)==rank and b.growth.picks==1,"teach last slot %d" % count)
	_click(game.hud._member(count-1,count))
	_check(game.selected==[count-1] and b.hero==member,"portrait %d" % count)


func _last_slot() -> void:
	var b = game.battle
	_key(KEY_F1)
	_key(KEY_K)
	_click(game.hud._reader(5))
	_check(b.hero==b.party[5],"sixth skill library")
	_key(KEY_K)
	_key(KEY_F1)
	_key(KEY_F6)
	_key(KEY_P)
	_click(Vector2(640,354),true)
	_check(game.selected==[5] and game.plans_for(5).size()==1 and game.plans_for(0).is_empty(),"sixth independently planned")
	_key(KEY_P)
	b.party[5].hp = 0
	b._check_party()
	b.rescues = 1
	game._check_events()
	_check(game.panel=="rescue" and b.hero.hp>0 and game.plans_for(5).is_empty(),"death clears last plan")
	_click(game.hud._rescue(5))
	_check(game.panel=="" and not b.party[5].dead and b.rescues==0,"rescue sixth")
	for h in b.party: h.hp = 0
	game._process(0.05)
	_check(game.panel=="result" and b.phase=="lost","six-member report")
	_key(KEY_ENTER)
	_check(game.panel=="start" and game.battle.party.size()==6 and game.battle.loadout.gold==625,"restart keeps roster only")


func _strength() -> void:
	var b = game.battle
	var reference = game.Survival.new(18,false,6)
	b.party[0].build.claim(124,0)
	b.actors[0].sync_stats()
	b.command_for(b.party[0],"item_0",b.party[0].pos)
	_check(b.command_units().size()>6,"summons joined six heroes")
	for i in [3,4,5]: b.party[i].hp = 0
	b._check_party()
	for wave in [false,true]:
		var a: Dictionary = b._create_squad(Vector2(245,345),5,wave)
		var c: Dictionary = reference._create_squad(Vector2(245,345),5,wave)
		var stats := func(u): return [u.kind,u.max_hp,u.dmg,u.spell_power]
		_check(a.members.map(stats)==c.members.map(stats),"departure count fixes difficulty %s" % wave)
	var solo = game.Survival.new(18,false,1)
	var first: Dictionary = solo._create_squad(Vector2(245,345),5,true)
	_check(first.members.map(func(u): return u.kind)==["boss","guard","healer","sniper"],"solo retains pursuit roles")
