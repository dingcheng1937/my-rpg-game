extends SceneTree
## Continuous 60 Hz runs. No fast-forwarding the clock, preselected drops
## or edits to the draw, rewards, party, equipment or enemy stats.
const Pilot = preload("res://scenes/rpg/tests/rogue_pilot.gd")
const R = Pilot.R
var checks := 0
var failures := 0


func _check(ok: bool, why: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	push_error(why)


func _initialize() -> void:
	await process_frame
	for run in [[3558,3,"counter",2],[6,3,"carry",2],[9,3,"pack",10],[683,1,"pack",10],[3558,6,"counter",10]]:
		_check(_play(run[0],run[1],run[2],run[3]),"completed simulation %s" % [run])
	print("Survival rogue endurance: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _pilot(seed_value: int, count: int, style: String) -> Pilot:
	return Pilot.new(seed_value,count,style)


func _play(seed_value: int, count: int, style: String, rounds: int) -> bool:
	var p := _pilot(seed_value,count,style)
	var b := p.b
	var launched := 0
	var previous := []
	var second := 0.0
	for tick in range(rounds*1000+800):
		if not p.tick(): break
		if b.hunts!=launched:
			launched = b.hunts
			# A pending camp respawn can be appended after the hunt in the
			# same _schedule() tick, so locate the newest departed hunt.
			var wave: Dictionary = {}
			for g in b.squads:
				if g.has("departure") and (wave.is_empty() or g.departure>wave.departure):
					wave = g
			_check(not wave.is_empty(),"hunt wave registered")
			if wave.is_empty(): return false
			var guard: Array = wave.members.slice(1).map(func(u): return u.camp_code)
			_check(absf(wave.departure-b.BOSS_INTERVAL*launched)<0.02,"on schedule")
			_check(guard!=previous and not guard.is_empty(),"DOTA escort rotation")
			previous = guard
			_check(wave.members.front().name==("影魔" if launched%2 else "火女"),"captain alternates")
			_check(wave.members.front().level==b.Camps.Creeps683d.pursuer_level(count,launched),"captain level matches 6.83d schedule")
			_check(wave.members.back().level==5+3*(launched-1),"escort keeps growing")
			_check(b.enemies.all(func(u): return u.has("camp_code") or u.has("hero_id") or u.has("neutral")),"no custom respawns")
			_check(b.squads.size()+b._pending.size()==37+b.boss_count and b.boss_count<=2,"bounded world")
			_check(b._by_id.size()==b.enemies.size() and b._by_squad.size()==b.squads.size(),"consistent camp registry")
			_check(b.members.size()==b.command_units().size() and b.members.size()<=count*6,"no dangling summons")
		if b.defeated_hunts>0 and b.camps.camp_tier==b.defeated_hunts:
			var floor_lv: int = b.camps.min_tier_level(b.defeated_hunts)
			_check(b.squads.all(func(g): return g.boss or g.get("stale",false) or g.level>=floor_lv),"no low-level camps after hunt refresh")
		if b.defeated_hunts==2 and second==0: second = b.clock
		if b.defeated_hunts==rounds:
			_check(p.resolve_rewards(),"claim the last hunt's rescue and draft")
			break
	print(p.report()," · two hunts %.1fs · total switches/deaths/rests %d/%d/%d"%[second,p.switches,p.downs,b.rests])
	_check(b.phase=="fight" and b.hunts==rounds and b.defeated_hunts==rounds and b.boss_kills==rounds,"every wave cleared")
	_check(p.kills_paid.size()==b.kills and not p.duplicate and b.loot.claimed==p.opened,"no duplicate payouts")
	_check(b.growth.picks==b.loadout.level-1 and not b.blocked(),"one pick per level, no unclaimed rewards")
	if count==6: _check(p.downs>0 and p.rescues>0,"real rescue on six-player route")
	_check(p.first_five>0 and p.first_five<168 and p.trail_xp==[230,500,900,1400,2000],"natural route")
	if count==3:
		_check(p.first_ult>0 and p.first_ult<168,"ultimate used before first warning")
		match style:
			"counter": _check(R.HELIX in p.learned.slice(0,4) and p.casts.has(R.CALL),"counter opener")
			"carry": _check(R.HEADSHOT in p.learned and R.FERVOR in p.learned and b.party[1].attacks>20,"attack route")
			"pack": _check(p.casts.has(R.WOLVES) and p.casts.has(R.OFFERING) and R.INNER_BEAST in p.learned,"summon route")
	if rounds==10: _check(b.loadout.level==25 and b.boss_count==0 and b.next_boss_at==1980,"continuous beyond wave ten")
	return true
