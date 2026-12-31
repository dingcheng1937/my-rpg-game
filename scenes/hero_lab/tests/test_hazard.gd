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
	var f := Field.new("E00P")
	f.cast(1)
	f.dummy.pos.y += 400
	f.advance(75)
	check(f.hits==0,"ice path misses")
	f.dummy.pos.y = 0
	f.advance(10)
	check(f.has(f.dummy,"冻结") and f.total==37.5,"late ice path entry")
	f.advance(120)
	check(not f.has(f.dummy,"冻结") and f.hits==1,"shared expiry")
	f.select("E02J",16,false)
	f.reset(700)
	f.advance(260)
	f.dummy.pos.x = 130
	f.cast(1)
	f.advance(125)
	check(f.dummy.pos.x==700,"glimpse")
	f.counter = true
	f.reset()
	f.cast(2,Vector2(740,0))
	f.advance(95)
	f.dummy.pos = Vector2(500,0)
	f.advance(120)
	check(f.dummy.pos.x>=415 and f.dummy.pos.x<430,"fence prevents crossing")
	f.advance(215)
	check(f.gap()<250,"fence expires")
	f.counter = false
	f.select("N00R",16,false)
	f.cast(3)
	f.advance(65)
	check(f.casts[3].id=="A2MB" and f.cast(3),"cancel rift")
	f.advance(280)
	check(f.hero.pos==Vector2.ZERO,"canceled gate")
	f.reset()
	f.cast(3)
	f.advance(280)
	check(f.hero.pos==f.state.anchor.pos,"rift teleports")
	f.select("Ekee",16,false)
	f.reset(200)
	f.dummy.hp = 5500
	f.cast(3)
	f.advance(185)
	var hits := f.hits
	f.cast(3)
	f.advance(120)
	check(hits>=3 and f.hits==hits,"toggle nova")
	f.select("UC76",16,false)
	check(f.casts[0].cost==140 and f.casts[0].cd==4 and f.casts[1].cost==55,"witchcraft reductions")
	f.hero.hp = 100
	f.hero.base.hp_regen = 0
	f.cast(3)
	f.advance(1600)
	check(f.total>0 and f.hero.hp==100,"spirits delay")
	f.advance(300)
	check(absf(f.hero.hp-100-f.total*0.25)<0.001,"spirits heal actual")
	f.select("EC57",16,false)
	f.dummy.hp = 110
	f.cast(3)
	f.advance(1150)
	check(f.alive(f.dummy) and f.dummy.hp<2,"nova cannot kill")
	f.select("N0HP",16,false)
	f.reset(450)
	f.cast(0)
	f.advance(80)
	f.dummy.pos.x = 1350
	f.advance(230)
	check(f.hits==1 and not f.has(f.dummy,"冻结"),"cold feet escape")
	f.reset()
	f.cast(3)
	f.advance(40)
	check(f.casts[3].id=="A1MN","ice tracer replaces cast")
	if f.state.has("tracer"):
		f.dummy.pos.x = 1500*(f.clock-f.state.tracer.at)
		f.cast(3)
		f.advance(60)
		var hp: float = f.dummy.hp
		f.heal(f.dummy,300)
		check(f.hits>=1 and f.dummy.hp==hp and f.casts[3].id=="A1MI","release and anti heal")
		f.hit(f.dummy,f.dummy.hp-f.dummy.max_hp*0.10,"测试",2)
		check(not f.alive(f.dummy),"shatter")
	f.select("UC60",16,false)
	f.hit(f.hero,230,"测试",2,f.dummy)
	check(f.state.layers==3 and f.state.charges==2,"cloak loses layer and souls build")
	f.cast(1)
	f.advance(80)
	check(f.state.charges==0 and f.total==112.5,"soul assumption consumes charges")
	f.advance(300)
	check(f.state.layers==4,"cloak recharge")
	f.scepter = true
	f.reset()
	f.cast(3)
	f.advance(60)
	check(f.units.size()==5 and f.casts.size()==5,"scepter adds familiar")
	check(f.cast(4) and f.has(f.units[2],"无敌"),"stone form")
	f.select("H00N",16,false)
	f.cast(3)
	f.advance(70)
	check(f.total>=112.5 and f.units.size()==3 and f.units[2].kind=="幻象","enemy wall image")
	f.advance(140)
	check(f.units.size()==3,"only one active wall replica per target")
	print("hazard: failures=",failures)
	quit(int(failures>0))
