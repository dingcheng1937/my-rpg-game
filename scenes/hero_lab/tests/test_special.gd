extends SceneTree

const Field := preload("res://scenes/hero_lab/field.gd")
const Invoke := preload("res://scenes/hero_lab/kits/invoke.gd")
var failures := 0


func _init() -> void:
	call_deferred("run")


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ",label)


func invoke(f, keys: Array) -> void:
	for i in keys: check(f.cast(i),f.message)
	check(f.cast(3),f.message)


func run() -> void:
	var f := Field.new("H00U",25)
	check(not f.cast(3) and f.hero.mp == 1248,"three orbs first")
	invoke(f,[2,2,2])
	check(f.stat(f.hero,"dmg")==63 and f.hero.mp==1168 and f.casts[4].id=="A0VG","observed Exort bonus and MP")
	check(f.cast(4),"sun strike")
	f.advance(101)
	check(f.hits==0,"before 1.7 seconds")
	f.advance(1)
	check(f.total==475 and f.hits==1,"pure damage on frame 102")
	f.advance(198)
	invoke(f,[1,0,2])
	check(f.casts.size()==6 and f.casts[5].id=="A0VG","two retained spells")
	f.advance(300)
	invoke(f,[2,2,2])
	check(f.casts[4].id=="A0VG" and not f.cast(4) and f.remaining("A0VG")==20,"cooldown survives rearrangement")
	f.scepter = true
	f.pack = true
	f.reset()
	invoke(f,[2,2,2])
	check(f.remaining("A21Y")==2 and f.hero.mp==f.hero.max_mp,"scepter spell")
	check(f.cast(4),"split")
	f.advance(103)
	check(is_equal_approx(f.total,475.0/3),"split among three targets")
	f.scepter = false
	f.pack = false
	for recipe in Invoke.SPELLS:
		f.reset(200)
		var keys := []
		for i in 3:
			for j in int(recipe / [100,10,1][i]) % 10: keys.append(i)
		invoke(f,keys)
		var id: String = Invoke.SPELLS[recipe][0]
		check(f.casts[4].id==id and f.cast(4),id)
		f.advance(204)
		match recipe:
			210: check(f.has(f.hero,"幽灵漫步") and f.stat(f.dummy,"move")<0,"ghost")
			21: check(f.stat(f.hero,"ias")==108 and f.stat(f.hero,"dmg")==101,"alacrity")
			102: check(f.units.size()==4 and f.stat(f.dummy,"armor")<=-2,"spirits")
			30: check(f.dummy.mp==0 and f.total==f.dummy.max_mp*0.5,"EMP")
			300:
				check(f.hits==1,"cold snap initial proc")
				f.hit(f.dummy,100,"second hit")
				check(f.hits==3,"one cold snap proc")
			_: check(f.total>0,"impact "+id)
	f.select("Nbbc",16,false)
	f.reset(200)
	check(f.cast(0),"blade fury")
	f.advance(290)
	check(f.hits==20 and f.total==525,"blade fury 20 x 35 x 75%")
	f.reset(276)
	f.cast(0)
	f.advance(320)
	check(f.hits==0,"beyond blade fury radius")
	f.hero.hp = 100
	f.cast(1)
	f.advance(100)
	check(f.hero.hp>140,"healing ward")
	f.reset(200)
	f.dummy.hp = 20000
	check(f.cast(3),"omnislash")
	f.advance(270)
	var count := 0
	for log in f.history:
		if log.text.begins_with("无敌斩   物理"): count += 1
	check(count==9 and not f.has(f.hero,"无敌"),"nine slashes plus attacks")
	f.select("H00I",25,false)
	f.reset(400)
	check(f.units.size()==5 and f.casts.size()==6,"three duplicates")
	f.cast(1)
	f.advance(89)
	check(f.hits==0,"poof wait")
	f.advance(1)
	check(f.hits==2 and f.total==210,"poof two endpoints")
	f.reset(401)
	f.cast(1,f.hero.pos)
	f.advance(92)
	check(f.hits==0,"outside 400")
	f.reset(200)
	f.cast(1)
	f.advance(10)
	f.stop()
	f.advance(100)
	check(f.hits==0,"cancel channel")
	f.scepter = true
	f.reset()
	check(f.units.size()==6,"four duplicates with scepter")
	f.cast(5)
	f.advance(91)
	check(f.hits==8,"simultaneous poof")
	f.hit(f.units[2],30000,"test",2,f.dummy)
	check(not f.alive(f.hero),"shared death")
	print("Special: 10 recipes, invocation queue, slashes, duplicates, failures=",failures)
	quit(int(failures>0))
