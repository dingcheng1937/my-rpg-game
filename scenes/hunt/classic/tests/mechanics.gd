extends SceneTree
const Run = preload("res://scenes/hunt/classic/arsenal.gd")
const Old = preload("res://scenes/hunt/loadout.gd")
const Book = Run.Book
const Fight = preload("res://scenes/hunt/classic/battle.gd")

var checks := 0
var failures := 0


func _initialize() -> void:
	await process_frame
	_drafts()
	_timing()
	_camp()
	print("6.83d mechanics: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _check(valid: bool, label: String) -> void:
	checks += 1
	if valid: return
	failures += 1
	if failures < 12: push_error(label)


func _drafts() -> void:
	var other := Old.new()
	other.start_build(0,1)
	for hero in Run.Profiles.HUNT.size():
		for seed_no in 16:
			var run := Run.new()
			run.start_build(hero,seed_no)
			_check(run.known.size() == 1 and run.group_count == 34 and run.skill_rows.size() == 36,"34 groups")
			_check(run.stats.dmg_min == [35,40,43.5,60,42][hero] and run.stats.dmg_max == [41,58,43.5,60,42][hero],"naked attack")
			_check(run.stats.max_hp == [435,492,492,700,473][hero],"naked hp")
			_check(run.gain_xp(run.Lane.EXPERIENCE.total_xp.back()) == 24,"all levels")
			for level in range(2,26):
				var offered := run.draft_skills().duplicate()
				_check(offered.size() == 3 and offered == run.draft_skills(),"one stable offer")
				if level == 2:
					var foreign: Array = run.profile.offer
					var found := -1
					for id in offered:
						if id in foreign: found = offered.find(id)
					_check(found>=0,"foreign move")
					if seed_no%2 == 0:
						_check(run.reroll_skill(found) and not run.reroll_skill(found),"one redraw")
						offered = run.choices.duplicate()
						_check(offered[found] in foreign,"cross-class reroll")
				var classic := false
				var upgrade := false
				var fresh := false
				var possible := false
				var can_upgrade := false
				for id in run.group_count:
					var gate := run.next_requirement(id)
					if not gate or gate > level: continue
					if run.equipped(id): can_upgrade = true
					if Run.classic(id): possible = true
				for id in offered:
					_check(id < 34 and offered.count(id) == 1 and run.next_requirement(id) in range(1,level+1),"legal offers")
					if Run.classic(id): classic = true
					if run.equipped(id): upgrade = true
					if not run.known.has(id): fresh = true
				_check(fresh and (not can_upgrade or upgrade) and (not possible or classic),"draft priorities")
				var index := (level + seed_no)%3
				var picked: int = offered[index]
				_check(run.choose_skill(index) and not run.choose_skill(index),"one pick")
				if run.fresh_skill<0: continue
				var act: int = Run.MIDDLE if picked == Run.RAZE else picked
				var slot := 4+level%2 if run.skill_rows[act].target=="passive" else level%4
				_check(run.assign_skill(act,slot,false),"equip fresh")
				_check(run.known.has(run.group_for(act)) and not run.assign_skill(-1,slot,false),"one in-combat swap")
	_check(other.skill_rows.size()==30 and other.skill_rows[0].name=="炎潮" and other.skill_rows[1].windup==0.30,"woodland spell variants")

func _new(hero: int=0):
	var run := Run.new()
	run.start_build(hero,683)
	var b := Fight.new(run,683)
	b.obstacles.clear()
	b.start()
	for foe in b.enemies:
		foe.stun = 120.0
		foe.pos = Vector2(400,400)
		foe.max_hp = 50000.0
		foe.hp = 50000.0
		foe.armor = 0.0
	b.hero.dir = Vector2.RIGHT
	b.enemies[0].pos = b.hero.pos+Vector2.RIGHT*450*b.SCALE
	return b


func _steps(b, ticks: int) -> void:
	for tick in ticks: b.step(b.DT)


func _timing() -> void:
	for index in Run.Profiles.HUNT.size():
		var point: int = [25,39,21,16,13][index]
		var period: int = [85,88,88,87,69][index]
		var travel: int = [23,27,27,0,17][index]
		var b = _new(index)
		var u: Dictionary = b.enemies[0]
		if travel==0: u.pos=b.hero.pos+Vector2.RIGHT*60
		b.pursue(u.id)
		_steps(b,point-1)
		_check(b.bolts.is_empty() and b.hero.windup>0,"windup")
		b.move_to(b.hero.pos-Vector2.RIGHT*50)
		_steps(b,1)
		_check(b.bolts.is_empty() and b.hero.windup<0,"move cancels")
		b.stop()
		b.hero.dir = Vector2.RIGHT
		b.pursue(u.id)
		_steps(b,point)
		_check(b.bolts.size()==int(travel>0) and b.shots==1,"release at %d" % point)
		if travel>0:
			_steps(b,travel-1)
			_check(b.hits==0,"flight")
			_steps(b,1)
		else: _check(b.bolts.is_empty(),"melee hits without a projectile")
		_check(b.hits==1 and u.hp<50000,"land at %d" % travel)
		_steps(b,period-travel-1)
		_check(b.shots==1,"period")
		_steps(b,1)
		_check(b.shots==2,"second release")
		b.move_to(b.hero.pos+Vector2(0,30))
		_steps(b,travel)
		_check(b.hits==2,"can move after launch")

func _camp() -> void:
	var b = _new()
	var pair: Array = b.camp.members
	var k: Dictionary = pair[0]
	var o: Dictionary = pair[1]
	_check(b.squads.size()==37 and k.kind=="khan" and o.kind=="outrunner","centaur pair")
	for unit in [k,o]:
		unit.stun = 0.0
		unit.hp = float(b.OPEN[unit.kind].hp)
		unit.max_hp = unit.hp
		unit.pos = unit.home
	b.stop()
	b.hero.pos = k.pos+Vector2.LEFT*58
	_steps(b,1)
	_check(b.camp.active and k.stomp_left>0,"proximity")
	_steps(b,29)
	_check(b.stomps==0 and k.mp==200,"wind-up cost")
	_steps(b,1)
	_check(b.stomps==1 and k.mp==100 and b.hero.stun>1.99,"war stomp")
	b.hero.pos = b.SPAWN+Vector2.LEFT*430
	_steps(b,320)
	_check(not b.camp.active and b.camp.state in ["return","idle"],"leash")
	_steps(b,300)
	_check(b.camp.state=="idle" and k.pos.distance_to(k.home)<1,"returned")
	b.deal(k,2000)
	b.deal(o,2000)
	_steps(b,1)
	_check(b.camp_xp==160 and b.loadout.xp==160 and b.loadout.level==1,"camp reward")
	_check(b.camp_gold in range(86,103) and b.chests.size()==1,"one camp chest")
	_steps(b,1800)
	_check(not b.camp.is_empty() and b.camp.members.size()==2 and b.squads.size()==37,"camp repopulated")
