extends SceneTree
const Battle = preload("res://scenes/rpg/survival/battle.gd")
const R = Battle.Rogue
var checks := 0
var failures := 0


func _check(ok: bool, reason: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	push_error(reason)


func _initialize() -> void:
	await process_frame
	_roster()
	_hands()
	_levels()
	_split_ultimates()
	_replace()
	print("Survival rogue draft: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _roster() -> void:
	var b := Battle.new(683,false,6,Battle.ROGUE)
	_check(b.rogue and b.roster==Battle.ROGUE,"new party of six")
	var seen := {}
	var passive := 0
	var ult := 0
	for id in range(R.CALL,R.END):
		var row: Dictionary = b.growth.rows[id]
		_check(not seen.has(row.code) and row.icon!=null and not row.desc.is_empty(),"distinct card "+row.name)
		seen[row.code] = true
		if row.target=="passive": passive += 1
		if row.ultimate: ult += 1
		var ranks := 3 if row.ultimate else 4
		_check(row.cost.size()==ranks and row.cd.size()==ranks and row.power.size()==ranks,"ranks "+row.name)
	_check(seen.size()==30 and passive==8 and ult==6,"24 normal (16 + 8) and six ultimates")
	for i in 6:
		var h := b.party[i]
		var role := i%3
		_check(h.hero_id==R.CODES[role] and h.name==["斧王","矮人狙击手","DOTA 术士"][role],"distinct name")
		_check(h.build.known.size()==1 and h.build.slots==[R.STARTERS[role],-1,-1,-1,-1,-1],"one opener")
		var stats: Dictionary = h.build.stats_for([])
		_check(stats.max_hp==[625,454,492][role] and stats.max_mp==[234,195,312][role],"base attributes")
		_check(stats.range==[128,550,600][role] and h.build.portrait_override()!=null,"attack distances and portraits")
	var repeated := Battle.new(4,false,3,[7,7,7])
	_check(repeated.party.all(func(h): return h.hero_id=="E01C"),"duplicate roles")
	var legacy := Battle.new(683,false,3,Battle.EXPEDITION)
	_check(legacy.growth.rows.size()==36 and legacy.loadout.group_count==34,"legacy actions unchanged")


func _hands() -> void:
	var b := Battle.new(3558,false,3,Battle.ROGUE)
	var offered := {}
	var faces := {}
	for seed_value in 256:
		var g := Battle.Growth.new(seed_value,true)
		g.pending.assign([2,3,6])
		for level in [2,3,6]:
			g.deal(b.party)
			var hand := g.choices.duplicate()
			_check(hand.size()==3 and hand[0]!=hand[1] and hand[1]!=hand[2] and hand[0]!=hand[2],"unique")
			if level==6:
				_check(hand.map(R.school)==[6,7,8],"one ultimate of each type")
				faces[str(hand)] = true
			else:
				_check(hand.all(func(id): return id>=R.CALL and id<R.CULL),"ordinary only")
				_check(not R.combo(hand[0],g.equipped_skills(b.party)).is_empty(),"first card fits equipped build")
				_check(hand[1] in (R.RESCUE if level==2 else R.STARTERS),"support or equipped upgrade")
				_check(R.school(hand[2]) not in [R.school(hand[0]),R.school(hand[1])],"different direction")
			for id in hand:
				offered[id] = true
				_check(b.party.any(func(h): return g.rank_after(h,id)>0),"has a living learner")
			g.deal(b.party)
			_check(hand==g.choices,"same hand while choosing learner")
			g.choices.clear()
			g.pending.pop_front()
	_check(faces.size()==8 and offered.size()==30,"all eight ultimate faces and all thirty cards")


func _levels() -> void:
	var b := Battle.new(683,false,3,Battle.ROGUE)
	var g := b.growth
	b.party[0].hp = 0
	b.loadout.gain_xp(b.loadout.Lane.EXPERIENCE.total_xp[16])
	g.share(b,b.loadout)
	g.deal(b.party)
	var chosen := -1
	for level in range(2,18):
		_check(g.pending.front()==level and g.choices.size()==3,"ordered level %d" % level)
		_check(not g.learn(b,g.choices[0],0),"dead learner rejected")
		_check(g.rank_after(b.party[1],Battle.Book.RAZE)==0,"old cards excluded")
		var is_ult := level in R.ULT_LEVELS
		_check(g.choices.all(func(id): return (id>=R.CULL)==is_ult),"no skipped ultimate")
		if level==6: chosen = g.choices[0]
		if is_ult:
			_check(chosen in g.choices and g.rank_after(b.party[2],chosen)==1,"new learner can take ultimate")
			_check(g.learn(b,chosen,1) and b.party[1].build.known[chosen]==R.ULT_LEVELS.find(level)+1,"upgrade on schedule")
		else:
			var id: int = g.choices[0]
			var slot: int = g.suggested(b.party[2],id)
			_check(g.learn(b,id,2,g.sockets(id)[0] if slot<0 else slot),"successive pick %d" % level)
	_check(g.pending.is_empty() and g.choices.is_empty() and g.picks==16,"one team award per level")


func _split_ultimates() -> void:
	# At 16 two different schools may already be represented. Guarantee
	# one promotion, leaving the other schools' full draws available.
	var b := Battle.new(683,false,3,Battle.ROGUE)
	for i in 2:
		var id: int = [R.CULL,R.OFFERING][i]
		var build = b.party[i].build
		build.known[id] = 1
		build.slots[1] = id
		build.sync_skills()
	var faces := {}
	for seed_value in 96:
		var g := Battle.Growth.new(seed_value,true)
		g.pending.assign([16])
		g.deal(b.party)
		_check(g.choices.map(R.school)==[6,7,8] and (R.CULL in g.choices or R.OFFERING in g.choices),"retain a promotion")
		faces[str(g.choices)] = true
	_check(faces.size()==6,"all six legal hands reachable after two schools")


func _replace() -> void:
	var b := Battle.new(3558,false,1,Battle.ROGUE)
	var h := b.hero
	for id in [R.ARC,R.CASK,R.WARD,R.HELIX,R.AIM]:
		h.build.known[id] = 1
		h.build.slots[h.build.slots.find(-1)] = id
	h.build.sync_skills()
	var g := b.growth
	g.pending.assign([6])
	g.deal(b.party)
	var hand := g.choices.duplicate()
	_check(not g.learn(b,hand[0],0) and not g.learn(b,hand[0],0,5) and g.choices==hand,"full slots keep hand")
	_check(g.learn(b,hand[0],0,1) and h.build.known.has(R.ARC) and not h.build.equipped(R.ARC),"removed skill stored")
	_check(h.build.stats.range==228 and h.build.slots[1]==hand[0],"cross-hero passive and active")
