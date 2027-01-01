extends SceneTree
## Local resolution fixtures. The route tests advance normal game time.
const Battle = preload("res://scenes/rpg/survival/battle.gd")
const Source = Battle.Wilds.Source
const Book = Source.Book
const DT := Battle.DT
var checks := 0
var failures := 0


func _initialize() -> void:
	await process_frame
	_centaurs()
	_rotation()
	_raze()
	_thunder(false)
	_thunder(true)
	_area()
	print("Survival encounters: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	push_error(label)


func _centaurs() -> void:
	var b := Battle.new(683)
	var camp := b.wilds.camp
	var home: Vector2 = camp.home
	var k: Dictionary = camp.members[0]
	_check(camp==b.squads[2] and camp.members.size()==2 and not camp.active,"fixed neutral pair")
	for u in camp.members:
		var row: Dictionary = Source.OPEN[u.kind]
		_check(u.hp==row.hp and u.mp==row.mp and u.armor==row.armor,"neutral health, mana and armor")
		_check(u.roll==row and u.attack_point==row.point and u.period==row.period,"neutral attack distribution and timing")
		_check(u.camp_xp==row.xp and u.camp_gold>=row.gold+row.gold_dice and u.camp_gold<=row.gold+row.gold_dice*row.gold_sides,"neutral bounty")
	var scout := b.party[1]
	scout.pos = home + camp.members[1].pos.direction_to(home)*112
	b._sense()
	b.wilds.patrol(b,DT)
	_check(not camp.active,"normal squad detection cannot wake neutral camp")
	scout.pos = home+Vector2.LEFT*53
	b.wilds.patrol(b,DT)
	_check(camp.active,"secondary member can aggro the neutral pair")
	b.wilds.neutral_step(b,k,DT)
	_check(k.cast=="战争践踏" and k.stomp_left==0.5,"stomp telegraph")
	var mage := b.actors[2]
	mage.hero.pos = home+Vector2.RIGHT*126
	mage.loadout.claim(104,0)
	mage.sync_stats()
	_check(b.command_for(mage.hero,"item_0",k.pos,k.id),"targeted cyclone cast by third hero")
	_check(k.cast=="" and k.stomp_left<0 and k.mp==200 and k.stomp_cd==0,"cancel costs nothing")
	for i in 180:
		mage.clock += DT
		mage.advance_status(DT)
		k.stun = maxf(0,k.stun-DT)
	b.clock = mage.clock
	b.party[0].pos = home + Vector2.DOWN*53
	var ally := b.add_companion(mage,"illusion",30.0,60.0)
	ally.pos = home+Vector2.UP*53
	var hp: float = scout.hp
	for i in 30: b.wilds.neutral_step(b,k,DT)
	_check(scout.hp==hp and k.mp==200 and k.stomp_left>0,"stomp respects full windup")
	b.wilds.neutral_step(b,k,DT)
	_check(k.mp==100 and k.stomp_cd==20 and b.wilds.stomps==1,"stomp consumes mana once")
	_check(scout.hp<hp and scout.stun==2 and b.party[0].stun==2 and mage.hero.stun==0,"two heroes in, one out")
	_check(ally.stun==3,"ordinary units have their own stun duration")
	var earned: int = b.loadout.gold+k.camp_gold+camp.members[1].camp_gold
	for u in camp.members: mage.deal(u,5000,"pure")
	b._sweep()
	_check(b.loadout.xp==160 and b.loadout.gold==earned and b.chests.size()==1,"single team bounty, one chest")
	_check(b.wilds.camp.is_empty() and b._pending.size()==1,"one scheduled replacement")
	b.clock += 30.0
	b._schedule()
	_check(b.wilds.camp.is_empty(),"no respawn on top of team")
	for h in b.command_units(): h.pos = b.FIRE_POS
	b._schedule()
	_check(b.wilds.camp.home==home and b.wilds.camp.members.front().mp==200,"same clearing after leaving")


func _wave(b: Battle, number: int) -> Dictionary:
	b.clock = b.BOSS_INTERVAL*number
	b.hunts = number-1
	b.next_boss_at = b.clock
	for a in b.actors: a.clock = b.clock
	b._schedule()
	return b.squads.back().members.front()


func _rotation() -> void:
	for count in [1,3,6]:
		var b := Battle.new(81,false,count)
		for turn in range(1,11):
			var title: String = b.next_captain().name
			var lead := _wave(b,turn)
			var run = lead.build
			var key: String = Source.Profiles.PURSUERS[(turn-1)%2]
			var preset: Dictionary = Source.Profiles.ALL[key].pursuit
			var items: Array = preset.early if turn<3 else preset.late
			_check(lead.name==title and lead.hero_id==key and lead.level==mini(25,2+3*turn),"captain and level")
			_check(lead.hp==run.stats.max_hp and lead.mp==run.stats.max_mp and lead.armor==run.stats.armor,"only hero build supplies captain stats")
			_check(run.gear.slice(0,items.size())==items and lead.period==run.stats.period,"inventory and attack period")
			_check(b.squads.back().members.all(func(u): return not b.visible_at(u.pos)),"whole patrol starts in fog")


func _raze() -> void:
	var b := Battle.new(683)
	var u := _wave(b,1)
	var target := b.actors[1]
	target.loadout.claim(35,0)
	target.sync_stats()
	var p := b.FIRE_POS
	target.hero.pos = p
	b.party[0].pos = p+Vector2(-20,45)
	b.party[2].pos = p-Vector2(190,0)
	u.pos = p+Vector2.RIGHT*u.build.skill_rows[Book.MIDDLE].reach
	u.dir = Vector2.LEFT
	u.next_cast = b.clock
	b.wilds.pursue(b,u,DT)
	_check(u.victim==target.hero.id and u.cast=="中影压" and u.cast_time==0.67,"distance-based raze and actual cast point")
	_check(b.command_for(target.hero,"item_0") and target.hero.immune>0,"BKB in windup")
	b.select_member(2)
	for i in 40: b.wilds.pursue(b,u,DT)
	_check(u.record.spells==["中影压"] and u.cd[1]>0 and u.mp<u.max_mp,"one recorded and paid release")
	_check(target.hero.taken==0 and b.party[0].taken>0 and b.hero.taken==0,"BKB protects only its wearer inside the blast")


func _thunder(linken: bool) -> void:
	var b := Battle.new(684)
	var u := _wave(b,2)
	var a := b.actors[1]
	if linken: a.loadout.claim(128,0)
	a.sync_stats()
	a.hero.pos = b.FIRE_POS
	u.pos = a.hero.pos+Vector2.RIGHT*115
	u.dir = Vector2.LEFT
	u.victim = a.hero.id
	var slot: int = u.build.slots.find(Book.THUNDER)
	Source.Combat.begin(a,u,slot,Book.THUNDER,a.hero.pos,a.hero.id)
	_check(u.cast_id==-2 and u.cast=="神灭斩","negative ID is a real target")
	b.select_member(2)
	for i in 90:
		b.clock += DT
		a.clock = b.clock
		if u.cast!="": b.wilds.pursue(b,u,DT)
		a.magic.advance(a,DT)
	_check(u.fired==1 and u.cd[slot]>0 and u.mp<u.max_mp,"Lina pays for targeted spell")
	_check(b.hero.taken==0 and b.party[0].taken==0,"view changes cannot steal a targeted spell")
	if linken: _check(a.hero.taken==0 and a.loadout.item_cd(0)>0,"victim consumes own Linken's")
	else: _check(a.hero.taken>0,"unprotected second hero hit")


func _area() -> void:
	var b := Battle.new(687)
	var u := _wave(b,2)
	var a := b.actors[2]
	a.hero.pos = b.FIRE_POS
	b.party[0].pos = a.hero.pos+Vector2.UP*45
	b.party[1].pos = a.hero.pos+Vector2.DOWN*45
	u.pos = a.hero.pos+Vector2.RIGHT*105
	u.dir = Vector2.LEFT
	u.victim = a.hero.id
	Source.Combat.begin(a,u,1,Book.SEAL,a.hero.pos,-1)
	for i in 60:
		if u.cast=="": break
		b.wilds.pursue(b,u,DT)
	_check(a.effects.size()==1 and a.hero.stun==0,"released ground strike still delayed")
	b.party[1].pos += Vector2.DOWN*110
	b.select_member(1)
	for i in 40:
		a.clock += DT
		a.magic.advance(a,DT)
	_check(a.hero.stun>0 and b.party[0].stun>0 and b.hero.stun==0,"impact tests actual positions")
