extends SceneTree

const Field := preload("res://scenes/hero_lab/field.gd")
var failures := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ",label)


func _init() -> void:
	call_deferred("run")


func run() -> void:
	const Samples := preload("res://scenes/hero_lab/samples.gd")
	var f := Field.new()
	for i in Samples.CASES.size():
		var c: Dictionary = Samples.CASES[i]
		f.pack = true
		f.counter = true
		f.night = true
		f.immune = true
		Samples.setup(f,i,true)
		check(not f.counter and not f.immune and not f.night,c.title+" isolated")
		check(f.hits==0 and f.action.is_empty() and f.state.trial.orders.is_empty(),c.title+" fresh")
		f.paused = true
		f.advance(90)
		check(f.clock==0,c.title+" pause")
		f.paused = false
		f.advance(250)
		check(Samples.result(f)=="与样例一致",c.title+" demo "+Samples.result(f)+" "+str(f.total)+" "+str(f.state.trial))
		Samples.setup(f,i,false)
		f.advance(250)
		check(f.hits==0 and not f.state.has("last"),c.title+" manual awaits player")
		for j in c.steps:
			check(f.cast(j),c.title+" cast")
			f.advance(57)
		f.advance(120)
		check(Samples.result(f)=="与样例一致",c.title+" manual "+Samples.result(f))
		if c.has("cast_time"):
			check(f.state.trial.delays.size()==c.steps.size(),"records each release")
			f.state.trial.delays[0] = c.cast_time+0.05
			check(Samples.result(f)=="出手时间不同","detect timing mismatch even with correct damage")
	Samples.setup(f,7,false)
	check(f.state.souls==36 and f.stat(f.hero,"dmg")==72 and f.cast(3),"36 souls")
	f.advance(127)
	check(Samples.result(f)=="结算中","do not report mismatch while souls are in flight")
	f.advance(60)
	check(f.hits==3 and f.total==360 and Samples.result(f)=="与样例一致","three soul waves")
	Samples.setup(f,0,true)
	Samples.cancel(f)
	f.advance(100)
	check(not f.state.has("last"),"cancel future orders")
	f.cast(0)
	f.advance(70)
	check(Samples.result(f)=="指令有变","different input")
	Samples.setup(f,0,false)
	f.dummy.resist = 0.5
	f.cast(3)
	f.advance(80)
	check(Samples.result(f)=="结果不同" and f.total==225,"benchmark never sets damage")
	print("samples: failures=",failures)
	quit(int(failures>0))
