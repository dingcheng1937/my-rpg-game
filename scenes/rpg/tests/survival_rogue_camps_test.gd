extends SceneTree
const B = preload("res://scenes/rpg/survival/battle.gd")
const C = B.Camps
const AI = B.CampAI
var checks := 0
var failures := 0


func _check(ok: bool, label: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	push_error(label)


func _initialize() -> void:
	await process_frame
	for test in [_layout,_retire,_spell_in_flight,_slow,_elites,_actions,_immunity,_waves]:
		_check(test.call()==true,test.get_method()+" completed")
	print("Survival rogue camps: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _opening(seed_value: int, size: int) -> B:
	return B.new(seed_value,false,size,B.ROGUE)


func _layout() -> bool:
	for size in range(1,7):
		for seed_value in [683,3558,1,2,3,4,5,6,7,8]:
			var b := _opening(seed_value,size)
			_check(b.squads.size()==37 and b._pending.is_empty(),"37 intact camps")
			_check(b.squads.filter(func(g): return not g.get("dota",true)).size()==3,"only three transitional camps")
			_check(b.squads.filter(func(g): return g.has("separate_aggro")).size()==1 and b.wilds.camp.members.size()==2,"one independent clearing")
			for i in 5:
				var g: Dictionary = b.squads[i]
				var xp := 0
				for u in g.members: xp += u.camp_xp
				_check(xp==C.REWARDS[i] and g.level==i+1 and g.trail_index==i+1,"trail XP")
				if size==3:
					var kinds: Array = g.members.map(func(u): return u.kind)
					var lineup: Array = [["guard","guard","guard"],["guard","guard","sniper"],["guard","guard","healer"]]
					_check(kinds==(lineup[i] if i<3 else C.TRAIL[i]),"exact opening lineup")
			var found := {}
			for g in b.squads.slice(6):
				_check(g.dota and not g.has("separate_aggro") and g.members.all(func(u): return u.has("camp_code")),"repeatable camps use DOTA data")
				if g.ancient: _check(b.camps._alternate_near(b,g.home,g.level),"same tier route near magic immunity")
				for u in g.members:
					found[u.camp_code] = true
					_check(u.pos.is_equal_approx(b._outside(u.pos,u.pos)),"spawn avoids terrain")
			for code in C.HERO_SPELLS: _check(found.has(code),"hero guard "+code)
	return true


func _retire() -> bool:
	var b := B.new(1,false,3,B.ROGUE)
	var a := b.actors[0]
	var first := b.squads[0]
	var second := b.squads[1]
	var third := b.squads[2]
	var lead: Dictionary = first.members.front()
	a.deal(lead,lead.hp,"pure")
	b._sweep()
	var chest: int = b.chests.front().id
	b._engage(first)
	b.actors[1]._shoot(b.party[1],second.members[0],10,342)
	b.bolts.back().launched = b.clock
	a.loadout.gain_xp(2000)
	b.growth.share(b,a.loadout)
	var gold: int = b.loadout.gold
	var xp: int = b.loadout.xp
	b.camps.retire(b)
	_check(b._by_squad.has(first.id) and b._by_squad.has(second.id) and not b._by_squad.has(third.id),"ongoing fights and incoming bolts preserved")
	_check(not b.enemy(second.captain_id).is_empty() and b.bolts.size()==1,"bolt can still hit selected unit")
	b.clock += 3.0
	b._advance_bolts(3.0)
	_check(second.active and second.members[0].hp<second.members[0].max_hp,"in-flight attack resolves normally")
	second.state = "return"
	second.active = false
	first.state = "return"
	first.active = false
	b.camps.retire(b)
	_check(b.squads.size()==34 and b._pending.size()==3 and b.chests[0].id==chest,"disengage retires camps, not drops")
	_check(b.loadout.xp==xp and b.loadout.gold==gold and b.kills==1 and b.cleared_squads==0,"retirement grants nothing")
	b.clock = 35.0
	b._schedule()
	_check(b.squads.size()==37 and b.squads.slice(-3).all(func(g): return g.dota and b._outside_sight(g.home,false)),"fog replacements")
	return true


func _spell_in_flight() -> bool:
	# A second party member reaches level 6 between release and impact.
	# Only the camp actually under fire may remain in sight.
	for id in [B.Rogue.STORM,B.Rogue.CASK,B.Rogue.SHRAPNEL]:
		var b := B.new(683,false,3,B.ROGUE)
		var a := b.actors[1]
		var u: Dictionary = b.squads[0].members.front()
		var other: int = b.squads[1].id
		var initial: float = u.hp
		a.loadout.known[id] = 1
		a.loadout.slots[0] = id
		a.loadout.sync_skills()
		a.hero.aim = u.pos
		b.rogue_magic.release(a,id,u)
		b.loadout.gain_xp(2000)
		b.growth.share(b,b.loadout)
		b.camps.retire(b)
		_check(b._by_squad.has(u.squad_id) and not b._by_squad.has(other),"pending spell preserves only target camp %d" % id)
		b.clock = b.rogue_magic.events.front().at
		b.rogue_magic.tick(b)
		_check(u.hp<initial and b._by_squad.get(u.squad_id,{}).get("active",false),"released spell connects %d" % id)
	return true


func _slow() -> bool:
	var b := B.new(3558,false,3,B.ROGUE)
	b.clock = 168
	b._schedule()
	_check(b.incoming!=Vector2.ZERO and b.boss_count==0 and b._outside_sight(b.incoming,true),"12s warning at level one")
	b.clock = 180
	b._schedule()
	_check(b.party[0].build.level==1 and b.boss_count==1 and b.squads[0].has("trail_index"),"time does not gate tutorial by itself")
	_check(b.squads.back().members.slice(1).map(func(u): return u.kind)==[C.COURSER,C.COURSER,C.PRIEST],"first wave regardless of level")
	b.clock = 360
	b._schedule()
	_check(b.squads.back().members.slice(1).map(func(u): return u.kind)==[C.SATYR,C.KOBOLD,C.KHAN],"second wave")
	b.clock = 540
	b._schedule()
	_check(b.boss_count==2 and b.hunts==3 and b.rescues==0 and b.kills==0,"retiring pursuit never rewards")
	return true


func _guard(b: B, code: String) -> Dictionary:
	for u in b.enemies:
		if u.kind==code: return u
	return {}


func _elites() -> bool:
	var b := B.new(683,false,3,B.ROGUE)
	var elite := _guard(b,"Hjai")
	var g: Dictionary = b._by_squad[elite.squad_id]
	_check(elite.captain and not elite.boss and not g.boss and b.boss_count==0,"guard is not a pursuer")
	b._engage(g)
	b._sense()
	_check(g.state=="return" and not g.active,"independent leash")
	b.actors[0].deal(elite,elite.hp,"pure")
	b._sweep()
	_check(b.chests.size()==1 and not b.chests[0].boss and b.captain_kills==1,"normal captain box")
	for u in g.members: b.actors[0].deal(u,u.hp,"pure")
	b._sweep()
	_check(b.rescues==0 and b._reward_count==0 and b.defeated_hunts==0 and b.chests.size()==1,"no pursuit rewards")
	return true


func _actions() -> bool:
	var b := B.new(683,false,3,B.ROGUE)
	b.obstacles.clear()
	b.clock = 6
	for a in b.actors: a.clock = b.clock
	for code in [C.BEAR,C.KHAN,C.SATYR,"U00K","Hjai","Ewar","Ofar","black_dragon"]:
		var u := _guard(b,code)
		var g: Dictionary = b._by_squad[u.squad_id]
		u.pos = b.hero.pos-Vector2.RIGHT*64
		u.item_silence = 0.0
		g.spell_at = 0.0
		b._attacker = u
		_check(AI._prepare(b,u,g,b.hero) and u.cast!="" and u.cast_time>=0.5,"warn before "+code)
		var near: Vector2 = u.aim
		_check(AI.contains(u,near) and not AI.contains(u,near+Vector2.UP*260),"dodgeable locked area")
		b.hero.pos = near+Vector2.UP*260
		var before: float = b.hero.hp
		AI._advance(b,u,u.cast_time)
		_check(b.hero.hp==before,"step out of "+code)
		if code=="Hjai":
			_check(u.channeling and u.cast!="","field channels")
			b.actors[0].stun_enemy(u,1)
			_check(u.cast=="" and u.stun>0,"interrupt freezing field")
		b.hero.pos = B.SPAWN
	var priest: Dictionary = b.enemies.filter(func(u): return u.kind==C.PRIEST and u.captain).front()
	var group: Dictionary = b._by_squad[priest.squad_id]
	var ally: Dictionary = group.members[1]
	ally.hp = 20
	priest.item_silence = 1
	_check(not AI._prepare(b,priest,group,b.hero),"silence prevents heal")
	priest.item_silence = 0
	_check(AI._prepare(b,priest,group,b.hero),"heal starts")
	AI._advance(b,priest,1)
	_check(ally.hp>20,"heal resolves")
	for code in [C.KOBOLD,C.OWL]:
		var u := _guard(b,code)
		AI._aura(u,b._by_squad[u.squad_id])
		_check(u.speed>u.base_speed if code==C.KOBOLD else u.armor>u.base_armor,"camp aura "+code)
	return true


func _immunity() -> bool:
	var b := B.new(683,false,3,B.ROGUE)
	for code in C.ANCIENTS:
		var u := _guard(b,code)
		_check(u.magic_immune and b.actors[0].deal(u,100)==0,"immune to spells")
		_check(b.actors[1].deal(u,100,"physical")>0,"still vulnerable to attacks")
	return true


func _waves() -> bool:
	var b := B.new(683,false,3,B.ROGUE)
	b.party[2].hp = 0
	b._check_party()
	b.clock = 180
	b._schedule()
	var wave: Dictionary = b.squads.back()
	var first: Dictionary = wave.members.front()
	b.actors[0].deal(first,first.hp,"pure")
	b._sweep()
	_check(b.chests.size()==1 and b.chests[0].boss and b._reward_count==0 and b.rescues==0,"captain alone grants no rescue")
	for u in wave.members: b.actors[0].deal(u,u.hp,"pure")
	b._tick(b.DT)
	_check(b.defeated_hunts==1 and b.boss_count==0 and b.rescues==1,"rescue after escorts")
	_check(b.rescue(2) and b.party[2].hp>0 and not b.rescue(2) and b.rescues==0,"only one rescue")
	return true
