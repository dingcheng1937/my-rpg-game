extends "res://scenes/rpg/party_battle.gd"
## Only the encounter and enemy intent differ from the practice range.
## The base Hunt constructor still rolls the entire v4 world with its own RNG.

func _init(kind := "hunt", count := 3, seed_value := 18) -> void:
	super(kind,count,seed_value)

func _offset(i: int) -> Vector2:
	# Keep the back row clear of the western camp and the starting trees.
	return [Vector2.ZERO,Vector2(0,-82),Vector2(-65,60),
		Vector2(-82,-24),Vector2(12,92),Vector2(-76,-105)][i]

func _build(index: int, seed_value: int):
	var run = super(index,seed_value)
	if mode=="pressure":
		run.gain_xp(run.Lane.EXPERIENCE.total_xp[8])
		run.pending_levels.clear()
		run.known[run.group_for(run.slots[0])] = 4
		run.sync_skills()
	return run

func _setup_world() -> void:
	super()
	# This test ends on the opening pack. Omit distant timed rewards.
	for group in squads: group.erase("event")
	if mode != "pressure": return
	# Same isolated 3-minute encounter as Hunt's pressure replay. No other
	# camp, shop, respawn or simulated levelling during this experiment.
	enemies.clear()
	squads.clear()
	_by_id.clear()
	_by_squad.clear()
	_pending.clear()
	obstacles.clear()
	clock = 180.0
	next_boss_at = clock+BOSS_INTERVAL
	var level := Groups.level_for(self,_rng,true)
	objective = _create_squad(SPAWN+Vector2.RIGHT*760,level,true)
	for u in objective.members: u.trail = SPAWN

func _mob_step(u: Dictionary, dt: float) -> void:
	u.moving = false
	if u.stun>0 or u.recovery>0: return
	if u.cast!="":
		_advance_threat(u,dt)
		return
	var v := _victim(u)
	if v.is_empty():
		u.windup = -1.0
		if u.has("trail"): _walk(u,u.trail,u.speed,dt)
		return
	u.victim = v.id
	u.trail = v.pos
	var view := View.new(self,v)
	var group: Dictionary = _by_squad[u.squad_id]
	if u.special!="" and u.next_cast<=clock and group.spell_at<=clock:
		var skill := EnemyAI.choose(view,u,group)
		if not skill.is_empty():
			var target := _patient(u) if skill=="heal" else v
			if EnemyAI.begin(view,u,group,target,skill):
				u.rush_contacts = {}
				return
	if EnemyAI.reposition(view,u,dt):
		u.windup = -1.0
	elif u.pos.distance_to(v.pos)>u.range:
		u.windup = -1.0
		_walk(u,v.pos,u.speed,dt)
	else:
		_attack(u,v,dt)

func _advance_threat(u: Dictionary, dt: float) -> void:
	# Keep telegraphs pinned to the member seen at cast start. AOE and
	# charges use the original hit shapes for every body on that path.
	var pinned: Dictionary = members[u.victim]
	var view := View.new(self,pinned)
	var rushing: bool = u.cast=="rush"
	var impact: bool = u.cast_left<=dt+EPS
	if u.cast!="heal" and (impact or (rushing and u.rushing)):
		for h in command_units():
			if h.id == pinned.id or h.hp<=0: continue
			if rushing and u.rush_contacts.has(h.id): continue
			var extra := View.new(self,h)
			extra.cue = extra.silent_cue
			var probe := u.duplicate()
			if rushing: probe.rush_hit = false
			EnemyAI.advance(extra,probe,dt)
			if rushing and probe.rush_hit: u.rush_contacts[h.id] = true
	EnemyAI.advance(view,u,dt)
	blocked_shots += view.blocked_shots
