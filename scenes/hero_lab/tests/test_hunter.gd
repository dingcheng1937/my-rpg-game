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
	var f := Field.new("HC92")
	f.advance(140)
	check(f.has(f.hero,"隐身"),"permanent invisibility")
	f.cast(3)
	f.advance(80)
	check(f.hero.pos.x>f.dummy.pos.x and f.hits==2 and not f.has(f.hero,"隐身"),"blink strikes from behind")
	check(f.state.A0K9.stock==5 and f.state.last.cost==40,"charged object")
	f.advance(2100)
	check(f.state.A0K9.stock==6,"blink charge refresh")
	f.reset()
	f.strike(f.hero,f.dummy)
	var face := f.total
	f.reset()
	f.hero.pos = f.dummy.pos+Vector2(70,0)
	f.strike(f.hero,f.dummy)
	check(f.total>face+20,"backstab")
	f.select("U000",16,false)
	f.cast(1)
	f.advance(60)
	check(is_equal_approx(f.total,f.dummy.base.int*5*0.75),"mana burn intelligence")
	f.reset()
	f.cast(2)
	f.advance(35)
	check(f.hit(f.hero,100,"测试",2,f.dummy)==0 and f.total==100,"carapace reflects first")
	check(f.hit(f.hero,100,"测试",2,f.dummy)==100 and f.total==100,"carapace once per attacker")
	f.select("EC45",16,false)
	f.pack = true
	f.reset(200)
	f.cast(3)
	f.advance(75)
	check(f.disabled(f.dummy) and f.disabled(f.ally()) and not f.disabled(f.hero),"chrono excludes caster only")
	f.pack = false
	f.select("Ubal",16,false)
	var hp: float = f.hero.hp
	var mp: float = f.hero.mp
	f.advance(130)
	f.cast(1)
	f.advance(30)
	f.move(Vector2(-600,0))
	f.hit(f.hero,400,"测试",2,f.dummy)
	f.advance(120)
	check(f.hero.pos.x<-300 and f.hero.hp<hp,"rewind setup")
	f.cast(3)
	f.advance(45)
	check(f.hero.hp==hp and f.hero.mp==mp and f.hero.pos==Vector2.ZERO and f.remaining("A0CA")>0,"rewind preserves cooldowns")
	f.select("Hvsh",16,false)
	f.cast(3)
	f.advance(45)
	f.dummy.pos.x += 200
	f.advance(20)
	check(is_equal_approx(f.total,120),"rupture movement")
	f.dummy.pos.x += 1400
	f.advance(25)
	check(is_equal_approx(f.total,120),"rupture ignores teleport")
	f.select("H071",16,false)
	f.reset(450)
	f.cast(1)
	f.advance(80)
	check(f.has(f.dummy,"束缚") and f.total==150,"pounce leash")
	var agi: int = f.hero.base.agi
	var before: int = f.dummy.base.str
	f.strike(f.hero,f.dummy)
	check(f.hero.base.agi==agi+3 and f.dummy.base.str==before-1,"attribute transfer")
	f.advance(7200)
	check(f.hero.base.agi==agi and f.dummy.base.str==before,"restore after 120s")
	f.select("U00C",16,false)
	f.hero.hp -= 450
	f.cast(3)
	f.advance(180)
	check(f.has(f.hero,"感染") and f.casts[3].id=="A0SX","infest")
	check(f.cast(3) and f.total==300 and f.hero.hp==f.hero.max_hp and f.remaining("A0SW")>90,"consume heals and explodes")
	f.select("E01B",16,false)
	f.reset(200)
	check(f.hit(f.hero,200,"测试",2,f.dummy)==156 and f.total==44,"close dispersion")
	f.cast(3)
	f.advance(45)
	check(f.units.size()==3 and f.casts.size()==5,"haunt")
	f.cast(4)
	check(f.hero.pos.x>200,"reality swap")
	f.select("E002",16,false)
	f.cast(1)
	f.advance(156)
	check(f.stat(f.hero,"dmg")==56 and f.stat(f.dummy,"dmg")==-56,"link damage transfer")
	f.dummy.pos.x = 900
	f.advance(300)
	check(f.stat(f.hero,"dmg")==56,"break link by distance")
	f.advance(900)
	check(f.stat(f.hero,"dmg")==0,"link expires")
	print("hunter: failures=",failures)
	quit(int(failures>0))
