extends SceneTree
## Static map findings are test fixtures only. The release does not open Warcraft files.
const Battle = preload("res://scenes/frontline/battle.gd")
const Skills = preload("res://scenes/frontline/abilities.gd")
const Shop = preload("res://scenes/frontline/shop.gd")
const PATH := "res://data/dota/reference/6.83d/opendota-683d.json"
var db: Dictionary
var checks := 0
var failures := 0


func _initialize() -> void:
	await process_frame
	var audio := root.get_node_or_null("SoundManager/Music") as AudioStreamPlayer
	if audio: audio.stop()
	for i in 12: await physics_frame
	var data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if not data is Dictionary or not data.has("heroes"):
		push_error("Missing map reference")
		quit(1)
		return
	db = data
	for test in [_stats, _skills, _items, _blades, _waves]:
		_check(test.call() == true, test.get_method() + " completed")
	print("Frontline reference: %d checks, %d failure(s)" % [checks,failures])
	quit(1 if failures else 0)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _stats() -> bool:
	for id in ["Nfir","H004"]:
		var info: Dictionary = db.heroes[id]
		var b := Battle.new("wind_hunter" if id=="Nfir" else "ninja_mage")
		var h := b.hero
		_check(is_equal_approx(h.range,info.range*Skills.SCALE),id+" attack range")
		for level in range(1,26):
			h.level = level
			b._refresh_stats(h)
			var actual := [h.strength,h.agility,h.intelligence]
			for i in 3:
				var pair: Array = info.growth[i]
				_check(actual[i] == floori(float(pair[0])+float(pair[1])*(level-1)),id+" growth at %d" % level)
			_check(h.max_hp == 150+19*h.strength and h.max_mp == 13*h.intelligence,id+" resources")
	return true


func _skills() -> bool:
	var hunter := Skills.make_book("wind_hunter")
	_check(db.gale.spell_ids == ["A0EY","A0FH","A0F0"] and db.abilities.A0FH.base == "ANht","Shadowraze trigger bindings")
	for i in 3:
		_check(hunter[i].spell_id == db.gale.spell_ids[i],"Actual ability at each distance")
		_check(is_equal_approx(hunter[i].reach,db.gale.distance[i]*Skills.SCALE),"Facing range")
		_check(is_equal_approx(hunter[i].radius,db.gale.radius*Skills.SCALE),"Burst radius")
		for level in 4:
			_check(hunter[i].power[level]==db.gale.base+(level+1)*db.gale.per_rank,"Burst damage")
	for row in [["A01F",Skills.MAGE[0]],["A027",Skills.MAGE[1]],["A01P",Skills.MAGE[3]],
			["A0EY",hunter[0]],["A0FH",hunter[1]],["A0F0",hunter[2]],["A29J",hunter[3]]]:
		var fields: Dictionary = db.abilities[row[0]]
		var skill: Dictionary = row[1]
		for i in skill.cd.size():
			_check(skill.cd[i]==fields.Cool[i] and skill.cost[i]==fields.Cost[i],row[0]+" mana / cooldown")
			if row[0] in ["A01F","A027","A01P"]:
				_check(skill.power[i]==fields.DataA[i],row[0]+" power")
				_check(is_equal_approx(skill.reach,fields.Rng[i]*Skills.SCALE),row[0]+" reach")
	for level in 4:
		_check(Skills.SEAL_STUN[level]==db.abilities.A027.HeroDur[level],"Stun")
		_check(Skills.SEAL_DELAY==db.abilities.A027.DataC[level],"Delay after release")
		_check(3+level==-db.abilities.A0FU.DataA[level],"Armor reduction")
		_check(Skills.CHARGE_LIMIT[level]==db.charge_limit[level],"Storage limit")
	_check(Skills.BURN_TIME==db.abilities.A18Z.Dur[0],"Stack duration")
	for i in 3:
		_check(hunter[3].power[i]==db.abilities.A0HG.DataA[i],"Blade power")
		_check(Skills.NOVA_INNER[i]==db.abilities.A0HG.Area[i] and Skills.NOVA_OUTER[i]==db.abilities.A0HG.DataD[i],"Blade width")
		_check(Skills.SCEPTER_COST[i]==db.abilities.A09Z.Cost[i],"Upgraded mana cost")
	return true


func _items() -> bool:
	var ids := ["I02Y","I04C","I04Y","I04J","I04G","I02P","I06H","I06J","I06L","I05V","I05W","I05X"]
	for i in ids.size():
		_check(Shop.ITEMS[18+i].price==db.shop[ids[i]],"Price "+ids[i])
	for result in [24,25,26]:
		var expect := []
		for formula in db.recipes:
			if formula.result!=ids[result-18]: continue
			for input in formula.inputs: expect.append(18+ids.find(input))
		var parts: Array = Shop.ITEMS[result].parts.duplicate()
		parts.sort()
		expect.sort()
		_check(expect==parts,"Ingredient IDs for "+ids[result-18])
		for id in ["ninja_mage","wind_hunter"]:
			var b := Battle.new(id)
			var h := b.hero
			var prior := [h.strength,h.agility,h.intelligence,h.dmg]
			b.coins = Shop.ITEMS[result].price
			for part in parts: _check(b.buy(part),"Purchase ingredient")
			_check(b.coins==0 and b.inventory==[result],"Exactly the listed price")
			var gain := [h.strength-prior[0],h.agility-prior[1],h.intelligence-prior[2]]
			_check(gain==[[6,3,3],[3,6,3],[3,3,6]][result-24],"Assembled stats")
			_check(h.dmg==prior[3]+3+gain[2 if id=="ninja_mage" else 1],"Main attribute attack")
			_check(b.sell(0) and h.dmg==prior[3],"Sale reverses stats")
	return true


func _blades() -> bool:
	var b := Battle.new("wind_hunter")
	b.start()
	var h := b.hero
	h.ranks = [4,4,4,1]
	h.souls = 36
	b._refresh_stats(h)
	b.rival.pos = h.pos + Vector2(150,0)
	var hp: float = b.rival.hp
	b._nova(h,80,h.souls)
	_check(b._effects.size()==18 and b.rival.slow==5 and b.rival.hp==hp,"Debuff first, blades travel")
	for tick in 15: b._spell_step(1.0/60.0)
	_check(b.rival.hp==hp,"Rays cannot deal distant damage early")
	for tick in 75: b._spell_step(1.0/60.0)
	_check(b._effects.is_empty() and b.rival.hp==hp-180,"Three overlapping wave fronts hit once each after resistance")
	b._damage(b.rival,h,999999)
	_check(h.souls==18 and b._effects.size()==9 and b.cooldowns[3]==0,"Death pulse doesn't spend cooldown")
	var other := Battle.new("wind_hunter")
	other.start()
	other.hero.ranks[1] = 1
	other._damage(other.hero,other.rival,999999)
	_check(other.hero.souls==db.hero_charges,"Hero bounty grants 12 charges")
	return true


func _waves() -> bool:
	_check(not Battle.siege_wave(6) and Battle.siege_wave(7) and Battle.siege_wave(14),"Siege timing")
	for entry in [[1,3,1],[35,4,1],[68,5,1],[91,5,2],[101,6,2]]:
		var b := Battle.new()
		b.wave = entry[0]
		var start := b.units.size()
		b._spawn_wave(false)
		for team in 2:
			for i in 2:
				var kind: String = ["melee","ranged"][i]
				var creeps := b.units.slice(start).filter(func(u): return u.team==team and u.kind==kind)
				var hp: int = [550,300][i] + 10 * floori((b.wave-1)/15.0)
				_check(creeps.size()==entry[i+1] and creeps.front().hp==hp,"Wave stats at wave %d" % b.wave)
	return true
