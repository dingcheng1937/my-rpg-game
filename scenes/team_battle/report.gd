extends RefCounted
## Only store values, never live combatants, so a new battle cannot mutate its comparison.
const TITLE := ["我方胜利","敌方胜利","双方战平"]
const SIDES := ["我方","敌方"]

static func collect(battle, team, history: Array) -> Dictionary:
	var hp := [0.0,0.0]
	var survivors := [[],[]]
	for u in battle.units:
		hp[u.team] += u.hp
		if u.hp > 0: survivors[u.team].append(u.name)
	var first := "无人阵亡"
	var first_time := -1.0
	var hit := "未发生击杀"
	var focus := {}
	if not battle.deaths.is_empty():
		var loss: Dictionary = battle.deaths.front()
		first_time = loss.time_us / 1000000.0
		var victims := PackedStringArray()
		for d in battle.deaths:
			var victim: Dictionary = battle.units[d.id]
			if d.time_us == loss.time_us:
				victims.append(SIDES[victim.team]+victim.name)
			if focus.is_empty() or (victim.hero and not battle.units[focus.id].hero): focus = d
		first = "%.2f 秒   %s" % [first_time, "、".join(victims.slice(0,2))]
		if victims.size()>2: first += " 等%d人" % victims.size()
		var killer: Dictionary = battle.units[focus.actor]
		hit = "%.2f 秒   %s%s · %s → %s" % [focus.time_us/1000000.0,SIDES[killer.team],killer.name,focus.skill,battle.units[focus.id].name]
	var orders := []
	for ev in history:
		if ev.skill == battle.SWAP_SKILL:
			orders.append({"time":ev.time_us/1000000.0,"log":ev.log})
	return {"winner":battle.winner,"time":battle.elapsed(),"actions":battle.actions,
		"alive":[battle.alive(0),battle.alive(1)],"hp":hp,"survivors":survivors,
		"first":first,"first_time":first_time,"key_hit":hit,"orders":orders,"swaps":battle.swaps,
		"heals":battle.heals.duplicate(),"casts":battle.casts.duplicate(),"setup":team.snapshot()}

static func changes(current: Dictionary, prior: Dictionary, book: Dictionary) -> String:
	if prior.is_empty(): return "首局已记录"
	var before: Dictionary = prior.setup
	var after: Dictionary = current.setup
	if before.key != after.key: return "新挑战"
	var changed := PackedStringArray()
	var names := []
	for id in before.roster.size():
		if before.roster[id] != after.roster[id]:
			names.append(book[before.roster[id]].name+" → "+book[after.roster[id]].name)
	if names.size() == 1: changed.append(names.front())
	elif names.size()>1: changed.append("更换 %d 人" % names.size())
	if before.slots != after.slots: changed.append("调整布阵")
	if current.orders != prior.orders: changed.append("换位指令变化")
	return "相同阵容与指令" if changed.is_empty() else "  ·  ".join(changed)
