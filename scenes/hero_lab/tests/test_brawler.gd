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
	var f := Field.new("N016")
	f.reset(200)
	var base: float = f.hero.max_hp
	f.cast(1)
	f.advance(39)
	check(f.remaining("A21M")>16 and is_equal_approx(f.stat(f.dummy,"move"),-0.3),"ranged slow")
	check(f.cast(0) and f.hero.base.reach==128 and f.hero.max_hp==base+100,"melee stats")
	check(f.cast(1),"axes have independent cooldowns")
	f.advance(110)
	check(f.stat(f.dummy,"miss")==0.6 and f.hits==2,"two forms hit only once each")
	f.cast(0)
	check(f.hero.max_hp==base and not f.cast(1),"switch back keeps ranged cooldown")
	f.select("Naka",16,false)
	f.cast(3)
	f.advance(60)
	f.hit(f.dummy,5000,"测试",2)
	check(f.hero.get("gold",0)==350,"track gold")
	f.select("Hlgr",16,false)
	f.cast(3)
	f.advance(90)
	check(f.casts[1].reach==400 and f.hero.base.reach==500 and f.stat(f.hero,"armor")==12,"dragon form")
	f.advance(3600)
	check(f.casts[1].reach==150 and f.hero.base.reach==128,"dragon reverts")
	f.select("H00Q",16,false)
	f.scepter = true
	f.reset(450)
	f.cast(3)
	f.advance(95)
	check(absf(f.total-f.dummy.max_hp*0.65*0.75)<0.01 and f.remaining("A0QR")<4 and f.gap()<125,"upgraded life break")
	f.scepter = false
	f.select("H008",16,false)
	f.hero.dir = Vector2.LEFT
	var back := f.hit(f.hero,450,"测试",2,f.dummy)
	check(is_equal_approx(back,270) and f.hits==1,"back procs quills")
	f.hero.dir = Vector2.UP
	check(is_equal_approx(f.hit(f.hero,100,"测试",2,f.dummy),80),"side mitigation")
	f.hero.dir = Vector2.RIGHT
	check(is_equal_approx(f.hit(f.hero,100,"测试",2,f.dummy),100),"front takes full damage")
	f.cast(1)
	f.advance(60)
	check(f.dummy.needles==2 and f.stat(f.hero,"dmg")==30,"auto quill stacks without warpath")
	f.advance(850)
	check(f.dummy.needles==0 and not f.has(f.hero,"战意"),"stacks expire")
	f.select("E02K",16,false)
	f.reset(125)
	f.cast(3)
	f.advance(60)
	f.move(Vector2(-300,0))
	check(not f.walking and not f.cast(0) and f.has(f.hero,"决斗") and f.hits>0,"duel lock and strikes")
	f.hit(f.dummy,8000,"测试",2)
	check(f.stat(f.hero,"dmg")==18 and not f.has(f.hero,"沉默"),"duel winner")
	f.select("Udre",16,false)
	f.cast(3)
	f.advance(60)
	check(f.stat(f.hero,"ias")==90 and f.has(f.hero,"夜幕降临"),"night")
	f.advance(3050)
	check(f.stat(f.hero,"ias")==0,"return to day")
	f.select("NC00",16,false)
	for mana in [159,160]:
		f.reset()
		f.hero.mp = mana
		f.hit(f.hero,8000,"测试",2,f.dummy)
		f.advance(179)
		check(not f.alive(f.hero),"reincarnate delay")
		f.advance(1)
		check(f.alive(f.hero)==(mana==160),"reincarnate threshold")
	f.hit(f.hero,8000,"测试",2,f.dummy)
	f.advance(185)
	check(not f.alive(f.hero),"reincarnation cooldown")
	f.select("O00J",16,false)
	f.reset(700)
	f.cast(0)
	f.advance(32)
	f.stop()
	var saved: Vector2 = f.hero.pos
	f.advance(90)
	check(saved.x>0 and saved==f.hero.pos and f.hits==0 and f.remaining("A1P8")>9,"cancel charge")
	f.select("H00T",16,false)
	f.reset(340)
	f.cast(1)
	f.advance(120)
	check(f.units.size()==10 and f.hits==1 and f.dummy.mp==f.dummy.max_mp-200,"cog shock")
	f.move(Vector2(350,0))
	f.advance(120)
	check(f.hero.pos.x<200,"ring blocks movement")
	f.advance(450)
	check(f.hero.pos.x>300 and f.units.size()==2,"cogs expire")
	print("brawler: failures=",failures)
	quit(int(failures>0))
