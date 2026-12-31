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
	var f := Field.new("O00P")
	var norm := f.Book.stats("O00P",16,f.ranks)
	var h := f.hero
	check(h.base.agi==norm.agi+6 and h.base.str==norm.str+6,"morph permanent stats")
	f.cast(2)
	f.advance(58)
	f.cast(2)
	check(h.base.str==norm.str-4 and h.base.agi==norm.agi+16,"ten shifts per second")
	f.cast(4)
	f.advance(58)
	f.cast(4)
	check(h.base.str==norm.str+6 and h.base.agi==norm.agi+6,"morph reversal")
	f.cast(3)
	f.advance(60)
	check(f.casts[3].id=="A0GC" and f.units.size()==3,"replicate")
	var at: Vector2 = f.units[2].pos
	check(f.cast(3) and f.hero.pos==at and f.remaining("A0G8")>70,"morph to replica")
	f.select("HC49",16,false)
	f.reset(160)
	f.cast(0)
	f.advance(60)
	check(f.units.size()==5,"songstress mirror images")
	f.cast(3)
	f.advance(85)
	check(f.disabled(f.dummy) and f.hit(f.dummy,200,"测试",2)==0,"song immunity")
	check(f.cast(3) and not f.disabled(f.dummy),"end song")
	f.cast(2)
	f.advance(60)
	check(is_equal_approx(f.stat(f.dummy,"armor"),-5),"rip tide armor")
	f.select("Ogrh",16,false)
	f.reset(550)
	f.attack()
	f.advance(14)
	check(f.speed(f.hero)>600,"phantom rush")
	f.stop()
	f.cast(1)
	f.advance(100)
	check(f.units.size()==4 and f.alive(f.units[3]),"doppelganger pair")
	f.select("H00V",16,false)
	f.dummy.hp = 9000
	var mp: float = f.hero.mp
	f.cast(2)
	check(is_equal_approx(f.hit(f.hero,250,"测试",2,f.dummy),100) and is_equal_approx(f.hero.mp,mp-60),"mana shield")
	f.cast(3)
	f.advance(180)
	check(f.has(f.dummy,"石化") and f.hit(f.dummy,120,"测试")==0,"stone gaze")
	f.reset()
	f.dummy.dir = Vector2.RIGHT
	f.cast(3)
	f.advance(220)
	check(not f.has(f.dummy,"石化"),"turn away avoids gaze")
	f.select("Eevi",16,false)
	f.reset(200)
	f.hero.hp *= 0.1
	f.dummy.hp *= 0.7
	f.cast(3)
	f.advance(40)
	check(absf(f.hero.hp/f.hero.max_hp-0.7)<0.01 and absf(f.dummy.hp/f.dummy.max_hp-0.2)<0.001,"sunder minimum")
	f.select("U00A",16,false)
	f.cast(3)
	f.advance(60)
	check(f.units.size() in [5,6],"phantasm chance")
	f.select("N0MK",16,false)
	var body := f.hero
	f.cast(0)
	f.advance(55)
	f.cast(3)
	f.advance(55)
	var saved: float = body.mp
	check(f.casts.size()==5 and f.cast(4) and f.hero!=body and f.remaining("A2M1")==0,"control independent double")
	check(f.cast(0),"independent flux")
	f.advance(50)
	check(body.mp==saved and f.hero.mp<saved-60,"double spends own mana")
	check(f.cast(3) and f.hero==body and f.remaining("A2M1")>15,"return to original cooldowns")
	f.cast(4)
	f.advance(1200)
	check(f.hero==body and f.casts.size()==4 and f.units.size()==2,"double expires while selected")
	f.select("E02H",16,false)
	f.dummy.hp = 4000
	for i in 3:
		f.cast(2)
		f.advance(205)
	check(f.hits==3 and f.dummy.poison_layers==3,"poison builds")
	f.cast(4)
	check(f.total==(150+4*65)*0.75,"early detonation")
	f.advance(620)
	check(f.hits==4,"no duplicate delayed detonation")
	f.scepter = true
	f.reset()
	for i in 3:
		check(f.cast(3),"three purge charges")
		f.advance(50)
	check(f.state.A2XI.stock==0 and not f.cast(3),"purge stock empty")
	f.advance(2350)
	check(f.state.A2XI.stock==1,"purge refresh timing")
	print("mirror: failures=",failures)
	quit(int(failures>0))
