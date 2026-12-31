extends SceneTree

const Field := preload("res://scenes/hero_lab/field.gd")
const Commands := preload("res://scenes/hero_lab/tests/commands.gd")
var failures := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ",label)


func _init() -> void:
	call_deferred("run")


func run() -> void:
	var f := Field.new("E02X")
	f.target_code = "H004"
	f.reset(450)
	check(not f.cast(3) and f.copied==null,"no invented spell")
	var hp: float = f.hero.hp
	f.cast_target(3)
	f.advance(65)
	check(f.hero.hp>hp-271 and f.hero.hp<hp-260,"null field reduces incoming magic")
	check(f.cast(3),"steal")
	f.advance(80)
	check(f.casts.size()==5 and f.casts[4].rank==1 and f.casts[4].id=="A01P","real enemy spell and rank")
	check(f.cast(4),"borrowed laguna")
	f.advance(35)
	check(is_equal_approx(f.total,337.5) and f.state.last.cost==280 and f.state.last.delay<=0.101,"borrowed spell rules")
	check(not f.has(f.hero,"炽魂") and not f.cast(4),"no passive leak or duplicate cast")
	f.state.until = f.clock+0.3
	f.advance(27)
	check(f.copied==null and f.casts.size()==4,"stolen slot expires")
	f.scepter = true
	f.reset()
	f.cast_target(3)
	f.advance(60)
	f.cast(3)
	f.advance(80)
	check(f.casts[3].cd==2 and f.casts[3].reach==1400 and f.casts[4].reach==900,"scepter borrow")
	f.cast(4)
	f.advance(35)
	check(f.total==450,"borrowed upgraded laguna")
	f.advance(40)
	f.cast_target(1)
	f.advance(31)
	f.cast(3)
	f.advance(95)
	check(f.casts.size()==5 and f.casts[4].id=="A027","replace stolen skill")
	f.pack = true
	f.reset()
	f.cast(0)
	f.advance(30)
	check(f.casts[0].id=="A27X" and f.has(f.dummy,"眩晕"),"lift")
	f.cast(0,Vector2(1100,0))
	f.advance(125)
	check(f.dummy.pos==Vector2(825,0) and f.has(f.units[2],"眩晕") and not f.has(f.dummy,"眩晕"),"landing ring")
	f.reset()
	f.cast(1)
	f.advance(80)
	check(f.total==210 and f.stat(f.dummy,"dmg")==-32 and f.stat(f.units[2],"dmg")==-16,"fade bolt bounces")
	f.select("O01F",16,false)
	f.pack = false
	f.reset()
	var mate := f.ally()
	var start: Vector2 = mate.pos
	check(mate!=f.hero and f.cast(0),"tether teammate")
	f.advance(50)
	var before: float = mate.hp
	f.hero.hp -= 200
	f.advance(12)
	f.heal(f.hero,100)
	f.advance(6)
	check(mate.hp>=before+149,"shared healing")
	f.cast(2)
	f.advance(40)
	check(f.stat(mate,"ias")==70 and f.hero.hp<f.hero.max_hp-100,"overcharge sharing")
	f.cast(3,Vector2(600,-50))
	f.advance(160)
	check(mate.pos==start+Vector2(600,-50),"travels together")
	f.advance(720)
	check(mate.pos==start and not f.has(mate,"联结"),"return and break")
	f.reset(450)
	f.cast(1)
	f.advance(42)
	check(f.casts.size()==6 and f.cast(5),"orbit controls")
	f.advance(75)
	if f.casts.size()==6: f.cast(5)
	f.advance(300)
	check(f.total>=75 and f.total<=375,"orbit hit")
	f.reset()
	f.target_code = "U00F"
	f.reset(200)
	f.cast_target(3)
	f.advance(45)
	check(f.has(f.hero,"眩晕"),"channel from target")
	f.stop()
	check(f.has(f.hero,"眩晕"),"own stop cannot release opponent hold")
	f.opponent.stop()
	check(not f.has(f.hero,"眩晕"),"opponent stops own channel")
	f.scepter = false
	f.select("E02X",25,false)
	f.pack = true
	var trials := 0
	for id in f.Book.HEROES:
		if id=="H00U": continue
		f.target_code = id
		for i in 4:
			f.reset(200)
			var side = f.prepare_opponent()
			var spell: Dictionary = side.casts[i]
			if spell.passive or spell.rank<1 or spell.id=="A27H" or spell.slot<0: continue
			f.dummy.mp = maxf(f.dummy.max_mp,spell.cost)
			var point := Commands.prepare(f,side,spell)
			f.cast_target(i,point)
			f.advance(155)
			check(f.state.has("stealable"),id+" source command "+spell.id)
			if not f.state.has("stealable"): continue
			var record: Dictionary = f.state.stealable
			# Isolate the spell from damage, silences and the source's death.
			f.reset(200)
			f.behavior.borrow(f,record,3)
			if record.id=="A2QI":
				check(f.cast(5),"borrowed stone remnant")
				f.advance(24)
			check(f.casts.size()>4 and f.casts[4].rank==record.rank,id+" borrowed rank "+record.id)
			check(f.cast(4,point),id+" blocked "+record.id+" "+f.message)
			f.advance(160)
			check(f.state.has("last"),id+" no borrowed release "+record.id)
			check(f.hero.team==0 and f.dummy.team==1 and f.hero.code=="E02X",id+" identity")
			trials += 1
	check(trials==365,"borrowable coverage")
	print("Borrowed spell trials ",trials)
	print("link: failures=",failures)
	quit(int(failures>0))
