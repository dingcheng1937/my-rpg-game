extends SceneTree

const Field := preload("res://scenes/hero_lab/field.gd")
const Commands := preload("res://scenes/hero_lab/tests/commands.gd")
var failures := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ",label)


func _init() -> void:
	call_deferred("run")


func run() -> void:
	var f := Field.new("N01A")
	f.target_code = "H004"
	f.reset(450)
	var hp: float = f.hero.hp
	var mp: float = f.dummy.mp
	check(f.cast_target(3),"laguna order")
	f.advance(60)
	check(f.hero.hp<hp-330 and f.hero.hp>hp-338 and f.total==0,"enemy spell hits caster and not own health log")
	check(f.state.foe_last.id=="A01P" and is_equal_approx(f.dummy.mp,mp-280),"uses target mana and tracks last")
	check(not f.cast_target(3) and f.opponent.remaining("A01P")>0,"independent target cooldown")
	f.reset()
	check(f.opponent==null and not f.state.has("foe_last"),"reset clears guest")
	f.cast(2)
	f.advance(60)
	f.cast_target(0)
	f.advance(85)
	check(f.has(f.dummy,"沉默") and not f.has(f.dummy,"缴械") and f.total==225,"last word triggered by actual spell")
	check(not f.cast_target(1),"silence blocks target spell")
	f.select("H00H",16,false)
	f.cast(2)
	f.advance(55)
	f.cast_target(3)
	f.advance(60)
	check(is_equal_approx(f.total,367.5),"ward reaction uses actual mana")
	f.select("E002",16,false)
	f.cast_target(3)
	f.advance(60)
	check(f.total==97.5,"target spell triggers unstable current")
	f.select("U000",16,false)
	f.cast(2)
	f.advance(45)
	hp = f.hero.hp
	f.cast_target(3)
	f.advance(65)
	check(f.hero.hp==hp and f.hits==1 and f.has(f.dummy,"眩晕"),"target spell hits carapace")
	f.select("H004",16,false)
	f.target_code = "U000"
	f.reset()
	f.cast_target(2)
	f.advance(45)
	f.cast(3)
	f.advance(70)
	check(f.hits==0 and f.has(f.hero,"眩晕"),"reversed carapace")
	f.target_code = "E02I"
	f.reset()
	f.cast_target(2)
	f.advance(60)
	check(f.units.size()==3 and f.units[2].team==1,"summoned unit retains opposing team")
	f.reset()
	var count := 0
	for id in f.Book.HEROES:
		f.target_code = id
		for i in 4:
			f.reset(200)
			var side = f.prepare_opponent()
			var s: Dictionary = side.casts[i]
			if s.passive or not s.rank: continue
			f.dummy.mp = maxf(f.dummy.max_mp,s.cost)
			var point := Commands.prepare(f,side,s)
			f.state.erase("foe_last")
			check(f.cast_target(i,point),id+" "+s.id+" "+f.message)
			f.advance(155)
			check(f.state.get("foe_last",{}).get("id","")==s.id,id+" "+s.id+" no release")
			check(f.hero.team==0 and f.dummy.team==1 and is_finite(f.hero.hp),id+" team integrity")
			count += 1
	check(count==370,"target roster coverage")
	print("Opponent trials ",count)
	print("secondary: failures=",failures)
	quit(int(failures>0))
