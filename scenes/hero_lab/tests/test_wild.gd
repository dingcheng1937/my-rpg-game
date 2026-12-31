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
	var f := Field.new("Emoo")
	f.reset(450)
	check(f.cast(3),"impetus")
	f.advance(95)
	check(is_equal_approx(f.last_hit,112.5) and f.hits==2,"distance pure damage plus regular attack")
	f.reset(200)
	f.strike(f.dummy,f.hero)
	f.advance(45)
	check(f.stat(f.dummy,"ias")==-120,"untouchable")
	f.hero.hp -= 450
	var before := float(f.hero.hp)
	f.cast(2)
	f.advance(90)
	check(f.hero.hp-before>=90,"nine wisps")
	f.select("N01O",16,false)
	f.cast(0)
	f.advance(42)
	var b: Dictionary = f.state.bear
	check(b.max_hp==2700 and b.base.low==68 and b.base.speed==380,"bear stats and synergy")
	check(f.cast(1),"rabid")
	f.advance(35)
	check(f.stat(b,"ias")==40 and f.stat(f.hero,"ias")==40,"both buffed")
	before = f.hero.max_hp
	f.cast(3)
	f.advance(165)
	check(f.hero.max_hp==before+1000 and f.casts.size()==6,"form and battle cry")
	f.cast(5)
	f.advance(20)
	check(f.stat(b,"dmg")==100 and f.stat(f.hero,"armor")==23,"cry")
	var hp: float = f.hero.hp
	f.hit(b,9999,"测试",2,f.dummy)
	check(is_equal_approx(hp-f.hero.hp,f.hero.max_hp*0.1) and f.casts.size()==5,"bear death")
	f.cast(3)
	f.advance(165)
	check(f.hero.max_hp==before and f.casts.size()==4,"human restored")
	f.select("Emns",16,false)
	f.reset(450)
	f.cast(0)
	f.advance(55)
	check(f.state.trees.size()==11 and f.has(f.dummy,"发芽"),"sprout trees")
	f.cast(2)
	f.advance(40)
	check(f.state.trees.size()==6 and not f.has(f.dummy,"发芽") and f.units.size()==7,"five treants")
	f.reset(450)
	f.cast(1,Vector2(999,0))
	f.advance(65)
	check(f.hero.pos==Vector2.ZERO,"teleport windup")
	f.advance(30)
	check(f.hero.pos==Vector2(999,0),"teleported")
	f.scepter = true
	f.pack = true
	f.select("H00A",16,false)
	var add: Dictionary = f.units[2]
	check(f.cast(2,add.pos),"persuasion order")
	f.advance(55)
	check(add.team==0 and add.max_hp==850,"convert with HP")
	add.hp = 180
	var ally := f.ally()
	hp = ally.hp
	f.cast(3)
	f.advance(60)
	check(add.hp==850 and ally.hp==minf(hp+400,ally.max_hp) and f.casts[3].cd==30,"hand of god")
	f.select("Npbm",16,false)
	f.dummy.hp = 50000
	f.dummy.max_hp = 50000
	f.cast(3)
	f.advance(48)
	check(f.casts.size()==6 and f.state.split.size()==3 and f.has(f.hero,"禁锢"),"primal split")
	f.cast(4)
	f.advance(48)
	check(f.has(f.dummy,"眩晕"),"earth hurl")
	var last: Dictionary = f.state.split[2]
	for i in 2: f.state.split[i].hp = 0
	f.advance(18*60+26)
	check(f.alive(f.hero) and f.hero.pos==last.pos and f.casts.size()==4,"return to survivor")
	f.reset()
	f.cast(3)
	f.advance(48)
	for part in f.state.split: part.hp = 0
	f.advance(10)
	check(not f.alive(f.hero),"no survivor")
	f.select("H00D",16,false)
	f.cast(0)
	f.advance(120)
	check(f.hits==2 and f.last_hit>0 and f.last_hit<160,"two axes once each, physical")
	f.reset()
	f.cast(2)
	f.advance(45)
	f.cast(4)
	f.advance(105)
	check(f.units.size()==7 and f.stat(f.dummy,"ias")==-40 and f.stat(f.units[-1],"ias")==45,"hawk and boar")
	print("wild: failures=",failures)
	quit(int(failures>0))
