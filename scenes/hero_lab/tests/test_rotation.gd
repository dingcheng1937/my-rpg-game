extends SceneTree

const Field := preload("res://scenes/hero_lab/field.gd")
const Symbols := preload("res://scenes/hero_lab/symbols.gd")
var failures := 0
var checks := 0


func _init() -> void:
	call_deferred("run")


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ",label)


func commands(f) -> void:
	var keys := {}
	var desc: String = f.code+" "+str(f.level)+" "
	check(f.casts.size()>=4 and f.casts.size()<=6,desc+"slot count "+str(f.casts.size()))
	for s in f.casts:
		check(is_finite(s.cost) and s.cost>=0 and s.cd>=0,desc+s.id+" price")
		check(Symbols.MOTIFS.has(s.id),desc+s.id+" symbol")
		if s.rank==0 or s.passive: continue
		check(not s.key.is_empty(),desc+s.id+" blank key")
		check(s.key not in ["A","S","F1","F2","F3","F5"],desc+s.id+" collides with "+s.key)
		check(not keys.has(s.key),desc+s.id+" key "+s.key+" "+str(keys.get(s.key)))
		keys[s.key] = s.id
	checks += 1


func match_up(f,id:String,target:String) -> void:
	f.target_code = target
	f.pack = true
	f.scepter = true
	f.counter = true
	f.select(id,25,false)
	f.reset(450)
	var opp = f.prepare_opponent()
	for actor in [f.hero,f.dummy]:
		actor.hp = 25000.0
		actor.max_hp = actor.hp
		actor.mp = 5000.0
		actor.max_mp = actor.mp
	for i in 12:
		var slot: int = [0,1,2,3,4,5,0,1,2,3,4,0][i]
		if slot<f.casts.size() and not f.casts[slot].passive: f.cast(slot)
		else: f.attack()
		f.advance(53)
		if slot<opp.casts.size() and not opp.casts[slot].passive: f.cast_target(slot)
		f.advance(36)
		commands(f)
		commands(opp)
		if i==4:
			f.stop()
			f.move(Vector2(255,-80))
		if i==7:
			f.paused = true
			var now: float = f.clock
			f.advance(15)
			check(f.clock==now and not f.cast_target(0),id+" freeze")
			f.paused = false
		if not f.alive(f.dummy) or not f.alive(f.hero): break
		check(f.hero.team==0 and f.dummy.team==1,id+" teams vs "+target)
		check(is_finite(f.total) and f.total>=0 and f.history.size()<=60 and f.visuals.size()<=140,id+" bounds")
		for u in f.units:
			check(u.pos.is_finite() and is_finite(u.hp) and is_finite(u.mp) and u.mp>=0,id+" combatants "+u.name)
	f.reset()
	check(f.total==0 and f.hits==0 and f.events.is_empty() and not f.opponent and not f.copied,id+" clean reset")
	check(f.action.is_empty() and not f.paused and not f.walking and not f.state.has("foe_last"),id+" order reset")


func run() -> void:
	var f := Field.new()
	var codes: Array = Field.Book.HEROES.keys()
	for i in codes.size():
		var id: String = codes[i]
		f.scepter = false
		f.counter = false
		f.pack = false
		for level in [1,6,16,25]:
			f.select(id,level,false)
			commands(f)
		f.select(id,25,true)
		commands(f)
		var points := 0
		for step in Field.Book.HEROES[id].steps:
			if step>=0:
				check(f.learn(step),id+" manual learning "+str(step))
				points += 1
		check(f.free_points()==25-points and f.ranks==Field.Book.ranks(id,25),id+" same build")
		match_up(f,id,codes[(i+47)%codes.size()])
	print("Rotation: ",codes.size()," matchups, ",checks," spell bars, failures=",failures)
	quit(int(failures>0))
