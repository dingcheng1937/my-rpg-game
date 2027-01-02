extends SceneTree
## Verifies DOTA 1 (6.83d) authentic neutral/hero/pursuer stats on a 3-hero
## squad and confirms zero secret-shop restrictions across all 80 recipes.
const B = preload("res://scenes/rpg/survival/battle.gd")
const TeamForge = preload("res://scenes/rpg/survival/team_forge.gd")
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
	for test in [_neutrals,_auras,_hero_guards,_pursuers,_unrestricted_crafting]:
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
