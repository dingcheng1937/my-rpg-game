extends "res://scenes/rpg/tests/survival_transfer_test.gd"
## Use actual stomp and staff effects. Headless rendering skips _draw, so run
## its label layout against the same view and visibility list as a live frame.


func _initialize() -> void:
	await process_frame
	_spawn(true)
	for test in [_stomp,_cyclones,_visibility,_formation,_melee]:
		_check(test.call()==true,test.get_method()+" completed")
	game.queue_free()
	await process_frame
	print("Survival stun: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _layout() -> Dictionary:
	game._render(0)
	var f = game.field
	f._view = f._camera()
	f._map = f.map_overlay()
	f._map.position -= f.position
	f._occupied.clear()
	f._occupied.append(f._map)
	for u in f._units:
		var size := Vector2(98,80) if u.kind=="boss" else Vector2(52,55)
		f._occupied.append(Rect2(f._ground_pos(u)-Vector2(size.x/2,size.y),size))
	f._reserve_overlays()
	return f._stuns.duplicate()


func _stomp() -> bool:
	var b = _start()
	var camp: Dictionary = b.wilds.camp
	var khan: Dictionary = camp.members[0]
	var ally: Dictionary = b.add_companion(b.actors[2],"illusion",30.0,60.0)
	var p: Vector2 = camp.home
	b.party[0].pos = p+Vector2(-60,10)
	b.party[1].pos = p+Vector2(64,20)
	b.party[2].pos = p+Vector2(-148,80)
	ally.pos = p+Vector2(0,-68)
	b._sense()
	b.wilds.patrol(b,b.DT)
	for i in 31: b.wilds.neutral_step(b,khan,b.DT)
	_key(KEY_HOME)
	var markers := _layout()
	_check(b.wilds.stomps==1 and markers.size()==3,"two heroes and one illusion in range")
	_check(markers.has_all([b.party[0].id,b.party[1].id,ally.id]) and not markers.has(b.party[2].id),"only victims are marked")
	b.current().stun_enemy(khan,1.6)
	_key(KEY_SPACE)
	markers = _layout()
	_check(markers.size()==4 and markers.has(khan.id),"ally, temporary and enemy together")
	game._process(2.0)
	_check(_layout()==markers and b.clock==0 and ally.stun==3 and b.hero.stun==2,"pause freezes markers and durations")
	_key(KEY_SPACE)
	b.step(2.1)
	markers = _layout()
	_check(markers.size()==1 and markers.has(ally.id),"hero and enemy recovered, illusion still stunned")
	b.step(1.0)
	return _layout().is_empty()


func _cyclones() -> bool:
	var b = _start()
	var foe: Dictionary = b.squads[0].members[0]
	foe.pos = b.hero.pos+Vector2.RIGHT*130
	for a in [b.actors[0],b.actors[1]]:
		a.loadout.claim(104,0)
		a.sync_stats()
	_check(b.command_for(b.hero,"item_0",b.hero.pos,-1),"cast cyclone on self")
	_check(b.command_for(b.party[1],"item_0",foe.pos,foe.id),"cast cyclone on enemy")
	_check(b.hero.stun>0 and b.hero.item_cyclone and game.hud._status(b.hero)=="吹起","portrait distinguishes self cyclone")
	_check(foe.stun>0 and "cyclone" in foe.afflictions and game.field._cycloned(foe),"enemy staff uses affliction, not countdown")
	_check(_layout().is_empty(),"neither staff lockout is stun")
	var h: Dictionary = b.party[2]
	h.stun = 1.0
	h.cyclone_left = 1.0
	_check(_layout().is_empty(),"explicit cyclone countdown")
	h.cyclone_left = 0.0
	h.stun = 0.0
	h.item_silence = 2.0
	h.root = 1.0
	_check(_layout().is_empty(),"silence and root alone do not stun")
	h.stun = 1.0
	_check(_layout().has(h.id),"a real stun is visible even during silence")
	h.hp = 0
	return _layout().is_empty()


func _visibility() -> bool:
	var b = _start()
	var foe: Dictionary = b.squads[0].members[0]
	foe.pos = b.hero.pos+Vector2.RIGHT*120
	foe.stun = 1.0
	_check(_layout().has(foe.id),"visible enemy")
	game._following = false
	game._pan(game.VIEW.get_center()-Vector2(350,350))
	_check(_layout().is_empty(),"off camera")
	foe.pos = Vector2(350,350)
	_check(not b.visible_at(foe.pos) and _layout().is_empty(),"in camera but in fog")
	_key(KEY_HOME)
	foe.pos = b.hero.pos+Vector2.LEFT*120
	_check(_layout().has(foe.id),"no stale hidden state")
	foe.hp = 0
	return _layout().is_empty()


func _formation() -> bool:
	var b = _start(6)
	for h in b.party: h.stun = 1.0
	for u in b.squads[0].members: u.stun = 1.0
	_key(KEY_SPACE)
	var markers := _layout()
	_check(markers.size()==6+b.squads[0].members.size(),"dense formation includes every visible victim")
	for h in b.party:
		_check(markers[h.id].get_center().distance_to(h.pos-Vector2(0,69))<38,"stars stay on the intended hero")
	for id in markers:
		var box: Rect2 = markers[id]
		_check(game.field._view.encloses(box),"inside camera")
		for other in markers:
			if other>id: _check(not box.intersects(markers[other]),"separate star rings")
		for overlay: Rect2 in game.hud.battle_overlays():
			_check(not box.intersects(Rect2(overlay.position-game.field.position,overlay.size)),"outside HUD")
		var health: Rect2 = game.field._place_label(box)
		_check(not health.intersects(box),"bar layout respects reserved space")
	return true


func _melee() -> bool:
	# Seed 683, three heroes caught in the same stomp beneath another row.
	var b = _start(6)
	var positions := [Vector2(-22,27),Vector2(-25,-18),Vector2.ZERO,
		Vector2(-81,10),Vector2(11,35),Vector2(-43,-47)]
	var p: Vector2 = b.hero.pos
	for i in positions.size(): b.party[i].pos = p+positions[i]
	for i in [0,2,4]: b.party[i].stun = 1.46
	b.wilds.camp.members[0].pos = p+Vector2(52,14)
	b._sense()
	_key(KEY_HOME)
	var markers := _layout()
	_check(markers.size()==3,"only the three stunned heroes have stars")
	for i in [0,2,4]:
		var h: Dictionary = b.party[i]
		var box: Rect2 = markers[h.id]
		_check(box.get_center().distance_to(h.pos-Vector2(0,69))<40,"stomp marker stays with hero "+str(i+1))
		for id in markers:
			if id!=h.id: _check(not box.intersects(markers[id]),"no overlap in melee")
	return true
