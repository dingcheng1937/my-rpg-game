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
	var f := Field.new("Opgh")
	f.reset(180)
	f.cast(0)
	f.advance(70)
	check(f.stat(f.hero,"armor")==40 and f.has(f.dummy,"嘲讽"),"call")
	f.advance(60)
	check(f.hero.hp<f.hero.max_hp,"taunt provokes attack")
	for staff in [false,true]:
		f.scepter = staff
		var cap := 550 if staff else 400
		for plus in [0,1]:
			f.reset(120)
			f.dummy.hp = cap+plus
			f.cast(3)
			f.advance(60)
			check((f.dummy.hp == 0)==(plus==0) and (f.remaining("A0E2")==0)==(plus==0),"culling threshold")
	f.scepter = false
	f.reset(150)
	for i in 19: f.strike(f.dummy,f.hero)
	check(f.total>0 and f.hits==1,"helix cumulative probability and internal cooldown")
	f.select("U00F",16,false)
	f.reset(700)
	var creep := f.summon("阻挡",1,Vector2(300,0),500,0,10)
	f.cast(0)
	f.advance(130)
	check(f.hits==0 and creep.hp==140 and creep.pos.x<85,"first collision only")
	f.reset(700)
	f.cast(0)
	f.advance(128)
	check(f.total==360 and f.gap()<=80,"pure hook returns victim")
	f.cast(1)
	f.advance(60)
	check(f.hero.hp<f.hero.max_hp and f.hits==6,"rot damages both five times per second")
	f.cast(1)
	f.cast(3)
	f.advance(44)
	f.stop()
	var before := f.total
	f.advance(160)
	check(f.total==before and not f.disabled(f.dummy),"stop releases victim")
	f.select("Edem",16,false)
	f.strike(f.hero,f.dummy)
	check(f.dummy.mp==f.dummy.max_mp-64 and f.hits==2,"mana break")
	f.cast(3)
	f.advance(50)
	check(is_equal_approx(f.last_hit,64.0*1.1*0.75),"mana void")
	f.hit(f.hero,100,"magic",0,f.dummy)
	check(is_equal_approx(f.hero.max_hp-f.hero.hp,37.5),"multiplicative magic resistance")
	f.select("H000",16,false)
	f.reset(120)
	f.hero.hp = 15
	f.cast(1)
	f.advance(56)
	check(f.hero.hp>0 and f.hero.hp<15 and f.total==300,"double edge nonlethal")
	f.select("H001",16,false)
	f.cast(3)
	f.advance(75)
	check(f.attack_damage(f.hero,100)==300,"god strength")
	f.select("Huth",16,false)
	f.dummy.hp = 10000
	f.cast(1)
	f.advance(55)
	for i in 6: f.strike(f.hero,f.dummy)
	check(not f.has(f.hero,"超强力量") and f.stat(f.dummy,"swipes")==6,"overpower consumption")
	f.advance(901)
	check(f.stat(f.dummy,"swipes")==0,"swipes expire after 15s")
	f.select("Ewar",16,false)
	f.reset(700)
	f.cast(1)
	f.advance(50)
	check(f.gap()<90 and f.stat(f.hero,"ias")==130,"phantom strike")
	f.select("Hjai",16,false)
	f.cast(1)
	f.advance(241)
	check(f.total==225 and f.hits==6,"six frostbite ticks")
	f.reset()
	f.cast(3)
	f.advance(105)
	f.stop()
	before = f.total
	f.advance(340)
	check(f.total==before,"interrupted freezing field")
	print("vanguard: failures=",failures)
	quit(int(failures>0))
