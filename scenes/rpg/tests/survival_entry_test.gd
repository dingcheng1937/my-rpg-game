extends "res://scenes/rpg/tests/survival_ui_test.gd"
## Drive the playable scene through the viewport. No teleports, clock edits,
## free gear, forced damage or programmatic orders during this run.

func _initialize() -> void:
	await process_frame
	_spawn()
	game.set_process_input(true)
	_check(_run_to_result(),"viewport input reaches a fresh run")
	game.queue_free()
	await process_frame
	print("Survival entry: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _send(event: InputEvent) -> void:
	root.push_input(event,true)


func _run_to_result() -> bool:
	var b = game.battle
	_check(game.panel=="start" and b.clock==0 and b.party.size()==3,"departure page")
	_key(KEY_ENTER)
	if not game.panel.is_empty(): return false
	_key(KEY_1,true)
	for u in b.squads[0].members.duplicate():
		_click(u.pos+game.field.position-Vector2(0,18),true)
		for t in 250:
			game._process(0.05)
			if u.hp<=0: break
		_check(u.hp<=0,"right click focus fire")
	print("Opening ",b.clock," gold ",b.loadout.gold," kills ",b.kills," panel ",game.panel)
	if game.panel!="draft" or b.chests.is_empty(): return false
	_key(KEY_1)
	_key(KEY_2)
	_check(b.growth.picks==1 and b.loadout.xp==230,"learn an upgrade")
	_key(KEY_F1)
	var start_armor: float = b.hero.build.stats.armor
	_key(KEY_G)
	var forge = game.gear.forge
	if not game.gear.visible: return false
	_click(forge.BUY)
	_click(forge.EQUIP)
	_key(KEY_G)
	_check(b.loadout.gold==131 and b.hero.build.stats.armor==start_armor+5,"wear armor bought with camp income")
	_key(KEY_1)
	_click(b.chests[0].pos+game.field.position,true)
	for t in 60:
		game._process(0.1)
		if game.gear.visible: break
	_check(game.gear.visible and game.gear._offers.size()==3,"right-click walks to the chest and opens it without F")
	if not game.gear.visible: return false
	_click(game.gear._stow(0))
	_check(b.chests.is_empty() and not game.gear.visible,"walk to chest and stow the reward")
	_click(b.FIRE_POS+game.field.position,true)
	for t in 100:
		game._process(0.1)
		if b.rest_blocker().is_empty(): break
	_key(KEY_J)
	_key(KEY_ENTER)
	_check(b.rests==1 and game.selected==[0,1,2],"return on foot, regroup and rest")
	_key(KEY_H)
	_key(KEY_L)
	for t in 900:
		game._process(0.2)
		if b.incoming!=Vector2.ZERO: break
	print("Warning ",b.clock," gold ",b.loadout.gold," accelerated ",b.fast_travel," panel ",game.panel," rests ",b.rests)
	_check(absf(b.clock-168)<0.21 and not b.fast_travel and b.hunts==0,"warning ends fast travel")
	if b.incoming==Vector2.ZERO: return false
	_key(KEY_P)
	var frozen: float = b.clock
	game._process(15.0)
	_check(b.clock==frozen and b.hunts==0,"pause does not skip pursuit warning")
	_key(KEY_P)
	for t in 80:
		game._process(0.2)
		if b.hunts>0: break
	_check(b.hunts==1 and absf(b.clock-180)<0.21,"first pursuit departs")
	for t in 1800:
		game._process(0.2)
		if game.panel=="result": break
		if game.panel=="draft":
			_key(KEY_1)
			_key(KEY_1)
	print("Result ",b.clock," panel ",game.panel," hunts ",b.hunts," kills ",b.kills," living ",b._living().size())
	if game.panel!="result": return false
	_check(b._living().is_empty() and game.best==floori(b.clock),"unprepared squad falls to pursuit and records its time")
	_key(KEY_ENTER)
	var next = game.battle
	_check(next!=b and game.panel=="start" and next.clock==0 and next.hunts==0 and next.loadout.gold==625,"clean restart")
	_check(next.growth.picks==0 and next.chests.is_empty() and not next.party[0].build.gear.has(42) and game.groups.is_empty(),"prior rewards and groups cleared")
	return true
