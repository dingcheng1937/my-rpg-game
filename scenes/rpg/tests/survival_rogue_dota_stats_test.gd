extends SceneTree
## Verifies DOTA 1 (6.83d) authentic neutral/hero/pursuer stats on a 3-hero
## squad and confirms zero secret-shop restrictions across all 80 recipes.
const B = preload("res://scenes/rpg/survival/battle.gd")
const TeamForge = preload("res://scenes/rpg/survival/team_forge.gd")
const R = B.Rogue
const C = B.Camps
const D683 = C.Creeps683d
const AI = B.CampAI
const Items = B.Items
var checks := 0
var failures := 0


func _check(ok: bool, why: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	push_error(why)


func _initialize() -> void:
	await process_frame
	for test in [_neutrals,_auras,_hero_guards,_pursuers,_unrestricted_crafting,_skill_ranges,_chest_pool]:
		_check(test.call()==true,test.get_method()+" completed")
	print("Survival rogue DOTA stats: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _find_kind(b: B, code: String) -> Dictionary:
	for u in b.enemies:
		if u.get("camp_code","") == code: return u
	return {}


func _neutrals() -> bool:
	var b := B.new(683,false,3,B.ROGUE)
	# Camp 4 & 5 must use 100% authentic DOTA 1 6.83d creep stats on 3-hero squad.
	var camp4: Dictionary = b.squads[3]
	var kobold: Dictionary = camp4.members[0]
	var courser: Dictionary = camp4.members[1]
	_check(kobold.camp_code==C.KOBOLD and kobold.max_hp==400.0 and is_equal_approx(kobold.dmg,11.5) and kobold.base_armor==0.0,"kobold matches 6.83d")
	_check(courser.camp_code==C.COURSER and courser.max_hp==550.0 and is_equal_approx(courser.dmg,19.5) and courser.base_armor==2.0,"centaur courser matches 6.83d")
	var camp5: Dictionary = b.squads[4]
	var bear: Dictionary = camp5.members[0]
	_check(bear.camp_code==C.BEAR and bear.max_hp==950.0 and is_equal_approx(bear.dmg,51.5) and bear.base_armor==4.0 and is_equal_approx(bear.spell_power,150.0),"hellbear matches 6.83d")
	# Map DOTA camps also match 100% original 6.83d values.
	for code in [C.PRIEST,C.KHAN,C.SATYR,C.OWL,"black_dragon","granite_golem"]:
		var u := _find_kind(b,code)
		var ref: Dictionary = D683.CREEPS[code]
		_check(not u.is_empty(),"found "+code)
		_check(u.base_max_hp==ref.hp and is_equal_approx(u.dmg,ref.dmg) and is_equal_approx(u.base_armor,ref.armor),"6.83d stats for "+code)
		_check(u.magic_immune==ref.immune and is_equal_approx(u.period,ref.bat),"6.83d immunity and BAT for "+code)
		if ref.has("spell_power"):
			_check(is_equal_approx(u.spell_power,ref.spell_power),"6.83d spell power for "+code)
	return true


func _auras() -> bool:
	var b := B.new(683,false,3,B.ROGUE)
	# Kobold +12% speed
	var kobold := _find_kind(b,C.KOBOLD)
	AI._aura(kobold,b._by_squad[kobold.squad_id],0.5)
	_check(is_equal_approx(kobold.speed,kobold.base_speed*1.12),"kobold +12% speed aura")
	# Wildkin +3 armor
	var owl := _find_kind(b,C.OWL)
	AI._aura(owl,b._by_squad[owl.squad_id],0.5)
	_check(is_equal_approx(owl.armor,owl.base_armor+3.0),"wildkin +3 armor aura")
	# Satyr +4/s regen
	var satyr := _find_kind(b,C.SATYR)
	satyr.hp = satyr.max_hp-50.0
	AI._aura(satyr,b._by_squad[satyr.squad_id],1.0)
	_check(is_equal_approx(satyr.hp,satyr.max_hp-46.0),"satyr +4/s unholy aura")
	# Black dragon +2 armor + Granite golem +15% max HP aura
	var dragon := _find_kind(b,"black_dragon")
	var golem := _find_kind(b,"granite_golem")
	dragon.pos = golem.pos+Vector2(60,0)
	AI._aura(dragon,b._by_squad[dragon.squad_id],0.5)
	AI._aura(golem,b._by_squad[golem.squad_id],0.5)
	_check(is_equal_approx(dragon.armor,dragon.base_armor+2.0),"black dragon +2 armor aura")
	_check(dragon.max_hp==roundf(2000.0*1.15) and golem.max_hp==roundf(2000.0*1.15),"granite golem +15% max HP aura")
	return true


func _hero_guards() -> bool:
	var b := B.new(683,false,3,B.ROGUE)
	for code in C.HERO_SPELLS:
		var u := _find_kind(b,code)
		_check(not u.is_empty() and u.camp_hero,"hero camp defender exists: "+code)
		var src: Dictionary = B.Rogue.Roster.HEROES[code]
		var naked_hp: float = src.stats.uhpm+19.0*(src.stats.ustr+src.stats.ustp*(u.level-1))
		_check(u.max_hp>=roundf(naked_hp),"hero guard HP >= naked 6.83d HP: "+code)
		_check(u.has("camp_gear") and u.camp_gear.size()>=2,"hero guard wears real 6.83d items: "+code)
		_check(u.camp_resist>=0.25,"hero guard has 6.83d magic resist: "+code)
		_check(u.spell_power>=105.0,"hero guard spell uses authentic 6.83d power: "+code)
	return true


func _pursuers() -> bool:
	var b := B.new(683,false,3,B.ROGUE)
	b.clock = 180.0
	b._schedule()
	var w1: Dictionary = b.squads.back()
	var sf: Dictionary = w1.members[0]
	_check(sf.name=="影魔" and sf.level==8,"wave 1 SF is Lv.8 for 3-hero squad")
	_check(sf.build.souls>=12,"wave 1 SF spawns with authentic Necromastery souls")
	_check(w1.members[1].max_hp==550.0 and w1.members[3].max_hp==450.0,"wave 1 escorts use 100% 6.83d HP")
	b.clock = 360.0
	b._schedule()
	var w2: Dictionary = b.squads.back()
	var lina: Dictionary = w2.members[0]
	_check(lina.name=="火女" and lina.level==12,"wave 2 Lina is Lv.12 for 3-hero squad")
	_check(w2.members[1].max_hp==1100.0 and w2.members[2].max_hp==400.0 and w2.members[3].max_hp==1100.0,"wave 2 escorts use 100% 6.83d HP")
	return true


func _unrestricted_crafting() -> bool:
	var b := B.new(683,false,3,B.ROGUE)
	for h in b.party:
		_check(not h.build.uses_secret_shop,"secret shop disabled for "+h.name)
	# Verify all 13 former secret-stock items and all 80 standard recipes can
	# be quoted and crafted anywhere with zero secret-shop restriction.
	b.loadout.gold = 999999
	for id in Items.SECRET_STOCK:
		var q := TeamForge.quote(b,0,id)
		_check(not q.is_empty() and q.restricted.is_empty() and q.price==Items.price(id),"secret stock unrestricted %d" % id)
	var crafted := 0
	for id in Items.IDS:
		if Items.parts(id).is_empty() or id in Items.REFERENCE: continue
		var q := TeamForge.quote(b,0,id)
		_check(not q.is_empty() and q.restricted.is_empty(),"recipe unrestricted %d" % id)
		crafted += 1
	_check(crafted==80,"all 80 standard recipes unrestricted")
	# Actually craft Sacred Relic + Radiance (134) in the middle of the field.
	var radiance := TeamForge.quote(b,0,134)
	_check(TeamForge.confirm(b,0,radiance,false),"crafted Radiance anywhere from stash/shop")
	_check(b.loadout.bag.any(func(p): return p.item==134),"Radiance delivered to shared stash")
	return true


func _skill_ranges() -> bool:
	var b := B.new(683,false,3,B.ROGUE)
	var s: float = R.SCALE
	var rows: Array = R.rows()
	# 6.83d radii from the extracted map data and Chinese hero tooltips.
	for pair in [[R.CALL,300],[R.HELIX,275],[R.SHRAPNEL,400],[R.BONDS,700],
			[R.ARC,500],[R.STATIC_FIELD,1200],[R.STORM,255],[R.CASK,600],
			[R.WARD,500],[R.INNER_BEAST,900],[R.SHELL,250],[R.POLARITY,410],
			[R.OFFERING,600],[R.ANGEL,600],[R.CULL,900]]:
		_check(is_equal_approx(rows[pair[0]].radius/s,float(pair[1])),
			"6.83d radius %d" % pair[0])
	# 6.83d cast ranges from the same map/tooltip sources (frozen design keeps
	# Fatal Bonds at 900 and Shrapnel at 1800).
	for pair in [[R.SHRAPNEL,1800],[R.BONDS,900],[R.ARC,850],[R.STORM,600],
			[R.CASK,700],[R.SEAL,700],[R.GUSH,700],[R.WARD,350],
			[R.BLOODLUST,600],[R.SHELL,600],[R.OFFERING,1200]]:
		_check(is_equal_approx(rows[pair[0]].reach/s,float(pair[1])),
			"6.83d reach %d" % pair[0])
	# Rank-scaled reach and vacuum radius must match the 6.83d tables at every rank.
	var p = b.actors[0].loadout
	for id in [R.BLINK,R.WORD,R.GRAVE,R.VACUUM,R.ASSASSINATE]:
		for n in range(1,5):
			if id==R.ASSASSINATE and n>3: continue
			p.known[id] = n
			p.sync_skills()
			var reach := roundf(p.skill_rows[id].reach/s)
			var radius := roundf(p.skill_rows[id].radius/s)
			match id:
				R.BLINK: _check(reach==[925,1000,1075,1150][n-1],"Blink reach rank %d" % n)
				R.WORD: _check(reach==[525,600,675,750][n-1],"Word reach rank %d" % n)
				R.GRAVE: _check(reach==[550,700,850,1000][n-1],"Grave reach rank %d" % n)
				R.VACUUM: _check(radius==[250,350,450,550][n-1] and reach==500,"Vacuum rank %d" % n)
				R.ASSASSINATE: _check(reach==[2000,2500,3000][n-1],"Assassinate reach rank %d" % n)
	return true


func _chest_pool() -> bool:
	var items = B.Items
	var pool: Array = items.random_pool([])
	_check(pool.size()>100,"full non-top pool is open")
	for id in items.BOSS_PRIZES:
		_check(not pool.has(id),"top prize %d excluded from random pool" % id)
	for id in [18,107,134]:
		_check(pool.has(id),"cheap and expensive items share one pool %d" % id)
	var rng := RandomNumberGenerator.new()
	rng.seed = 683
	var obtained: Array = []
	var seen := {}
	var repeats := 0
	for chest in 40:
		var cards: Array = items.choices(3,rng,11,obtained,true)
		_check(cards.size()==3 and cards[2] in items.BOSS_PRIZES,"boss prize slot %d" % chest)
		for id in cards.slice(0,2):
			_check(not id in items.BOSS_PRIZES,"non-top slot never offers top prize %d" % id)
			if seen.has(id): repeats += 1
			seen[id] = true
		obtained.append_array(cards.slice(0,2))
	_check(repeats==0,"no non-top repeats before pool exhaustion")
	# Everything in the full pool can be offered even from a tier-0 chest.
	var low_pool := {}
	for chest in 200:
		for id in items.choices(0,rng,1,[],true): low_pool[id] = true
	_check(low_pool.size()>=pool.size()-2 and low_pool.has(18) \
			and low_pool.keys().any(func(id): return items.price(id)>2250),
			"low-grade chest draws the entire non-top pool regardless of price")
	# Late boss prize slot can repeat even when all prizes are already owned.
	var late: Array = items.choices(3,rng,16,items.BOSS_PRIZES,true)
	_check(late[2] in items.BOSS_PRIZES,"prize slot remains repeatable")
	# End-to-end: claimed non-top items are excluded from later rogue chests.
	var b := B.new(683,false,3,B.ROGUE)
	b.chests.clear()
	var chest_a := {"id":9001,"tier":3,"level":11,"boss":true,"pos":b.hero.pos}
	b.chests.append(chest_a)
	var opened: Dictionary = b.loot.open(b,b.current(),chest_a.id)
	_check(not opened.is_empty() and opened.cards.size()==3,"rogue chest opens with full pool")
	var first: int = opened.cards[0]
	_check(not b.loot.claim(b,0).is_empty() and b.loot.acquired.has(first),
		"claimed item recorded for run-wide dedup")
	var chest_b := {"id":9002,"tier":3,"level":11,"boss":true,"pos":b.hero.pos}
	b.chests.append(chest_b)
	var next: Dictionary = b.loot.open(b,b.current(),chest_b.id)
	_check(not next.is_empty() and not next.cards.slice(0,2).has(first),
		"obtained non-top item does not reappear in next chest")
	return true
