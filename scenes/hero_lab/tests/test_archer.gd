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
	var f := Field.new("Usyl")
	f.reset(450)
	f.dummy.hp = 25000
	for i in 3:
		check(f.cast(0),"round "+str(i))
		f.advance(40)
	check(not f.cast(0) and f.state.A2ZO.stock==0,"no fourth round")
	f.advance(2250)
	check(f.state.A2ZO.stock==0,"first charge pending")
	f.advance(100)
	check(f.state.A2ZO.stock==1,"one charge")
	f.advance(4800)
	check(f.state.A2ZO.stock==3 and f.remaining("A2ZO")==0,"all charges after 120s")
	check(f.hits==11,"overlap does not triple damage")
	f.select("E005",16,false)
	for staff in [false,true]:
		f.scepter = staff
		f.reset()
		f.dummy.hp = 10000
		f.cast(3)
		f.advance(450)
		check(f.hits==(14 if staff else 4),"eclipse per-target cap")
	f.scepter = false
	f.select("Nbrn",16,false)
	var agi: int = f.hero.base.agi
	f.reset(400)
	check(f.hero.base.agi==agi-80,"enemy at boundary")
	f.reset(401)
	check(f.hero.base.agi==agi,"marksmanship outside 400")
	f.select("E02N",16,false)
	f.reset(200)
	f.cast(0)
	f.advance(240)
	check(f.hits==30 and f.total==517.5,"rocket barrage")
	f.select("N01V",16,false)
	f.reset(180)
	f.cast(0)
	f.advance(120)
	check(f.hits==2 and f.total==393.75,"close double starfall")
	f.select("E004",16,false)
	var hp: float = f.hero.max_hp
	f.cast(3)
	f.advance(120)
	check(f.hero.max_hp==hp+440 and f.stat(f.hero,"dmg")==44,"pact")
	f.advance(2200)
	check(f.hero.max_hp==hp,"pact expiry")
	f.select("N0EG",16,false)
	f.cast(1)
	f.advance(115)
	check(f.total==270,"powershot")
	f.select("EC77",16,false)
	f.cast(3)
	f.advance(400)
	check(f.total==543.75,"poison periodic")
	print("archer: failures=",failures)
	quit(int(failures>0))
