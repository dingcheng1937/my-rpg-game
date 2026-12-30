extends "res://scenes/hunt/classic/tests/abilities.gd"
## Ensure legacy abilities stay independent of the hero model and socket.
func _initialize() -> void:
	await process_frame
	_registry()
	_mix()
	_interrupt()
	_gear()
	_draw_control()
	_endurance()
	print("6.83d mixing: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _registry() -> void:
	var run := Run.new()
	run.start_build(1,683)
	var seen := {}
	var passives := 0
	for i in run.skill_rows.size():
		var row: Dictionary = run.skill_rows[i]
		_check(row.icon!=null and not seen.has(row.icon),"distinct icon for "+row.name)
		seen[row.icon]=true
		if row.target=="passive": passives+=1
		var ranks := 3 if row.get("ultimate",false) else 4
		_check(row.power.size()==ranks and row.cost.size()==ranks and row.cd.size()==ranks,row.name+" tiers")
		_check(run.origin(i) in ["影魔","火女","烬林"],"origin")
		if i>=4 and i<30: _check(row==Book.ALL[i],"inherited "+row.name)
	_check(passives==11 and seen.size()==36,"25 active actions, 11 passives")


func _mix() -> void:
	for index in Run.Profiles.HUNT.size():
		var definition := Run.new()
		definition.start_build(index,683)
		for id in definition.skill_rows.size():
			var row: Dictionary = definition.skill_rows[id]
			if row.target=="passive":
				var b = _new(index)
				var other := Book.SIPHON if id==Run.SOUL else Run.SOUL
				_kit(b,[Run.MIDDLE,Book.WAVE,-1,-1,id,other])
				_check(b.loadout.skill_rank(id)==1 and not b.loadout.fits_slot(id,2),"passive "+row.name)
				_check(b.loadout.assign_skill(id,5,true) and b.loadout.slots[4]==other,"swap "+row.name)
				_check(b.cast_at(0,b.hero.pos),"combo "+row.name)
				_steps(b,48)
				_check(b.enemies[0].hp<b.enemies[0].max_hp,"mixed hit "+row.name)
				continue
			for slot in 4:
				var b = _new(index)
				var slots := [-1,-1,-1,-1,Book.EMBERS,Run.SOUL]
				slots[slot]=id
				_kit(b,slots,4 if slot==2 else 1)
				var foe: Dictionary = b.enemies[0]
				var h: Dictionary = b.hero
				foe.pos=h.pos+Vector2.RIGHT*(row.reach if id in Run.RAZES else 60.0)
				if id==Run.NOVA:
					b.loadout.souls = 12
					b.loadout._rebuild()
				h.hp=210.0
				h.timer=120.0
				if h.max_mp<b.cost(slot):
					b.loadout.claim(31,0)
					b.sync_stats()
					h.mp=h.max_mp
				var mana: float = h.mp
				var label := "%d / %d %s" % [index,slot,row.name]
				_check(b.cast_at(slot,foe.pos,foe.id),"begin "+label)
				_steps(b,ceili(row.windup*60.0-0.0001))
				_check(h.fired==1,"one commit "+label)
				_check(h.cast=="" and h.cd[slot]>0 and h.mp<mana and h.stacks==1,"finish "+label)
				_steps(b,169)
				_check(b.effects.is_empty(),"expiration "+label)
				if id==Book.BLOOM: _check(h.hp>300.0,"heal "+label)
				elif id==Book.BARRIER:
					var hp: float = h.hp
					b._hurt(40,"physical",false)
					_check(h.hp==hp,"shield "+label)
				else: _check(foe.hp<foe.max_hp,"damage "+label)


func _interrupt() -> void:
	var b = _new(0)
	_kit(b,[Book.HUSH,Book.SEAL,Run.RAZE,Run.NOVA,Run.SOUL,Run.AURA])
	var pack: Dictionary = b._create_squad(b.hero.pos+Vector2.RIGHT*131,5,true)
	var sf: Dictionary = pack.members[0]
	b.stop()
	_steps(b,34)
	var mp: float = sf.mp
	_check(sf.cast=="中影压" and b.cast_at(0,sf.pos,sf.id),"silence while winding up")
	_steps(b,14)
	_check(sf.cast=="" and sf.mp==mp and sf.fired==0 and b.interrupts==1 and sf.next_cast>b.clock+3.7,"silence stops raze")
	_check(sf.aura_loss==3 and b.loadout.armor_loss>0,"independent debuffs")
	var hp: float = sf.hp
	b.deal(sf,100.0)
	_check(absf(hp-sf.hp-75.0)<0.01,"hero resistance once")
	b.deal(sf,100.0,"pure")
	_check(absf(hp-sf.hp-175.0)<0.01,"pure damage")
	var c = _new()
	_kit(c,[Book.WAVE,Book.SEAL,Run.MIDDLE,Run.NOVA,Run.AURA,Run.SOUL])
	c.stop()
	var patrol: Dictionary = c._create_squad(c.hero.pos+Vector2.RIGHT*130,8,true)
	var caster: Dictionary = patrol.members[0]
	for u in patrol.members: u.timer = 500.0
	for i in range(1,4): patrol.members[i].stun=50
	_steps(c,36)
	_check(caster.cast=="光击阵","mage visibly targeting")
	var start: Vector2 = c.hero.pos
	c.move_to(start+Vector2.DOWN*144)
	_steps(c,56)
	_check(c.hero.pos.distance_to(start)>c.radius(1) and c.hero.stun<=0,"walk out normally")
	_steps(c,55)
	_check(caster.record.spells.slice(0,2)==["光击阵","龙破斩"],"actual spell order")


func _gear() -> void:
	var b = _new()
	_kit(b,[Book.WAVE,Run.MIDDLE,Run.RAZE,Run.NOVA,Run.SOUL,Book.EMBERS])
	var r: Run = b.loadout
	r.claim(35,0)
	b.sync_stats()
	b.stop()
	var squad: Dictionary = b._create_squad(b.hero.pos+Vector2.RIGHT*131,5,true)
	var h: Dictionary = squad.members[0]
	for actor in squad.members: actor.timer = 500
	for i in range(1,4): squad.members[i].stun=200
	_steps(b,41)
	_check(h.cast=="中影压" and b.use_item(0),"BKB activation during raze")
	_steps(b,45)
	_check(h.fired==1 and b.hero.hp==b.hero.max_hp,"BKB blocks hit")
	var c = _new()
	_kit(c,[Book.SEAL,Run.MIDDLE,Run.RAZE,Run.NOVA,Run.SOUL,Book.EMBERS])
	c.stop()
	var late: Dictionary = c._create_squad(c.hero.pos+Vector2.RIGHT*130,14,true)
	var mage: Dictionary = late.members[0]
	c.loadout.immune=8
	c.sync_stats()
	_check(mage.build.stats.scepter,"late scepter from inventory")
	var hp: float = c.hero.hp
	c.magic.release(c,mage,Book.THUNDER,c.hero)
	_check(hp-c.hero.hp==675,"scepter ignores spell immunity")


func _draw_control() -> void:
	var a := Run.new()
	var b := Run.new()
	for run in [a,b]:
		run.start_build(1,683)
		run.preview_draft=true
		run.gain_xp(200)
		run.draft_skills()
	_check(a.choices==b.choices and a.choices.has(Run.RAZE),"fixed Lina draft")
	a.reroll_skill(a.choices.find(Run.RAZE))
	b.reroll_skill(b.choices.find(Run.RAZE))
	_check(a.choices==b.choices and not a.choices.has(Run.RAZE),"reproducible redraw")
	var c := Run.new()
	c.start_build(0,104)
	c.known = {Run.RAZE:4,Run.AURA:4,Run.SOUL:3,Run.NOVA:3,Book.THUNDER:3,Book.EMBERS:4,
		Book.SEAL:4,Book.WAVE:4,Book.HUSH:1}
	c.slots=[Book.HUSH,-1,-1,-1,-1,-1]
	c.sync_skills()
	c.pending_levels.append(25)
	var offered := c.draft_skills()
	_check(offered.has(Run.SOUL) and offered.has(Book.HUSH),"stored classic is only eligible classic")
	_check(c.choose_skill(offered.find(Run.SOUL)) and c.learned_rank(Run.SOUL)==4,"stored upgrade works")


func _endurance() -> void:
	var b = _new(0)
	var pack: Dictionary = b._create_squad(b.hero.pos+Vector2(650,0),5,true)
	for unit in pack.members: b.deal(unit,50000.0)
	_steps(b,2)
	_check(b.boss_count==0 and b.waves[0].cleared_at>0,"first slot released")
	for turn in range(2,17):
		b.clock=180.0*turn-0.01
		b.next_boss_at=180.0*turn
		_steps(b,1)
		var group: Dictionary = b.squads.back()
		var enemy: Dictionary = group.members[0]
		_check(group.wave==turn and group.level==mini(25,2+3*turn),"uncapped wave "+str(turn))
		_check(enemy.hero_id==(Run.FIRE if turn%2==0 else Run.SHADOW),"alternation")
		for u in group.members: b.deal(u,50000)
		_steps(b,1)
		_check(b.boss_count==0,"slot available")
