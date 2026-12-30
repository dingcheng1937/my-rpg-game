extends SceneTree
## Godot --headless --path . --script res://scenes/adventure/tests/balance_test.gd
const Balance = preload("res://scenes/adventure/balance.gd")
const Run = preload("res://scenes/adventure/loadout.gd")
const Battle = preload("res://scenes/adventure/battle.gd")
const Hunt = preload("res://scenes/hunt/loadout.gd")
const Groups = preload("res://scenes/hunt/squads.gd")
var checks := 0
var failures := 0


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)


func _initialize() -> void:
	await preload("res://tools/wave_trial/headless.gd").silence(self)
	var config := Balance.new()
	var errors := config.read_tables()
	_check(errors.is_empty(), "\n".join(errors))
	if errors.is_empty():
		_check_draft(config)
		_check(_characters(config), "角色与装备测试未完成")
		_check(_enemies(config), "怪物测试未完成")
		_check(_combat(config), "战斗接入测试未完成")
		_check(_validation(config), "校验测试未完成")
	print("Adventure balance: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _check_draft(config: Balance) -> void:
	var adventure := Run.new(config)
	var hunt := Hunt.new()
	for run in [adventure, hunt]:
		run.start_build(0, 127)
		run.gain_xp(run.Lane.EXPERIENCE.total_xp[1])
	_check(adventure.draft_skills() == hunt.draft_skills() and not adventure.reroll_skill(0)
		and adventure.rerolls_left == 0, "冒险沿用追猎首轮发牌并禁用换牌")


func _characters(config: Balance) -> bool:
	var run := Run.new(config)
	var hunt := Hunt.new()
	_check(run.balance == config, "使用传入的数值表")
	run.start_build(0, 18)
	hunt.start_build(0, 18)
	# Keep this test valid after editing the designer's numbers.
	for index in [0, 1, 2, 0]:
		hunt.set_hero(index)
		var baseline := hunt.base.duplicate(true)
		run.set_hero(index)
		var bonus: Dictionary = config._tables.heroes[Balance.HEROES[index]]
		_check(is_equal_approx(run.stats.max_hp, hunt.stats.max_hp + bonus.hp_bonus), "切换英雄生命值")
		_check(is_equal_approx(run.stats.dmg, hunt.stats.dmg + bonus.attack_bonus), "切换英雄攻击力")
		_check(run.slots == hunt.slots and hunt.base == baseline, "沿用初始技能，不修改追猎角色")
	run.gain_xp(600)
	hunt.gain_xp(600)
	_check(run.level == hunt.level and run.stats.max_mp == hunt.stats.max_mp, "原版成长公式")
	# Compare gear on identical base stats. Some items also grant a percentage
	# of the holder's base attack.
	hunt.base = run.base.duplicate()
	hunt.sync_skills()
	for id in config._tables.items:
		var bonus: Dictionary = config._tables.items[id]
		var before := run.stats.duplicate()
		var preview := run.stats_for([id, id, -1, -1, -1, -1])
		var regular := hunt.stats_for([id, id, -1, -1, -1, -1])
		_check(is_equal_approx(preview.max_hp - before.max_hp,
			regular.max_hp - hunt.stats.max_hp + 2 * bonus.hp_bonus), "装备生命叠加")
		_check(is_equal_approx(preview.dmg - before.dmg,
			regular.dmg - hunt.stats.dmg + 2 * bonus.attack_bonus), "装备攻击叠加")
		_check(run.stats == before and run.claim(id, 0) and run.claim(id, 1), "预览不修改实际装备")
		_check(run.stats == preview, "装备后与预览一致")
		_check(run.unequip(0) and run.unequip(1) and run.stats == before, "移入背包移除加成")
	for id in config._tables.skills:
		for cost in Balance.Book.ALL[id].cost:
			_check(config.skill_cost(id, cost) == roundi(cost * config._tables.skills[id].mana_scale),
				"按各等级原始耗蓝换算")
	_check(config.skill_cost(-1, 0) == 0, "空技能槽")
	return true


func _enemies(config: Balance) -> bool:
	for role in Balance.Encounters.NAMES:
		var factor: Dictionary = config._tables.enemies[role]
		var enemy := Groups.stats(role, 5, true)
		enemy.kind = role
		var original := enemy.duplicate()
		config.tune_enemy(enemy)
		_check(is_equal_approx(enemy.max_hp, original.max_hp * factor.hp_scale)
			and enemy.hp == enemy.max_hp, "满血生成 " + role)
		_check(is_equal_approx(enemy.dmg, original.dmg * factor.damage_scale)
			and is_equal_approx(enemy.spell_power, original.spell_power * factor.damage_scale),
			"普通攻击和技能强度 " + role)
		_check(enemy.period == original.period and enemy.armor == original.armor, "保留原版攻速和护甲")
	return true


func _combat(config: Balance) -> bool:
	var map := Battle.Scenario.new()
	map.landmarks = {"spawn":{"pos":Vector2(400,400)}, "shop":{"pos":Vector2(800,400)},
		"boss":{"pos":Vector2(1600,400),"title":"守关者"}}
	map.sites = {"camp":{"id":"camp","kind":"camp","pos":Vector2(1100,400),"level":1,"lineup":"G"}}
	var run := Run.new(config)
	run.start_build(0, 7)
	var battle := Battle.new(run, map, 7)
	var guard: Dictionary = battle.adventure.camps.camp.members[0]
	var factor: Dictionary = config._tables.enemies.guard
	_check(is_equal_approx(guard.max_hp, Groups.stats("guard", 1, true).max_hp * factor.hp_scale),
		"营地创建时只应用一次倍率")
	var id: int = run.slots[0]
	var expected := config.skill_cost(id, Balance.Book.ALL[id].cost[0])
	_check(battle.cost(0) == expected, "战斗使用地图法力消耗")
	_check(run.assign_skill(id, 2, true), "技能换至 E")
	battle.skill_changed()
	_check(battle.cost(2) == expected and battle.cost(0) == 0, "技能换键保留耗蓝")
	run.gold = 10000
	_check(battle.exploration.shop_found and not run.at_secret_shop(), "看到店铺仍需靠近才可购买")
	_check(run.quote(140).restricted == [61,61,31] and not run.buy(156) and run.gold == 10000,
		"冒险保留多级配方和重复材料的到店限制")
	_check(run.claim(51,1,true) and run.resale(1,true) == 240, "宝箱材料按一折出售")
	_check(not run.buy(130,true,true) and run.gear[1] == 51 and run.gold == 10000,
		"确认消耗已穿戴材料不能绕过到店限制")
	battle.hero.pos = battle.exploration.shop
	battle.exploration.update(battle)
	_check(run.at_secret_shop() and run.buy(60) and run.gold == 6200, "到店补购圣者遗物")
	battle.hero.pos = battle.spawn_point
	battle.exploration.update(battle)
	_check(not run.at_secret_shop() and run.forge(130,true,true) and run.gear[1] == 130, "材料齐备可在野外合成圣剑")
	_check(run.resale(1,true) == 2140, "宝箱刀锋一折加上购入遗物五折")
	return true


func _validation(config: Balance) -> bool:
	var previous := config._tables.duplicate(true)
	_check(config.read_tables("res://design/adventure/missing").size() == 4, "缺表应报错")
	_check(config._tables == previous, "失败后保留上次通过的配置")
	var errors := PackedStringArray()
	var parsed := {"error":"", "line":1, "header":PackedStringArray(Balance.COLUMNS.skills),
		"rows":[
			{"_line":2, "id":"0", "name":"炎潮", "mana_scale":"0.85"},
			{"_line":3, "id":"0", "name":"炎潮", "mana_scale":"1"},
			{"_line":4, "id":"2", "name":"余烬", "mana_scale":"1"},
			{"_line":5, "id":"4", "name":"弧光斩", "mana_scale":"nan"},
			{"_line":6, "id":"8", "name":"炎潮", "mana_scale":"1"},
		]}
	config._validate("skills", parsed, errors)
	_check(errors.size() == 4, "重复编号、被动技能、无效数值和名称错配")
	for line in range(3, 7):
		_check("\n".join(errors).contains("skills.csv:%d " % line), "报错带文件和行号")
	errors.clear()
	parsed.header = PackedStringArray(Balance.COLUMNS.enemies)
	parsed.rows = [{"_line":2, "id":"guard", "hp_scale":"0", "damage_scale":"-1"}]
	config._validate("enemies", parsed, errors)
	var report := "\n".join(errors)
	_check(report.contains("[hp_scale]") and report.contains("[damage_scale]"), "拒绝零血量与负伤害")
	_check(report.contains("缺少 boss"), "缺少必填怪物")
	errors.clear()
	config._validate("items", parsed, errors)
	_check(errors.size() == 1 and errors[0].contains("表头"), "拒绝错误列")
	return true
