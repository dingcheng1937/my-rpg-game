extends SceneTree
## Verify generated data independently of the legacy, seed-based gameplay suite.
const Gen = preload("res://tools/wave_trial/gen_data.gd")
const Battle = preload("res://scenes/wave_trial/battle.gd")
const Data = preload("res://scenes/wave_trial/wave_data.gd")
const Behaviors = preload("res://scenes/wave_trial/skill_behaviors.gd")
const DT := 1.0 / 60.0
const SEED := 4317
var checks := 0
var failures := 0


func _initialize() -> void:
	await preload("res://tools/wave_trial/headless.gd").silence(self)
	_check(Gen.generate(Gen.SOURCE, Gen.OUTPUT, true), "生成物与设计表一致")
	for test in [_legacy, _heroes, _skills, _enemies, _gear, _triggers, _boundaries, _hunter]:
		if test.call() != true: _check(false, "%s 未正常结束" % test.get_method())
	print("Wave data: %d checks, %d failure(s)" % [checks, failures])
	quit(1 if failures else 0)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _legacy() -> bool:
	var h: Dictionary = Data.HEROES.ninja_mage
	_check(Data.RULES.default_hero == "ninja_mage" and h.start_level == 6 and h.bolt_speed == 540, "初始英雄")
	_check(h.base == {"hp":625.0, "mp":559.0, "dmg":57.0, "speed":148.0, "ias":123.0, "spell":1.0,
		"armor":2.3, "leech":0.0, "regen":3.0, "range":290.0}, "术士初始属性")
	_check(h.growth == {"hp":30.0, "mp":40.0, "dmg":3.0, "ias":1.5, "armor":0.2}, "升级成长")
	_check(h.skills == ["tidal_wave","light_seal","crit","thunder"] and h.skill_levels == [3,1,1,1], "技能槽与初始等级")
	var names := ["潮汐波","光阵","暴击","落雷"]
	var powers := [[110,180,250,320],[120,160,200,240],[10,16,22,28],[450,675,950]]
	var costs := [[100,115,130,145],[100,110,120,130],[0,0,0,0],[280,420,680]]
	var cds := [[8.5,8.5,8.5,8.5],[7.0,7.0,7.0,7.0],[0.0,0.0,0.0,0.0],[70.0,60.0,50.0]]
	for i in 4:
		var s: Dictionary = Data.SKILLS[h.skills[i]]
		_check([s.name, s.power, s.cost, s.cd] == [names[i], powers[i], costs[i], cds[i]], "技能数值 " + names[i])
		_check(s.cast_range == [0,300,0,288][i] and s.windup == [0.45,0.45,0.0,0.45][i], "技能射程和前摇 " + names[i])
	_check(Data.SKILLS.thunder.level_req == [1,11,16], "落雷等级门槛")
	var mobs := {
		"mouse":[110,17,69,36,1.55,26,0], "rex":[215,29,53,40,1.65,43,2],
		"dragon":[154,22,47,192,2.25,48,1], "eye":[342,37,41,47,1.85,69,3], "boss":[1950,78,45,62,1.75,320,5],
	}
	var health := {"mouse":[110,160,176,188,200], "rex":[215,324,366,416,460], "dragon":[154,224,256,280,320],
		"eye":[342,396,480,550,605], "boss":[1950,1950,1950,1950,2850]}
	for id in mobs:
		var m: Dictionary = Data.ENEMIES[id]
		var fields := [m.hp, m.dmg, m.speed, m.reach, m.attack_time, m.reward, m.armor]
		for j in fields.size(): _check(fields[j] == mobs[id][j], "%s 原始属性 %d" % [id, j])
		for j in 5: _check(m.hp_by_wave[j] == health[id][j], "%s 第 %d 波血量" % [id, j + 1])
	var waves := [
		["mouse","mouse","rex","mouse","mouse","rex"],
		["mouse","dragon","rex","mouse","dragon","rex","mouse","dragon"],
		["eye","mouse","mouse","rex","dragon","rex","dragon","eye"],
		["dragon","eye","mouse","rex","mouse","eye","rex","dragon","eye","dragon"],
		["boss","rex","mouse","mouse","dragon","rex","eye"],
	]
	for i in waves.size():
		var w: Dictionary = Data.WAVES[i]
		_check(w.enemies == waves[i] and w.name == ["林间伏击","龙群来袭","独眼卫队","古林围猎","赤甲统领"][i], "波次顺序 %d" % i)
		_check(w.hit_scale == [1.0,1.06,1.15,1.35,1.38][i] and w.reinforce == [1.85,1.60,1.40,1.05,1.10][i]
			and w.hard_hp_scale == [1.0,1.06,1.10,1.12,1.15][i], "波次倍率 %d" % i)
	var shop := [
		["短剑","+24 普攻",165,"Items & Weapon/Kunai"], ["疾风靴","+35 攻速 · +18 移速",205,"Items & Weapon/Boot"],
		["守卫甲","+175 生命 · +5 护甲",190,"Items & Weapon/Armor"], ["聚魔环","+180 法力 · 每秒回 4",185,"Items & Weapon/Ring"],
		["赤色吊坠","普攻吸血 15%",235,"Items & Weapon/Amulet"], ["秘法书","法伤 +25% · 法吸 8%",190,"Spell/BookDarkness"],
	]
	for i in shop.size():
		var item: Dictionary = Data.ITEMS[i]
		_check([item.name, item.desc, item.price] == shop[i].slice(0, 3) and item.icon.resource_path.ends_with(shop[i][3] + ".png"), "原商店位置 %d" % i)
	for i in 8:
		_check(Data.BOONS[i].name == ["追风","狩猎","星火","坚壁","泉涌","余烬","汲取","霜痕"][i], "原强化位置 %d" % i)
	_check(Data.RULES.lab_dummy == "eye" and Data.RULES.clear_levels == 3 and Data.RULES.clear_recover == 0.30
		and Data.RULES.clear_cd_refund == 20, "练习场和清波奖励")
	return true


func _heroes() -> bool:
	for id in Data.HEROES:
		var h: Dictionary = Data.HEROES[id]
		var b := Battle.new(false, SEED, 1, id)
		_check(b.hero_id == id and b.hero.level == h.start_level and b.hero.hp == h.base.hp and b.hero.mp == h.base.mp, id + " 开局")
		_check(b.skill_ids == h.skills and b.skills == h.skill_levels and b.skills.size() == 4, id + " 技能槽")
		_check(h.tex.face is Texture2D and h.tex.idle is Texture2D and h.tex.walk is Texture2D and h.tex.attack is Texture2D, id + " 贴图")
		b.start()
		_check(b.phase == "fight", id + " 开战")
		b.phase = "break"
		b.chosen = 0
		b.inventory = [5]
		b.boons = [5]
		b._recalc()
		for bare in [true, false]:
			var preview := Battle.new(false, SEED)
			preview.preview_wave(b, bare)
			_check(preview.hero_id == id and preview.skill_ids == b.skill_ids and preview.triggers.has("on_hit_cdr")
				and preview.triggers.has("spell_leech") != bare, id + " 试打继承英雄和触发效果")
		var lab := Battle.new(true, SEED)
		lab.equip_for_practice(b)
		_check(lab.hero_id == id and lab.hero.hero_id == id and lab.skill_ids == h.skills and lab.triggers == b.triggers, id + " 练习场继承")
	return true


func _skills() -> bool:
	for id in Data.SKILLS:
		var s: Dictionary = Data.SKILLS[id]
		_check(Behaviors.registry.has(s.behavior) and s.icon is Texture2D and (s.sfx == null or s.sfx is AudioStream), id + " 注册和资产")
		for rank in range(1, s.power.size() + 1):
			var b := Battle.new(true, SEED)
			# Exercise every entry, including skills not yet assigned to a hero.
			b.skill_ids = ["tidal_wave", id, "tidal_wave", "tidal_wave"]
			b.skills = [1, rank, 1, 1]
			var dummy: Dictionary = b.units[1]
			dummy.pos = b.center(b.hero) + Vector2(1, Data.ENEMIES[dummy.kind].center_y)
			var point := b.center(dummy)
			var label := "%s 等级 %d" % [id, rank]
			var mana: float = maxf(b.hero.max_mp, b.cost(1))
			b.hero.mp = mana
			b.hero.max_mp = mana
			b.hero.hp = b.hero.max_hp * 0.5
			var hp: float = b.hero.hp
			var p := b.params(1)
			var stat: float = b.hero.get(p.get("stat", ""), 0.0)
			_check(not b.description(1).contains("{") and not b.description(1).contains("}"), label + " 说明模板")
			b.cast(1, point)
			if s.target == "passive":
				_check(b.cast_slot == -1 and b.total_cost == 0, label + " 被动不消耗")
				var rng := RandomNumberGenerator.new()
				rng.seed = SEED
				for roll in 20:
					var expected: float = p.mult if rng.randf() * 100 < b.power(1) else 1.0
					_check(Behaviors.attack_multiplier(b) == expected, label + " 暴击倍率")
				b.stop("hold")
				for frame in 120: b.step(DT)
				_check(b.total_damage > 0, label + " 普攻触发")
				continue
			_check(b.cast_slot == 1, label + " 发起施法")
			b._casting(s.windup + DT)
			_check(b.total_cost == b.cost(1) and b.hero.mp == mana - b.cost(1) and b.cooldowns[1] == b.delay(1), label + " 蓝耗与冷却")
			match s.behavior:
				"self_buff":
					_check(is_equal_approx(b.hero[p.stat], stat + p.amount), label + " 增益生效")
					b._projectiles(p.duration + DT)
					_check(is_equal_approx(b.hero[p.stat], stat) and b.effects.is_empty(), label + " 到期还原")
				"heal":
					_check(is_equal_approx(b.hero.hp, minf(b.hero.max_hp, hp + b.power(1) * b.hero.spell)), label + " 实际回复")
				_:
					b._projectiles(b.effects[0].t + DT)
					var amount := minf(dummy.max_hp, b.power(1) * b.hero.spell * (1.0 - b.test_resist))
					_check(is_equal_approx(b.total_damage, amount) and b.effects.is_empty(), label + " 伤害结算")
					if s.behavior == "area_delayed": _check(dummy.stun == p.stun, label + " 眩晕时长")
	return true


func _enemies() -> bool:
	for id in Data.ENEMIES:
		var stats: Dictionary = Data.ENEMIES[id]
		var b := Battle.new(false, SEED)
		b.units = [b.hero]
		b.pending = [id]
		b._spawn(Vector2(130, 337))
		var mob: Dictionary = b.units[1]
		_check(mob.kind == id and mob.hp == stats.hp_by_wave[0] and b.pick(b.center(mob)) == mob, id + " 生成和选取")
		var origin: Vector2 = mob.pos
		b._mob_step(mob, DT)
		_check(mob.pos.x > origin.x or stats.reach >= origin.distance_to(b.hero.pos), id + " 接近英雄")
		mob.pos = b.hero.pos - Vector2(1, 0)
		b._mob_step(mob, DT)
		b._mob_step(mob, stats.windup + DT)
		_check((not b.bolts.is_empty()) == (stats.attack == "ranged") and mob.timer == stats.recovery, id + " 攻击方式和后摇")
		if stats.attack == "ranged":
			_check(b.bolts[0].speed == stats.bolt_speed, id + " 弹速")
			b._projectiles(1000.0)
		_check(is_equal_approx(b.hero.max_hp - b.hero.hp, mob.dmg / (1.0 + 0.06 * b.hero.armor)), id + " 普攻伤害")
		if stats.ability == "slam":
			mob.ability_wait = 0.0
			b.marks.clear()
			b._mob_step(mob, DT)
			_check(b.marks.size() == 1 and b.marks[0].radius == stats.ability_params.radius and b.marks[0].t == stats.ability_params.telegraph, id + " 重击预警")
			var hp: float = b.hero.hp
			b._projectiles(stats.ability_params.telegraph + DT)
			_check(is_equal_approx(hp - b.hero.hp, stats.ability_params.dmg[1] / (1.0 + 0.06 * b.hero.armor)), id + " 重击伤害")
		var lab := Battle.new(true, SEED, 1, Data.RULES.default_hero, id)
		_check(lab.units[1].kind == id and lab.units[1].armor == 0.0, id + " 可作为固定靶")
	return true


func _gear() -> bool:
	for item in [true, false]:
		var catalog: Array = Data.ITEMS if item else Data.BOONS
		for i in catalog.size():
			var row: Dictionary = catalog[i]
			var b := Battle.new(false, SEED)
			var before := b.hero.duplicate()
			b.phase = "break"
			if item:
				b.coins = row.price * 2
				b.buy(i)
				b.buy(i)
			else:
				b.offer = [i]
				b.choose(0)
			var count := 2 if item else 1
			for stat in row.mods:
				var key: String = "max_" + stat if stat in ["hp","mp"] else stat
				_check(is_equal_approx(b.hero[key], before[key] + row.mods[stat] * count), row.name + " 属性 " + key)
			for key in row.triggers:
				_check(is_equal_approx(b.triggers[key], row.triggers[key] * count), row.name + " 触发 " + key)
			if item:
				b.sell(0)
				b.sell(0)
				_check(b.hero == before and b.triggers.is_empty() and b.coins == row.price * 2, row.name + " 卖出还原")
	return true

func _triggers() -> bool:
	var b := Battle.new(false, SEED)
	b.inventory = [4, 4, 5, 5]
	b.boons = [4, 5, 6, 7]
	b._recalc()
	b.hero.hp = 100.0
	b.hero.mp = 0.0
	b.cooldowns = [2.0, 0.5, 0.0, 3.0]
	var victim: Dictionary = b.units[1]
	b._damage(victim, 40.0)
	_check(b.hero.hp == 116.0 and victim.slow == 2.0 and b.cooldowns == [1.0, 0.0, 0.0, 2.0], "普攻吸血、汲取、霜痕、余烬")
	b._damage(victim, 50.0, 1)
	_check(b.hero.hp == 129.0 and b.cooldowns[0] == 1.0 and b.hero.mp == 0, "叠加法术吸血，法术不触发普攻减冷却")
	b._damage(victim, 1000.0, 3)
	_check(b.hero.mp == 40 and b.coins == 26 and b.kill_count == 1, "击杀回蓝与奖励")
	b._damage(victim, 1000.0, 3)
	_check(b.hero.mp == 40 and b.coins == 26, "不重复结算死亡目标")
	return true


func _boundaries() -> bool:
	var b := Battle.new(false, SEED)
	b.start()
	b.skills = [4,4,4,3]
	b._finish(true)
	_check(b.points == 0, "无技能可升级时不阻止进入下一波")
	b.choose(0)
	b.start()
	_check(b.phase == "fight" and b.wave == 1, "技能全满仍能开战")
	var lab := Battle.new(true, SEED)
	var point := lab.center(lab.units[1])
	lab.cast(3, point)
	lab.units[1].hp = 0.0
	lab.step(DT)
	_check(lab.total_cost == 0 and lab.cast_slot == -1, "前摇中目标消失取消施法")
	return true


func _hunter() -> bool:
	# Spawn in reverse order. A long step must not tunnel or hit a fourth target.
	var b := Battle.new(true, SEED, 1, "wind_hunter", "slime")
	b.units = [b.hero]
	for distance in [360, 285, 210, 135]:
		b.units.append(b._unit("slime", b.hero.pos + Vector2(distance, -8), 5000.0))
	b.cast(0, b.center(b.units[1]))
	b._casting(0.5)
	b._projectiles(1.0)
	_check(b.units[1].hp == 5000.0 and b.total_damage == 495.0, "穿林箭按距离穿透，最多命中三个目标")
	for i in [2,3,4]: _check(b.units[i].hp == 4835.0, "穿林箭命中一次")
	for w in Data.WAVES:
		_check(not w.enemies.has("slime"), "示例敌人不进入原五波")
	var initial: float = b.hero.ias
	b.cast(1, Vector2.ZERO)
	b._casting(0.2)
	b._projectiles(3.0)
	b.cooldowns[1] = 0.0
	b.cast(1, Vector2.ZERO)
	b._casting(0.2)
	b._projectiles(3.0)
	_check(b.hero.ias == initial + 40 and b.effects.size() == 1, "同槽刷新增益，不叠加")
	b._projectiles(2.1)
	_check(b.hero.ias == initial, "刷新后按新时长还原")
	b.hero.hp = 100.0
	b.hero.spell = 1.25
	b.cast(3, Vector2.ZERO)
	b._casting(0.3)
	_check(b.hero.hp == 400.0, "治疗受法伤加成")
	var fight := Battle.new(false, SEED, 1, "wind_hunter")
	fight.start()
	fight.cast(1, Vector2.ZERO)
	fight._casting(0.2)
	fight._finish(true)
	_check(fight.hero.ias == initial + 3 * Data.HEROES.wind_hunter.growth.ias and fight.effects.is_empty(), "增益不带入商店")
	return true
