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
	var f := Field.new("UC42")
	f.target_code = "H004"
	f.scepter = true
	f.reset(450)
	f.dummy.max_hp = 5000
	f.dummy.hp = 5000
	f.cast(3)
	f.advance(1200)
	check(f.state.doom.left==160 and f.total==19*80 and not f.cast_target(0),"doom pauses inside 900 and silences")
	f.hero.pos = Vector2(-500,0)
	f.advance(960)
	check(not f.silenced(f.dummy) and not f.state.has("doom"),"expires after sixteen seconds away")
	f.reset()
	f.cast(2)
	f.advance(65)
	check(f.hits==1 and f.total==206.25,"level ten not divisible by three")
	f.reset()
	f.dummy.level = 25
	f.cast(2)
	f.advance(65)
	check(f.hits==2 and is_equal_approx(f.total,206.25+f.dummy.max_hp*0.15),"level 25 bonus")
	f.pack = true
	f.select("E01C",16,false)
	f.cast(0)
	f.advance(60)
	f.hit(f.units[2],100,"测试",2)
	check(f.total==25 and f.units[3].hp==525,"bonds share only once")
	f.cast(3)
	f.advance(100)
	check(f.units.size()==7 and f.units[-1].max_hp==1125 and f.units[-1].base.low==94,"two weaker golems")
	f.reset()
	f.cast(2)
	f.advance(265)
	check(f.stat(f.dummy,"move")<=-0.839,"upheaval cap")
	f.stop()
	f.advance(190)
	check(not f.has(f.dummy,"剧变"),"slow ends after stop")
	f.select("H00R",16,false)
	var start: int = f.hero.base.str
	var other: int = f.dummy.base.str
	f.cast(0)
	f.advance(54)
	check(f.hero.base.str==start+4 and f.dummy.base.str==other-4,"decay")
	f.advance(2400)
	check(f.hero.base.str==start and f.dummy.base.str==other,"independent decay rollback")
	f.reset()
	f.cast(1)
	f.advance(54)
	check(f.total==67.5 and f.units[2].hp==520,"soul rip excludes caster and main victim")
	f.reset()
	f.cast(2)
	f.advance(60)
	check(f.units.size()==9 and f.units[5].name=="墓碑" and f.units[6].hunt==f.dummy,"zombies seek assigned targets")
	f.advance(180)
	check(f.units.size()>=12 and f.stat(f.dummy,"move")<0,"second zombie spawn")
	f.hit(f.units[5],10000,"测试",2,f.dummy)
	f.advance(14)
	check(f.units.size()==5,"tombstone cleanup")
	f.select("Uktl",16,false)
	f.cast(0)
	f.advance(300)
	check(f.hits==3 and f.total==157.5,"three malefice pulses")
	f.reset()
	f.dummy.max_hp = 10000
	f.dummy.hp = 10000
	f.cast(1)
	f.advance(670)
	check(f.units.size()==10 and f.units[-1].name=="虚灵体","conversion three units split once")
	f.reset(200)
	f.dummy.max_hp = 10000
	f.dummy.hp = 10000
	f.cast(3)
	f.advance(290)
	check(f.hits==8 and is_equal_approx(f.total,4*(112.5+525)),"black hole and midnight pulse")
	f.select("U008",16,false)
	f.cast(0)
	f.advance(55)
	check(f.units.size()==7 and f.units[-1].resist==0.8,"wolves")
	f.cast(3)
	f.advance(140)
	f.buff(f.hero,"减速",15,{"move":-0.9})
	check(f.speed(f.hero)==650 and f.speed(f.units[-1])==650,"constant wolf speed")
	f.advance(1200)
	check(f.speed(f.hero)<650,"wolf form ends")
	f.select("U006",16,false)
	f.cast(1)
	f.advance(62)
	check(f.state.A2ZS.stock==0 and not f.cast(1) and f.has(f.hero,"蛛网"),"web charge consumed")
	f.advance(2340)
	check(f.state.A2ZS.stock==1 and f.cast(1),"web recharge at forty seconds")
	f.advance(9650)
	check(f.state.A2ZS.stock==4,"web charge cap")
	f.reset()
	f.dummy.hp = 150
	f.cast(0)
	f.advance(90)
	check(f.units.size()==9 and f.units[-1].name=="蜘蛛幼虫","on-kill spiderlings")
	print("legion: failures=",failures)
	quit(int(failures>0))
