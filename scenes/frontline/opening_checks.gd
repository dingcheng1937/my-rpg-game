extends RefCounted
## Independent 60 Hz demonstrations for the in-game comparison panel.
## These fixtures never mutate a running match or consume its RNG.
const Opening := preload("res://scenes/frontline/first_wave.gd")
const Gear := preload("res://scenes/frontline/shop.gd")
const STEP := 1.0/60.0


class RangeTest extends Opening:
	var dodge := false

	func _init(id: String) -> void:
		super(id,1)
		hero.pos = Vector2(540,405)
		hero.dir = Vector2.RIGHT
		hero.timer = 60.0
		hero.regen = 0
		rival.pos = hero.pos + Vector2.RIGHT * 450.0 * SCALE
		rival.max_hp = 1200.0
		rival.hp = 1200.0
		rival.hp_regen = 0
		rival.dir = Vector2.UP
		start()

	func _unit_step(_u: Dictionary, _dt: float) -> void:
		pass

	func _rival_step(dt: float) -> void:
		if dodge: _walk(rival,Vector2(671,250),dt)

	func advance(count: int) -> void:
		for n in count: step(TICK)


static func run() -> Array:
	var rows := []
	var b := RangeTest.new("wind_hunter")
	b.hero.ranks[0] = 4
	var mp: float = b.hero.mp
	var hits := []
	for i in 3:
		var hp: float = b.rival.hp
		b.cast(i,Vector2.LEFT)
		b.advance(41)
		hits.append(hp-b.rival.hp)
	rows.append(["影压  ·  三段重叠","243.75 × 3", "%.2f + %.2f + %.2f" % hits, hits == [243.75,243.75,243.75]])
	rows.append(["影压  ·  消耗与冷却","225 蓝，三段独立","%d 蓝，%d 段冷却" % [roundi(mp-b.hero.mp),b.cooldowns.filter(func(t): return t>0).size()],
			is_equal_approx(mp-b.hero.mp,225.0) and b.cooldowns[0]>0 and b.cooldowns[0]<b.cooldowns[1] and b.cooldowns[1]<b.cooldowns[2]])
	for test in ["cancel","hit","dodge"]:
		b = RangeTest.new("ninja_mage")
		b.learn(1)
		b.hero.regen = 0
		mp = b.hero.mp
		b.cast(1,b.center(b.rival))
		b.dodge = test == "dodge"
		if test == "cancel":
			b.advance(26)
			b.stop()
			b.advance(33)
			rows.append(["光击阵  ·  出手前按 S","0 蓝，0 秒冷却","%d 蓝，%d 秒冷却" % [roundi(mp-b.hero.mp),ceili(b.cooldowns[1])],
					b.hero.mp == mp and b.cooldowns[1] == 0 and b.rival.hp == 1200])
			continue
		b.advance(27)
		var released: bool = is_equal_approx(mp-b.hero.mp,100.0) and b.cooldowns[1] == 7.0
		b.stop()
		b.advance(29)
		var waiting: bool = b.rival.hp == 1200.0
		b.advance(1)
		var amount := roundi(1200.0-b.rival.hp)
		var hit: bool = test == "hit"
		rows.append(["光击阵  ·  "+("原地等待" if hit else "侧移出圈"),"90 伤，晕 1.6 秒" if hit else "0 伤，无眩晕",
				"%d 伤，晕 %.1f 秒" % [amount,b.rival.stun],released and waiting and amount == (90 if hit else 0) and is_equal_approx(b.rival.stun,1.6 if hit else 0.0)])
	b = RangeTest.new("ninja_mage")
	b.hero.ranks[3] = 3
	b.rival.immune = 6
	b.hero.level = 16
	b._refresh_stats(b.hero)
	b.hero.regen = 0
	var mana: float = b.hero.mp
	var rejected := not b.cast(3,b.center(b.rival))
	rows.append(["神灭斩  ·  魔免","拒绝施法","拒绝施法" if rejected else "已施法",rejected and b.hero.mp == mana])
	b.inventory.append(Gear.SCEPTER)
	b._refresh_stats(b.hero)
	b.hero.regen = 0
	mana = b.hero.mp
	b.cast(3,b.center(b.rival))
	b.advance(27)
	rows.append(["神杖  ·  穿透魔免","640 蓝，剩 250 血","%d 蓝，剩 %d 血" % [roundi(mana-b.hero.mp),roundi(b.rival.hp)],is_equal_approx(mana-b.hero.mp,640) and b.rival.hp == 250])
	return rows


static func lane() -> Array:
	var rows := []
	# Resolve deaths through the same reward and soul callbacks as a live match.
	for deny in [false,true]:
		var b := RangeTest.new("wind_hunter")
		b.learn(1)
		var check := []
		for u in b.units:
			if u.team != 1 or u.kind not in b.LANE_UNITS: continue
			u.pos = b.hero.pos + Vector2.RIGHT*450*b.SCALE
			if deny and check.is_empty():
				u.hp = 275
				check.append(b.can_deny(b.rival,u))
				u.hp = 274
				check.append(b.can_deny(b.rival,u))
				b._damage(b.rival,u,99999)
			else:
				b._damage(b.hero,u,99999)
		var earned: int = b.records[0].xp
		if not deny:
			rows.append(["完整一波","227 经验，升 2 级","%d 经验，%d 级" % [earned,b.hero.level],earned==227 and b.hero.level==2 and b.xp==27])
			continue
		rows.append(["反补一名近战兵","185 经验，仍 1 级","%d 经验，%d 级" % [earned,b.hero.level],earned==185 and b.hero.level==1])
		for u in b.units:
			if u.kind=="outrunner": b._damage(b.rival,u,99999)
		earned = b.records[0].xp
		rows.append(["再平分先行者","205 经验，升 2 级","%d 经验，%d 级" % [earned,b.hero.level],earned==205 and b.hero.level==2 and b.rival_xp==20])
		rows.append(["近战兵 275 / 274 血","不可反补 / 可反补","%s / %s" % ["可反补" if check[0] else "不可反补","可反补" if check[1] else "不可反补"],check==[false,true]])
		var before: int = b.hero.souls
		b.advance(60)
		rows.append(["影魔  ·  三次正补","在途 0 魂，到达 3 魂","在途 %d 魂，到达 %d 魂" % [before,b.hero.souls],before==0 and b.hero.souls==3])
		for u in b.units:
			if u.kind=="khan": b._damage(b.hero,u,99999)
		rows.append(["平分半人马可汗","各 59 经验","我方 %d，对方 %d" % [b.records[0].xp-earned,b.rival_xp-20],b.records[0].xp-earned==59 and b.rival_xp==79])
	var sim := Opening.new()
	sim.start()
	for tick in 1801: sim.step(STEP)
	rows.append(["30 秒后","仍是第 1 波","第 %d 波" % sim.wave,sim.wave==1 and not sim.siege_pending and not sim.rival_siege_pending])
	return rows
