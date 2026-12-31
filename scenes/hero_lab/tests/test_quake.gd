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
	var f := Field.new("Otch")
	for gap in [200,450]:
		f.reset(gap)
		f.cast(3)
		f.advance(16)
		check(f.state.last.cost==265 and f.state.last.delay==0,"instant echo")
		check(f.total==(52.5 if gap==450 else 146.25),"observed 6.83d Open echo slam")
	f.reset()
	f.cast(0)
	f.advance(66)
	f.move(Vector2(400,0))
	f.advance(140)
	check(f.hero.pos.x<60,"fissure blocks walking")
	f.advance(460)
	check(f.hero.pos.x>395,"wall clears")
	f.select("U00K",16,false)
	f.reset(200)
	f.cast(3)
	f.advance(88)
	f.stop()
	f.advance(320)
	check(f.hits==0,"earthquake interrupted")
	f.reset()
	f.cast(3)
	f.advance(500)
	check(f.hits==10 and f.total==825,"ten pulses")
	f.select("H06S",16,false)
	f.cast(2)
	f.advance(45)
	f.dummy.pos.x = 600
	check(f.casts.size()==5 and f.cast(4),"early return")
	check(f.casts.size()==4 and f.gap()==200,"return to mark")
	f.select("UC11",16,false)
	f.cast(3)
	f.advance(50)
	check(f.gap()==120 and f.disabled(f.dummy),"reverse polarity")
	f.select("Ucrl",16,false)
	f.cast(0)
	f.advance(180)
	check(f.total==225,"eight avalanche ticks")
	f.select("O015",16,false)
	check(is_zero_approx(f.armor(f.dummy)) and is_zero_approx(f.dummy.resist+f.stat(f.dummy,"resist")),"natural order")
	f.select("UC91",16,false)
	f.cast(3)
	f.advance(55)
	check(f.stat(f.dummy,"armor")==-20,"amplify damage")
	f.select("Ofar",16,false)
	f.buff(f.hero,"沉默",12)
	f.hit(f.hero,610,"test",0,f.dummy)
	check(not f.has(f.hero,"沉默"),"kraken shell purge")
	print("quake: failures=",failures)
	quit(int(failures>0))
