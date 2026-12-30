extends SceneTree
## Run with --headless --script res://scenes/auto_battle/tests/battle_test.gd
const Battle = preload("res://scenes/auto_battle/battle.gd")
const Main = preload("res://scenes/auto_battle/main.gd")
const SAMPLE := [["ranger", "mage"], ["vanguard"], ["guard"], ["healer", "sniper"]]
var checks := 0
var failures := 0


func _initialize() -> void:
	await process_frame
	var music := root.get_node_or_null("/root/SoundManager/Music") as AudioStreamPlayer
	if music: music.stop()
	for test in [_timing, _placement, _fill, _blocked, _skills, _healing, _simultaneous, _outcomes, _replay,
			_forecast, _rescue, _swap_limits, _swap_replay]:
		_check(test.call() == true, "%s completed" % test.get_method())
	await create_timer(0.45).timeout
	print("Realtime simulation: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + label)


func _by(events: Array, id: int) -> Array:
	return events.filter(func(e: Dictionary) -> bool: return e.actor == id)


func _army(rows: int) -> Array:
	var formation := [[], [], [], []]
	for i in rows:
		formation[0].append("ranger" if i % 2 == 0 else "mage")
		formation[1].append("vanguard")
		formation[2].append("guard")
		formation[3].append("healer" if i % 2 == 0 else "sniper")
	return formation


func _timing() -> bool:
	var b := Battle.new()
	for size in [1, 5, 9]:
		var line := [[], [], [], []]
		for i in size:
			line[0].append("ranger")
			line[2].append("guard")
		b.setup(line, false)
		_check(b.row_count() == size, "logical rows %d" % size)
		_check(b.advance(1.14).is_empty() and b.actions == 0, "first interval")
		var hit := b.advance(0.01)
		_check(hit.size() == size and hit[0].time_us == 1145161, "first hit time")
		hit.append_array(b.advance(3.85))
		_check(b.now_us == 5_000_000 and _by(hit,0).size() == 4, "ranger attacks four times")
		_check(_by(hit,size).size() == 2 and b.actions == 6*size, "shield attacks twice")
		_check(hit[size].time_us == 1800000, "shield own clock")
		_check(b.advance(-1.0).is_empty() and b.now_us == 5_000_000, "no backwards time")
		print("%d lanes / 5 s: ranger %d, guard %d" % [size,_by(hit,0).size(),_by(hit,size).size()])
	b.setup(SAMPLE)
	_check(b.step().size() == 1 and b.now_us == 1145161, "step snapshots one timestamp")
	_check(b.step()[0].actor == 2 and b.step()[0].actor == 1, "close timestamps remain distinct")
	return true


func _placement() -> bool:
	var b := Battle.new()
	for swapped in [false, true]:
		var formation := SAMPLE.duplicate(true)
		if swapped: formation[3].reverse()
		b.setup(formation, false)
		var first := b.advance(1.5)
		_check(first[0].skill == "普攻" and first[0].targets == [3], "first row shield")
		var target: Dictionary = b.units[_by(first, 1)[0].targets[0]]
		_check(target.kind == ("healer" if swapped else "sniper"), "swap changes mage target")
		_check(target.row == 1 and target.hp < target.max_hp, "exposed rear")
		_check(b.units[4].hp == b.units[4].max_hp, "front protects own row")
	b.setup([["ranger", "ranger", "ranger"], [], ["guard", "guard"], []], false)
	_check(b.step()[2].targets == [4], "overflow selects last occupied opposing row")
	return true


func _fill() -> bool:
	var b := Battle.new()
	b.setup([["ranger"], [], ["guard", "guard"], ["healer", "sniper"]], false)
	b.units[1].hp = 1
	var hit: Dictionary = b.step()[0]
	_check(hit.actor == 0 and hit.targets == [1] and hit.amounts == [1], "no overkill")
	_check(b.units[1].hp == 0 and b.units[2].row == 0, "next guard fills vacancy")
	_check(b.units[3].row == 0 and b.units[4].row == 1, "other column unchanged")
	_check(b.step()[0].actor == 2, "dead actors skipped, replacement keeps original timer")
	_check(_by(b.advance(0.5),0)[0].targets == [2], "replacement protects rear")
	b.setup(_army(5), false)
	for id in [10,12,14]: b.units[id].hp = 1
	var hits := b.step()
	_check(hits.size() == 3 and hits[2].targets == [14], "locks initial rows for simultaneous hits")
	_check(b.units[11].row == 0 and b.units[13].row == 1, "multiple gaps compact stably")
	_check(b.units[13].old_row == 3 and b.units[13].moved_us == b.now_us, "motion metadata")
	_check(b.alive(1) == 7 and b.row_count() == 5, "rows retained across asymmetric casualties")
	return true


func _blocked() -> bool:
	var b := Battle.new()
	b.setup([["vanguard"], ["guard"], ["sniper"], []])
	b.units[1].hp = 1
	var blocked: Dictionary = b.step()[0]
	_check(blocked.skill == "等待" and blocked.targets.is_empty(), "rear melee blocked")
	_check(b.units[0].ready_us == 0 and b.units[0].mp == b.units[0].max_mp, "blocked cast free")
	b.step()
	_check(b.step()[0].targets == [1], "sniper removes front")
	var freed: Dictionary = b.step()[0]
	_check(freed.targets == [2] and freed.skill == "弧光斩", "rear melee uses next deadline")
	return true


func _skills() -> bool:
	var b := Battle.new()
	b.setup(SAMPLE)
	var first := b.advance(2.05)
	var arrow: Dictionary = first[0]
	_check(arrow.skill == "穿林箭" and arrow.targets == [3,4], "pierce in one row")
	_check(arrow.amounts.size() == 2 and arrow.amounts[0] < arrow.amounts[1], "armor per target")
	for id in [1,2,3,5]:
		var ev: Dictionary = _by(first, id)[0]
		_check(ev.skill == b.units[id].skill and ev.targets.size() == 1, "signature skill %d" % id)
	_check(b.units[1].cooldown == 8.5 and b.units[2].cooldown == 6.0, "hero skill book")
	_check(b.units[3].cooldown == 11.0 and b.units[5].cooldown == 11.0, "enemy skill intervals")
	for n in [1,5]:
		b.setup(_army(n))
		for u in b.units:
			u.max_hp = 5000
			u.hp = 5000
		var ranger: Dictionary = b.units[0]
		var shots := _by(b.advance(7.15),0)
		_check(shots.size() == 6 and shots[0].skill == "穿林箭", "one cast then five basics")
		for i in range(1,6): _check(shots[i].skill == "普攻","cooling shot %d" % i)
		_check(ranger.ready_us == 7145161 and ranger.ready_us < b.now_us, "ready but waiting")
		var next := _by(b.advance(0.87),0)
		_check(next.size() == 1 and next[0].time_us == 8016127 and next[0].skill == "穿林箭",
			"replaces precisely one normal attack")
		_check(ranger.mp == ranger.max_mp - 2*ranger.cost, "charge once per cast")
		ranger.mp = 0
		ranger.ready_us = 0
		_check(_by(b.advance(1.2),0)[0].skill == "普攻" and ranger.mp == 0, "out of mana")
	return true


func _healing() -> bool:
	var b := Battle.new()
	b.setup([["healer"], [], [], ["healer"]])
	var hits := b.step()
	_check(hits.size() == 2 and hits[0].skill == "普攻" and hits[1].skill == "普攻", "both see full HP")
	_check(b.units[0].ready_us == 0 and b.units[1].ready_us == 0, "no healing cooldown wasted")
	var heals := b.step()
	_check(heals[0].amounts[0] == -hits[1].amounts[0] and heals[1].amounts[0] == -hits[0].amounts[0],
		"healing capped to missing health")
	b.setup([["healer"], ["guard"], [], ["healer"]])
	b.units[0].hp = 180
	b.units[1].hp = 200
	var heal: Dictionary = _by(b.advance(2.1),0)[0]
	_check(heal.targets == [1] and heal.amounts[0] < 0, "lowest HP ratio")
	b.setup([["healer"], [], [], ["sniper"]])
	b.units[0].hp = 1
	b.units[0].power = 150
	b.units[1].power = 50
	var trade := b.step()
	_check(trade[0].skill == "治疗" and trade[1].skill == "狙击", "heal and attack in same instant")
	_check(b.units[0].hp == 1 - trade[0].amounts[0] - trade[1].amounts[0] and b.winner == -1, "net survival")
	return true


func _simultaneous() -> bool:
	var b := Battle.new()
	b.setup([[],["guard"],["guard"],[]], false)
	for u in b.units: u.hp = 1
	var trade := b.step()
	_check(trade.size() == 2 and trade[0].time_us == trade[1].time_us, "equal period volley")
	_check(b.winner == 2 and b.row_count() == 0 and b.actions == 2, "mutual elimination")
	b.setup([["ranger","ranger"], [], ["guard"], ["healer"]],false)
	b.units[2].hp = 2
	trade = b.step()
	_check(trade[0].targets == [2] and trade[1].targets == [2], "simultaneous hits do not retarget")
	_check(trade[0].amounts[0]+trade[1].amounts[0] == 2 and b.units[3].hp == b.units[3].max_hp,
		"combined overkill capped")
	return true


func _outcomes() -> bool:
	var b := Battle.new()
	for formation in [SAMPLE, _army(5), _army(9)]:
		b.setup(formation)
		var events := b.advance(500.0)
		_check(b.winner in [0,1] and b.now_us < Battle.LIMIT_US, "elimination before deadline")
		_check(events.size() == b.actions, "all events delivered on long frame")
		var hp := [0,0]
		for u in b.units: hp[u.team] += u.hp
		print("Team of %d: %.6f s, %d actions, winner %d, HP %s" % [
			formation[0].size()+formation[1].size(),b.elapsed(),b.actions,b.winner,hp])
	var end := b.now_us
	_check(b.step().is_empty() and b.advance(1.0).is_empty() and b.now_us == end, "inert after finish")
	b.setup(SAMPLE)
	_check(b.actions == 0 and b.winner == -1 and b.now_us == 0, "reset counters")
	for u in b.units:
		_check(u.hp == u.max_hp and u.mp == u.max_mp and u.ready_us == 0, "fresh " + u.name)
	for loser in [0,1]:
		b.setup([[],["guard"],["guard"],[]],false)
		b.units[loser].hp = 1
		b.step()
		_check(b.winner == 1 - loser, "team %d loses" % loser)
	b.setup(_army(5),false)
	for u in b.units:
		u.max_hp = 1000000
		u.hp = u.max_hp
	b.advance(179.999999)
	_check(b.now_us == Battle.LIMIT_US-1 and b.actions > 500 and b.winner == -1, "no 500-action cap")
	b.advance(2.0)
	_check(b.winner == 2 and b.now_us == Battle.LIMIT_US, "180s clock cap")
	b.setup([[],["guard"],["guard"],[]],false)
	b.units[0].next_us = Battle.LIMIT_US
	b.units[1].next_us = Battle.LIMIT_US
	b.units[1].hp = 1
	b.step()
	_check(b.winner == 0, "elimination at exact timeout resolves first")
	return true


func _forecast() -> bool:
	var b := Battle.new()
	b.setup(SAMPLE)
	var u: Dictionary = b.units[0]
	var before := b.units.duplicate(true)
	for i in 5:
		var action := b.next_action(u)
		_check(action.targets == [3,4] and action.skill == "穿林箭", "piercing arrow preview")
	_check(before == b.units and b.actions == 0 and b.now_us == 0, "inspection never spends mana or time")
	b.step()
	_check(b.next_action(u).skill == "普攻", "cooldown selects normal attack")
	b.advance(5.8)
	_check(u.ready_us > b.now_us and b.next_action(u).skill == "穿林箭", "ready on next action")
	b.setup([["healer","guard"], ["guard","guard"], ["sniper","sniper"], []])
	_check(b.next_action(b.units[0]).skill == "普攻", "healer defaults to attack")
	b.units[3].hp = 1
	_check(b.next_action(b.units[0]).targets == [3], "healer preview sees low ally")
	_check(b.next_action(b.units[1]).targets.is_empty(), "blocked intent visible")
	b.setup([["healer"], ["guard"], ["sniper"], []])
	b.units[1].hp = 1
	b.units[0].power = 140
	b.units[2].power = 100
	b.units[1].next_us = 3*Battle.SECOND
	var risk := b.next_threat(b.units[1])
	_check(risk.damage==85 and risk.heal==140 and not risk.lethal, "simultaneous healer counted in inspection")
	var view := b.preview_swap(1,0)
	_check(view.time_us == 2050000 and view.before[0].hp == 56, "projection combines simultaneous heal and hit")
	_check(view.after[0].id == 0 and view.after[0].hp == b.units[0].hp - 94, "healer becomes exposed")
	_check(b.units[1].hp == 1 and b.units[0].ready_us == 0, "projection did not commit predicted heal")
	b.setup([[],["guard"],[],["ranger","ranger"]],false)
	b.units[0].hp = 60
	risk = b.next_threat(b.units[0])
	_check(risk.count == 2 and risk.damage == 72 and risk.lethal, "combined volley can be lethal when singles are safe")
	_check(b.actions == 0 and b.units[0].hp==60, "inspection does not apply damage")
	return true


func _rescue() -> bool:
	var b := Battle.new()
	b.setup(Main.LEGION)
	b.advance(5.8)
	_check(b.units[8].hp == 48, "fourth row early alert")
	b.advance(1.4)
	var start := b.units.duplicate(true)
	var order := b.actions
	var prediction := b.preview_swap(8,4)
	_check(prediction.time_us == 7250000 and prediction.before == [{"id":8,"damage":12,"hp":0}], "lethal preview")
	_check(prediction.after == [{"id":4,"damage":57,"hp":290}], "swap preview redirects the exact attack")
	_check(b.units == start and b.now_us == 7200000 and b.actions == order and b.swaps == 0, "dry run immutable")
	var baseline := Battle.new()
	baseline.setup(Main.LEGION)
	baseline.advance(7.25)
	_check(baseline.units[8].hp == 0 and baseline.units[4].hp == 347, "actual no-swap baseline")
	var move := b.swap_allies(8,4)
	_check(move.actor == 8 and move.targets == [4] and move.row == 3 and move.col == 1, "logged original point")
	_check(move.target_rows == [4] and move.target_cols == [0] and move.time_us == 7200000, "logged destination")
	_check(b.units[8].row == 4 and b.units[8].col == 0 and b.units[4].row == 3 and b.units[4].col == 1, "two slots exchanged")
	_check(b.now_us == 7200000 and b.actions == order and b.swaps == 1, "order takes no attack or time")
	for id in [4,8]:
		for field in ["id","name","hp","mp","ready_us","next_us","interval_us","team"]:
			_check(b.units[id][field] == start[id][field], "swap preserves %d %s" % [id,field])
	_check(b.is_blocked(b.units[8]) and b.next_action(b.units[8]).skill == "等待", "rescued melee covered")
	var attacks := b.step()
	var strike: Dictionary = _by(attacks,13)[0]
	_check(strike.targets == [4] and strike.amounts == [57] and strike.target_cols == [1], "new target takes actual hit")
	_check(b.units[8].hp == 12 and b.units[4].hp == 290 and is_equal_approx(b.swap_remaining(),5.95), "both survive")
	b.advance(0.77)
	_check(b.units[8].hp == 12 and b.units[3].hp == 196, "later arrow pierces original row")
	b.advance(180)
	print("Rescue: 7.25 s: guard 12, sniper 290. Final %.6f s, %d actions, winner %d" % [b.elapsed(),b.actions,b.winner])
	_check(b.winner != -1 and not b.can_grab(4) and b.swap_allies(8,4).is_empty(), "no action after battle")
	return true


func _swap_limits() -> bool:
	var b := Battle.new()
	b.setup(SAMPLE,false)
	for pair in [[-1,2],[0,6],[2,2],[2,3],[3,4],[3,0]]:
		_check(b.swap_allies(pair[0],pair[1]).is_empty() and b.swap_remaining()==0, "invalid swap costs nothing")
	for unit in b.units:
		unit.hp = 8000
		unit.max_hp = 8000
	_check(not b.swap_allies(0,1).is_empty() and b.swap_remaining()==6, "opens ready, same-column swap with unit skills off")
	b.advance(5.999999)
	_check(not b.can_swap(1,2) and b.preview_swap(1,2).is_empty() and b.swap_allies(1,2).is_empty(), "global lock through last microsecond")
	b.advance(0.000001)
	_check(b.can_swap(1,2) and not b.swap_allies(1,2).is_empty() and b.swaps==2, "exact ready boundary")
	b.setup(SAMPLE)
	_check(b.swaps==0 and b.can_grab(2) and b.units[0].row==0, "restart clears order and cooldown")
	b.units[2].hp = 1
	b.advance(1.8)
	_check(b.units[2].hp==0 and not b.can_swap(0,2), "fallen ally cannot swap")
	_check(not b.swap_allies(0,1).is_empty() and b.next_action(b.units[3]).targets==[1], "swap after casualties")
	b.setup([["ranger","ranger","ranger"], [], ["guard"], []])
	var quiet := b.preview_swap(1,2)
	_check(quiet.before.is_empty() and quiet.after.is_empty(), "no invented damage for unthreatened pair")
	return true


func _swap_replay() -> bool:
	var b := Battle.new()
	var reference: Array = []
	for fps in [15,30,60,144]:
		for speed in [0.5,1,2,4]:
			b.setup(Main.LEGION)
			var events := []
			while b.now_us < 7200000:
				events.append_array(b.advance(minf(float(speed)/fps,(7200000-b.now_us)/1000000.0)))
			events.append(b.swap_allies(8,4))
			while b.winner == -1:
				events.append_array(b.advance(float(speed)/fps))
			if reference.is_empty(): reference = events
			_check(events == reference, "same swap across %d fps / %s speed" % [fps,speed])
	return true


func _replay() -> bool:
	var b := Battle.new()
	b.setup(_army(5))
	var reference := b.advance(181)
	var time := b.now_us
	for fps in [15,30,60,144]:
		for speed in [0.5,1,2,4]:
			b.setup(_army(5))
			var events := []
			while b.winner == -1: events.append_array(b.advance(float(speed)/fps))
			_check(events == reference and time == b.now_us, "%d fps at %sx replay" % [fps,speed])
	b.setup(_army(5))
	var stepped := []
	while b.winner == -1: stepped.append_array(b.step())
	_check(stepped == reference and time == b.now_us, "single steps match realtime log")
	return true
