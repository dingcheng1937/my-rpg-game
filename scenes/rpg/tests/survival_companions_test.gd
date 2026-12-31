extends "res://scenes/rpg/tests/survival_ui_test.gd"
## Equipment-created units enter the same input, fog, targeting and queue
## paths as the heroes without participating in rewards or wipe prevention.
const Battle = preload("res://scenes/rpg/survival/battle.gd")
const Formation = preload("res://scenes/rpg/tactics/formation.gd")


func _initialize() -> void:
	await process_frame
	_spawn()
	for test in [_control,_scout,_combat,_threat,_expiry,_passage,_hold,_wipe]:
		_check(test.call()==true,test.get_method()+" completed")
	game.queue_free()
	await process_frame
	print("Survival companions: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _world() -> Battle:
	game.start_run("survival",3)
	_key(KEY_ENTER)
	var b: Battle = game.battle
	b.enemies.clear()
	b._by_id.clear()
	b._by_squad.clear()
	b.squads.clear()
	b.obstacles.clear()
	# Cast two actual items on different heroes. Their local serials must
	# never collide with each other or with the negative hero IDs.
	for i in 2:
		var h := b.party[i]
		h.build.claim(124 if i==0 else 115,0)
		b.actors[i].sync_stats()
		h.mp = h.max_mp
		_check(b.command_for(h,"item_0",h.pos),"summon equipment %d" % i)
	game._process(b.DT)
	return b


func _control() -> bool:
	var b := _world()
	var units := b.command_units()
	_check(units.size()==7 and b.party.size()==3 and b.members.size()==7,"separate roster and selection sizes")
	var ids := {}
	for h in units:
		_check(h.id!=-1 and not ids.has(h.id) and b.unit_at(h.party_index)==h,"unique unit id")
		ids[h.id] = true
	var s := units[5]
	var i: int = s.party_index
	_click(s.pos+game.field.position+Vector2.UP*20)
	_check(game.selected==[i] and b.hero.id==s.id,"click illusion")
	_key(KEY_4,true)
	_key(KEY_A,true)
	_check(game.selected.size()==7,"Ctrl A selects all living units")
	_key(KEY_TAB)
	_check(b.hero.id==units[6].id,"cycle between illusions")
	_key(KEY_4)
	var hp: float = b.party[1].hp
	for key in [KEY_Q,KEY_Z,KEY_B,KEY_G,KEY_F,KEY_D,KEY_K]:
		_key(key)
	_check(game.panel=="" and not game.gear.visible and game.aim_slot<0 and b.party[1].hp==hp,"no borrowing caster inventory")
	_check(not b.command_queue.issue(b,s,{"action":"skill_0","point":s.pos,"target":-1},true,true),"no queued phantom skills")
	_check(not b.command("potion") and not b.command("item_0") and b.growth.rank_after(s,0)==0,"no hero actions")
	_key(KEY_P)
	_click(Vector2(875,400),true)
	_click(Vector2(809,445),true,true)
	_key(KEY_F2)
	_key(KEY_H)
	_check(game.plans_for(i).size()==2 and game.plans_for(1).size()==1,"independent paused queue")
	_key(KEY_P)
	game._process(0.3)
	_check(s.order=="move" and game.plans_for(i).size()==1 and b.party[1].hold,"simultaneous execution after switching")
	_click(game.hud._companion_box(2))
	_check(b.hero.id==s.id,"select distant scout from unit strip")
	return true


func _scout() -> bool:
	var b := _world()
	var s: Dictionary = b.item_effects.summons[2]
	var anchor: Vector2 = b.party[1].pos
	var goal: Vector2 = anchor+Vector2.RIGHT*920
	b.obstacles.append({"pos":anchor+Vector2(410,0),"radius":54.0,"kind":"tree"})
	b.command_for(s,"move",goal)
	b.step(9.2)
	_check(s.pos.distance_to(goal)<2 and s.pos.distance_to(anchor)>900 and s.order=="idle","detour around tree without rubber banding")
	_check(b.visible_at(goal) and b.exploration.eyes.has(s.id) and b.party[1].pos==anchor,"scout grants independent vision")
	var g := b._create_squad(s.pos+Vector2.RIGHT*96,1,false,"G",true)
	b._sense()
	_check(g.active and b._victim(g.members[0]).id==s.id,"independent aggro")
	b.step(1.5)
	_check(s.attacks>0 and s.dealt>0 and s.taken>0,"melee exchange with scout")
	return true


func _combat() -> bool:
	var b := _world()
	var s: Dictionary = b.item_effects.summons[1]
	s.pos = b.SPAWN+Vector2.RIGHT*680
	var g := b._create_squad(s.pos+Vector2.RIGHT*123,1,false,"G",true)
	var foe: Dictionary = g.members[0]
	foe.stun = 30
	foe.hp = 5
	b.select_member(s.party_index)
	b.command("attack",foe.pos,foe.id)
	b.select_member(2)
	b.step(0.45)
	_check(s.attacks==1 and not b.bolts.is_empty() and foe.hp==5,"summoned archer releases a real projectile")
	b.command_for(s,"move",s.pos+Vector2.DOWN*90)
	b.step(0.4)
	_check(foe.hp<=0 and b.kills==1 and s.dealt==5 and b.loadout.xp>0,"one impact and shared kill credit")
	_check(b.party[0].build.xp==b.party[1].build.xp and not s.has("build"),"only heroes progress")
	return true


func _threat() -> bool:
	var b := _world()
	var s: Dictionary = b.item_effects.summons[0]
	s.pos = b.SPAWN+Vector2.RIGHT*780
	b.command_for(s,"guard")
	var g := b._create_squad(s.pos+Vector2.RIGHT*59,1,true,"B")
	var boss: Dictionary = g.members[0]
	boss.next_cast = 0
	g.spell_at = 0
	b.step(b.DT)
	_check(boss.victim==s.id and boss.cast=="slam","companion draws real hunter telegraph")
	b.select_member(2)
	var at: Vector2 = s.pos
	var hp: float = b.hero.hp
	b.step(boss.cast_left+0.05)
	_check(s.hp<s.max_hp and s.stun>0 and hp==b.hero.hp,"slam stays pinned after switching caster")
	_check(s.pos==at and s.hold,"hold stays planted under contact")
	b.wound(s,s.hp,"普攻",false)
	b.step(b.DT)
	_check(b._victim(boss).has("build") and not b.members.has(s.id),"hunters reacquire living hero after scout dies")
	return true


func _expiry() -> bool:
	var b := _world()
	var s: Dictionary = b.item_effects.summons[3]
	var i: int = s.party_index
	var p: Vector2 = b.SPAWN+Vector2(790,-110)
	s.pos = p
	b.select_member(i)
	game._choose([i])
	_key(KEY_7,true)
	_click(Vector2(799,236),true)
	_click(Vector2(755,378),true,true)
	var g := b._create_squad(p+Vector2.RIGHT*114,1,false,"S",true)
	var u: Dictionary = g.members[0]
	u.victim = s.id
	u.trail = s.pos
	u.cast = "snipe"
	u.cast_time = 1.0
	u.cast_left = 0.8
	b._shoot(u,s,20,200)
	s.until = b.clock+b.DT
	game._process(b.DT)
	_check(not b.members.has(s.id) and b.unit_at(i).is_empty() and not u.has("victim") and u.cast=="" and b.bolts.is_empty(),"expire without dangling projectile or telegraph")
	_check(i not in game.selected and not game.groups.has(7) and game.plans_for(i).is_empty(),"remove from selection, group and queue")
	_check(b.hero==b.party[1] and not b.visible_at(p) and not b.exploration.eyes.has(s.id),"return to living owner and remove vision")
	var actor := b.actors[1]
	actor.item_effects._summon(actor,"illusion",40,20)
	var next: Dictionary = b.item_effects.summons.back()
	_check(next.party_index>i and next.order=="idle" and not b.command_for(s,"move",p),"never reuse old commands")
	b.wound(next,next.hp+1,"普攻",false)
	b.step(b.DT)
	_check(not b.members.has(next.id) and b.rescues==0 and b.phase=="fight","temporary death needs no rescue")
	return true


func _passage() -> bool:
	var b := _world()
	for side in [-1,1]:
		b.obstacles.append({"kind":"rock","pos":b.SPAWN+Vector2(305,side*102),"radius":50.0})
	_key(KEY_A,true)
	var units := b.command_units()
	for x in [583,0]:
		var center := b.SPAWN+Vector2(x,0)
		var goals := Formation.destinations(b,units,center)
		_check(goals.size()==units.size(),"mixed formation allocated")
		game._issue("move",center)
		var spacing := INF
		var clearance := INF
		for tick in 510:
			b.step(b.DT)
			for i in units.size():
				var h := units[i]
				for obstacle in b.obstacles:
					clearance = minf(clearance,h.pos.distance_to(obstacle.pos)-obstacle.radius)
				for j in i: spacing = minf(spacing,h.pos.distance_to(units[j].pos))
		print("Mixed formation ",x," min spacing ",spacing," clearance ",clearance)
		_check(spacing>25 and clearance>=b.FOOT_CLEARANCE-0.01,"distinct bodies and clear terrain")
		for unit in units:
			_check(unit.order=="idle" and unit.pos.distance_to(goals[unit.id])<2,"unit %d to %s, settled at %s" % [unit.id,goals[unit.id]-b.SPAWN,unit.pos-b.SPAWN])
	return true


func _hold() -> bool:
	var b := _world()
	var tank := b.party[0]
	var archer := b.party[1]
	tank.pos = b.SPAWN+Vector2.RIGHT*290
	archer.pos = b.SPAWN+Vector2.RIGHT*150
	var goal: Vector2 = tank.pos+Vector2.RIGHT*170
	b.command_for(tank,"guard")
	b.command_for(archer,"move",goal)
	b.step(4.8)
	_check(tank.pos==b.SPAWN+Vector2.RIGHT*290 and tank.hold,"holding a choke cannot be pushed out by rear rank")
	_check(archer.pos.distance_to(goal)<1 and archer.order=="idle","walk around a held frontliner")
	return true


func _wipe() -> bool:
	var b := _world()
	game._choose([b.item_effects.summons.front().party_index])
	for h in b.party: h.hp = 0
	game._process(b.DT)
	_check(b.phase=="lost" and game.panel=="result" and b.item_effects.summons.is_empty(),"only heroes sustain a run")
	game.start_run("survival",3)
	_check(game.battle.members.size()==3 and game.selected==[0,1,2] and game.groups.is_empty(),"restart clean")
	return true
