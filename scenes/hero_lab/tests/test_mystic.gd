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
	var f := Field.new("Hamg")
	f.scepter = true
	f.reset(450)
	f.hero.hp -= 500
	f.cast(1)
	f.advance(390)
	check(f.hits==6 and is_equal_approx(f.total,270),"seed pulses")
	check(f.hero.hp>f.hero.max_hp-150,"seed homing heal")
	f.cast(2)
	f.advance(50)
	for i in 7: check(f.hit(f.hero,50,"测试",2,f.dummy)==0,"living armor charge")
	check(f.hit(f.hero,50,"测试",2,f.dummy)==50,"living armor depleted")
	f.reset(700)
	var tree: Vector2 = f.state.trees[-1]
	f.cast(4,tree)
	f.advance(220)
	check(f.state.eyes.size()==1,"eye on selected tree")
	f.move(Vector2(-260,0))
	f.advance(235)
	f.cast(3)
	f.advance(105)
	check(f.has(f.dummy,"缠绕") and f.total>0 and f.gap()>700,"eye extends overgrowth")
	f.scepter = false
	f.select("Harf",16,false)
	f.reset(200)
	f.cast(0)
	f.advance(60)
	check(f.total==360,"purification pure damage")
	f.select("Udea",16,false)
	f.cast(1)
	f.advance(40)
	check(f.hit(f.hero,250,"测试",2,f.dummy)==50 and f.total==150,"shield explodes and passes remainder")
	f.hero.hp = 450
	f.hit(f.hero,100,"测试",2,f.dummy)
	f.hit(f.hero,190,"测试",2,f.dummy)
	check(f.hero.hp==540 and f.has(f.hero,"回光返照"),"below 400 damage to heal")
	f.reset()
	f.disable(f.hero,3)
	check(f.cast(3) and not f.disabled(f.hero),"borrowed time removes stun on demand")
	f.select("N01W",16,false)
	f.cast(1)
	f.advance(60)
	f.hit(f.hero,5000,"测试",2,f.dummy)
	check(f.hero.hp==1,"grave floor")
	f.advance(300)
	f.hit(f.hero,5000,"测试",2,f.dummy)
	check(not f.alive(f.hero),"grave expires")
	f.select("E01A",16,false)
	f.cast(3)
	f.advance(120)
	f.stop()
	f.advance(90)
	var done := f.hits
	f.advance(120)
	check(done>0 and f.hits==done and f.units.size()==2,"ward disappears on interruption")
	f.select("Oshd",16,false)
	f.cast(2)
	f.advance(95)
	f.strike(f.hero,f.dummy)
	f.advance(45)
	check(f.has(f.hero,"睡眠") and not f.has(f.dummy,"睡眠"),"nightmare transfers")
	f.reset()
	f.cast(2)
	f.advance(65)
	check(f.casts.size()==5 and f.cast(4) and not f.has(f.dummy,"睡眠"),"wake early")
	f.select("U00E",16,false)
	f.dummy.hp -= 400
	f.cast(3)
	f.advance(55)
	check(f.hits==0,"scythe delay")
	f.advance(75)
	var pulse: float = f.dummy.max_hp*0.015
	check(absf(f.total-2*pulse-(400+pulse)*0.9*0.75)<0.01,"use missing hp at execution")
	f.select("N0MD",16,false)
	f.hero.hp = 600
	f.hero.base.hp_regen = 0
	f.cast(3)
	f.advance(80)
	f.hit(f.hero,300,"测试",2,f.dummy)
	f.heal(f.hero,190)
	check(f.hero.hp==600,"delayed health")
	f.advance(550)
	check(f.hero.hp==680,"promise doubles healing before settling")
	f.reset()
	f.hero.hp = 500
	f.cast(1,f.hero.pos)
	f.advance(55)
	f.cast(2,f.hero.pos)
	f.advance(100)
	check(f.hero.hp>540 and f.hits==0,"edict wards off fire on ally")
	f.cast(0)
	f.advance(95)
	f.stop()
	f.advance(45)
	check(f.total==225 and f.has(f.dummy,"缠绕"),"release fortune early")
	f.pack = true
	f.select("N0M7",16,false)
	f.cast(1)
	f.advance(120)
	check(f.hits==0 and f.units[2].hp==210 and f.units[3].hp==210,"splinter spares main target")
	f.cast(3)
	f.advance(145)
	check(f.hits>0 and f.has(f.dummy,"冻结"),"curse turns creeps against their hero")
	f.reset()
	f.cast(2,f.hero.pos)
	f.advance(70)
	check(f.hit(f.hero,100,"测试",1,f.dummy)==0 and f.hit(f.hero,100,"测试",0,f.dummy)==75,"embrace blocks only physical")
	print("mystic: failures=",failures)
	quit(int(failures>0))
