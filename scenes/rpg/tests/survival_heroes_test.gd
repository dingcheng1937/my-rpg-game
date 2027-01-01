extends "res://scenes/rpg/tests/survival_entry_test.gd"
## The playable party must agree with the existing 6.83d data even when
## the hero is in the second or sixth slot and someone else is selected.
const Battle = preload("res://scenes/rpg/survival/battle.gd")
const A = Battle.Arsenal


func _initialize() -> void:
	await process_frame
	_spawn(true)
	game.set_process_input(true)
	_default_party()
	_attacks()
	_spells()
	_learning()
	_souls()
	_drafts()
	game.queue_free()
	await process_frame
	print("Survival heroes: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _default_party() -> void:
	var b: Battle = game.battle
	_check(b.roster==[1,3,4] and b.party.map(func(h): return h.name)==["铁誓卫士","影魔","火女"],"actual default lineup")
	for i in 2:
		var a := b.actors[i+1]
		var run = a.loadout
		var ref := A.new()
		ref.start_build(i,683)
		var naked: Dictionary = run.stats_for([])
		_check(naked.max_hp==[435,492][i] and naked.dmg_min==[35,40][i] and naked.dmg_max==[41,58][i],"opening HP and roll")
		_check(run.profile.roll==A.OPEN[run.hero_id] and run.base==ref.base,"same hero and timing source")
		_check(run.group_count==34 and run.skill_rows.size()==36 and run.slots==ref.slots,"full skill library and starting slots")
		ref.claim(36,2)
		ref.claim(18,3)
		_check(run.stats==ref.stats and a.hero.hp==ref.stats.max_hp and a.hero.mp==ref.stats.max_mp,"actual starting inventory")
		_check(run.stash==b.loadout.stash and run._worn!=b.loadout._worn,"common bag and private gear")
		for level in [6,11,16,25]:
			ref.level = level
			run.level = level
			_check(run.stats_for(run.gear)==ref.stats_for(ref.gear),"attribute growth Lv.%d" % level)
		run.level = 1
	_key(KEY_ENTER)
	for pos in [Vector2(577,373),Vector2(812,397),Vector2(1121,93)]:
		game.cursor = pos
		var box: Rect2 = game.hud._tip_box(true)
		_check(not box.intersects(Rect2(pos-Vector2(180,180),Vector2(360,360))),"inspection clear of target and telegraph")
		_check(box.position.y>game.hud._hunt_box(1).end.y and box.end.y<game.hud.MAP.position.y,"timers and controls stay visible")
	_key(KEY_F1)
	_key(KEY_K)
	_key(KEY_2)
	_check(b.hero.name=="影魔" and b.loadout.library_actions()==Book.RAZES,"all segments in library")
	_click(game.hud._book(1))
	_key(KEY_R)
	_check(b.loadout.slots[3]==Book.MIDDLE and b.loadout.slots[1]==-1,"move one segment only")
	_click(game.hud._book(1))
	_key(KEY_W)
	_key(KEY_K)
	_key(KEY_F2)
	_key(KEY_W)
	_check(b.hero.cast=="w" and game.aim_slot<0 and b.hero.action==Book.MIDDLE,"W follows the visible facing")
	var start: float = b.hero.mp
	game._process(0.24)
	_key(KEY_S)
	_check(b.hero.cast=="" and b.hero.mp==start and b.hero.cd[1]==0,"stop cancels before paying")
	_key(KEY_P)
	_key(KEY_E)
	_key(KEY_F3)
	_key(KEY_Q)
	_check(game.aim_slot==0 and game.plans_for(1).size()==1,"fire mage aims while raze planned")
	_click(b.hero.pos+game.field.position+Vector2.RIGHT*190)
	_key(KEY_P)
	game._process(0.8)
	_check(b.party[1].fired==1 and b.party[2].fired==1 and b.hero.cd[0]>0,"two real casts after unpause")
	_check(b.party[1].cd[0]==0 and b.party[1].cd[2]>0,"separate cooldown per raze")


func _range(index: int, role: int) -> Battle:
	var roles := Battle.WOODLAND.duplicate()
	roles[index] = role
	var b := Battle.new(66,false,index+1,roles)
	b.obstacles.clear()
	for h in b.party:
		b.command_for(h,"guard")
		h.pos = b.SPAWN+Vector2(-220,-180-50*h.party_index)
	for e in b.enemies:
		e.stun = 120.0
		e.pos = Vector2(400,400)
	var u: Dictionary = b.enemies.front()
	u.hp = 50000.0
	u.max_hp = 50000.0
	u.armor = 0.0
	var hero := b.party[index]
	hero.pos = b.SPAWN
	hero.dir = Vector2.RIGHT
	u.pos = hero.pos+Vector2.RIGHT*450*b.SCALE
	b._engage(b.squads.front())
	b.exploration.update(b)
	return b


func _steps(b: Battle, count: int) -> void:
	for i in count: b.step(b.DT)


func _attacks() -> void:
	for i in 2:
		var index: int = [1,5][i]
		var b := _range(index,3+i)
		var h := b.party[index]
		var a := b.actors[index]
		var foe: Dictionary = b.enemies.front()
		var windup := ceili(h.build.stats.attack_point/b.DT-0.00001)
		var period := ceili(h.build.stats.period/b.DT-0.00001)
		var flight: int = [23,27][i]
		_check(b.command_for(h,"attack",foe.pos,foe.id),"order non-selected shooter")
		_steps(b,windup-1)
		_check(h.windup>0 and b.bolts.is_empty(),"no early release")
		b.command_for(h,"move",h.pos+Vector2.DOWN*62)
		_check(b.bolts.is_empty() and h.windup<0,"cancel attack before release")
		b.command_for(h,"attack",foe.pos,foe.id)
		_steps(b,windup)
		_check(a.shots==1 and b.bolts.size()==1 and b.bolts.front().attacker==h,"release using equipped attack point")
		_steps(b,flight-1)
		_check(foe.hp==foe.max_hp,"projectile in flight")
		_steps(b,1)
		_check(a.hits==1 and foe.hp<foe.max_hp,"projectile lands")
		_steps(b,period-flight-1)
		_check(a.shots==1,"respect attack interval")
		_steps(b,1)
		_check(a.shots==2,"release on next interval")
		print(h.name," attack ticks ",windup," / ",flight," / ",period)


func _spells() -> void:
	for role in [3,4]:
		var b := _range(2,role)
		var h := b.party[2]
		var slot := 1 if role==3 else 0
		var row: Dictionary = h.build.skill_rows[h.build.slots[slot]]
		var mp: float = h.mp
		b.command_for(h,"skill_%d" % slot,b.enemies.front().pos)
		var ticks := ceili(row.windup/b.DT-0.00001)
		_steps(b,ticks-1)
		_check(h.mp==mp and h.fired==0 and h.cast!="","full ability windup")
		_steps(b,1)
		_check(h.fired==1 and h.mp==mp-row.cost[0] and h.cd[slot]==row.cd[0],"cast point spends exact mana and cooldown")
		_steps(b,35)
		_check(h.dealt>0 and b.hero.dealt==0,"damage belongs to the spell owner")


func _learning() -> void:
	var b := _range(1,4)
	var h := b.party[1]
	var l = h.build
	b.growth.pending.assign([2,3])
	b.growth.choices.assign([Book.RAZE])
	_check(b.growth.learn(b,Book.RAZE,1,1),"fire mage learns raze")
	_check(l.assign_skill(Book.FAR,1,true) and l.slots[1]==Book.FAR,"equip far with near absent")
	b.actors[1].skill_changed()
	b.growth.choices.assign([Book.RAZE])
	h.cd[1] = 7.0
	_check(b.growth.learn(b,Book.RAZE,1) and l.slots[1]==Book.FAR and l.ranks[1]==2 and h.cd[1]==7,"upgrade preserves exact segment and cooldown")
	_check(l.library_actions()==[Book.WAVE,Book.RAZE,Book.MIDDLE,Book.FAR],"no duplicate group in library")
	_check(b.party[0].build.learned_rank(Book.FAR)==0,"private learning")


func _souls() -> void:
	var b := _range(1,3)
	var a := b.actors[1]
	var l = a.loadout
	l.known[Book.SOUL] = 1
	l.known[Book.AURA] = 1
	l.slots[4] = Book.SOUL
	l.slots[5] = Book.AURA
	l.sync_skills()
	a.skill_changed()
	var foe: Dictionary = b.enemies.front()
	b.team_magic.update_team(b)
	_check(foe.aura_loss==A.Skills.AURA_REDUCTION[0],"allied armor reduction")
	var before: float = l.stats.dmg
	a.deal(foe,90000,"pure")
	_check(l.souls==0 and a.magic.flights.size()==1,"soul must travel")
	_steps(b,60)
	_check(l.souls==1 and l.stats.dmg==before+2 and b.hero.build.souls==0,"soul reaches actual killer")
	b.party[0].build.known[Book.AURA] = 3
	b.party[0].build.slots[4] = Book.AURA
	b.party[0].build.sync_skills()
	b.party[0].pos = a.hero.pos+Vector2.UP*50
	var u: Dictionary = b.enemies.front()
	u.pos = a.hero.pos+Vector2.LEFT*50
	b.team_magic.update_team(b)
	_check(u.aura_loss==A.Skills.AURA_REDUCTION[2],"overlap takes stronger aura once")
	a.hero.pos += Vector2.RIGHT*590
	b.party[0].pos = a.hero.pos
	b.clock += 4.1
	b.team_magic.update_team(b)
	_check(u.aura_loss==0,"armor restored outside aura")


func _drafts() -> void:
	var found := {}
	for attempt in 14:
		var b := Battle.new(590+attempt,false,3,Battle.EXPEDITION)
		b.loadout.gain_xp(A.Lane.EXPERIENCE.total_xp.back())
		b.growth.share(b,b.loadout)
		b.growth.deal(b.party)
		for level in range(2,26):
			var g = b.growth
			_check(g.choices.size()==3 and g.pending.front()==level,"full draft at level %d" % level)
			var list := []
			for id in g.choices:
				found[id] = true
				_check(id<A.NOVA+1 and g.choices.count(id)==1,"one card per group")
				for h in b.party:
					if g.rank_after(h,id)>0: list.append([id,h])
			if level==2: _check(g.choices.any(g._signature),"signature option on mixed opening")
			if list.is_empty():
				_check(false,"no legal learner")
				return
			var pair: Array = list.front()
			var slot: int = g.suggested(pair[1],pair[0])
			if slot<0: slot = g.sockets(pair[0]).front()
			_check(g.learn(b,pair[0],pair[1].party_index,slot),"learn and deal next level")
		_check(b.growth.picks==24 and not b.blocked(),"all 24 choices resolved")
	_check(found.size()==34,"full draft pool reachable")
