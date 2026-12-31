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
	var f := Field.new("Hmbr")
	f.pack=true
	f.reset(200)
	f.cast(0)
	f.advance(150)
	check(f.hits==2 and f.units[2].hp<400 and f.units[3].hp<400,"arc plus static field")
	f.select("Ulic",16,false)
	f.dummy.hp = 10000
	f.units[2].hp = 10000
	f.units[3].hp = 0
	f.cast(3)
	f.advance(420)
	check(f.hits==5 and f.total==1725,"ten jumps, two units")
	f.reset()
	f.hero.mp = 100
	f.cast(2)
	f.advance(50)
	check(f.hero.mp>450 and not f.cast(2),"sacrifice")
	f.select("H0DO",16,false)
	f.dummy.hp = 10000
	var extra := f.unit("H004",6,[1,1,1,1],1,Vector2(200,0))
	f.cast(3)
	f.advance(180)
	check(f.hits==22 and absf(f.total-525)<0.01 and absf(extra.hp-extra.max_hp+525)<0.01,"flare split evenly")
	f.select("UC18",16,false)
	f.hero.mp = 100
	f.cast(2)
	f.advance(63)
	f.stop()
	var mp: float = f.dummy.mp
	f.advance(70)
	check(mp>0 and mp<f.dummy.max_mp and f.dummy.mp==mp,"drain stops")
	f.scepter = true
	f.select("UC01",16,false)
	f.cast(3)
	f.advance(99)
	check(f.total==575 and f.remaining("A306")>38,"6.83d sonic wave upgrade")
	f.select("Hvwd",16,false)
	f.reset(700)
	f.cast(3)
	f.advance(64)
	check(f.hero.pos==Vector2(700,0) and f.dummy.pos==Vector2.ZERO,"swap")
	f.select("Orkn",16,false)
	f.cast(3)
	f.advance(145)
	check(f.units.size()==15 and f.total>0,"ten wards")
	f.select("Hmkg",16,false)
	f.hero.mp = 500
	check(f.cast(4),"percentage cost recalculated before order")
	f.advance(130)
	check(f.hits>=1 and f.state.last.cost==floori(f.state.last.before*0.6),"unrefined fireblast")
	print("tempest: failures=",failures)
	quit(int(failures>0))
