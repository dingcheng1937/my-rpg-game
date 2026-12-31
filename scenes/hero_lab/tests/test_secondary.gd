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
	check(f.received==337.5 and f.history[0].text.begins_with("自身受伤") and "337.50" in f.message,"actual incoming damage")
	check(f.history[1].text.begins_with("靶子 · 神灭斩"),"target release logged once")
	check(f.state.foe_last.id=="A01P" and is_equal_approx(f.dummy.mp,mp-280),"uses target mana and tracks last")
	check(not f.cast_target(3) and f.opponent.remaining("A01P")>0,"independent target cooldown")
	f.reset()
	check(f.opponent==null and not f.state.has("foe_last") and f.received==0,"reset clears guest")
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
	f.select("H004",6,false)
	f.target_code = "E02X"
	f.reset(450)
	check(f.cast(3),"player laguna on dormant Rubick")
	f.advance(75)
	check(f.opponent==null and f.total==337.5 and not f.has(f.dummy,"失效力场"),"no premature null field")
	check(f.cast_target(3),"target can steal the previous player spell")
	f.advance(100)
	check(f.opponent.casts.size()==5 and f.opponent.casts[4].id=="A01P" and f.has(f.dummy,"失效力场"),"target copied laguna")
	f.dummy.mp = maxf(f.dummy.mp,280)
	hp = f.hero.hp
	check(f.cast_target(4),"target releases borrowed laguna")
	f.advance(50)
	check(f.hero.hp<hp-332 and f.state.foe_last.id=="A01P" and not f.state.has("stealable"),"borrowed spell returns to player")
	f.reset()
	check(not f.cast_target(3),"reset discards pending steal")
	f.target_code = "H00H"
	f.reset()
	check(f.cast_target(2),"target ward")
	f.advance(60)
	hp = f.hero.hp
	check(f.cast(3),"player spell in enemy ward")
	f.advance(60)
	check(hp-f.hero.hp>205 and f.opponent.state.foe_last.id=="A01P","opposing ward reacts to caster")
	check(f.hero.team==0 and f.dummy.team==1,"nested reaction preserves teams")
	f.select("H004",16,false)
	f.target_code = "E02I"
	f.reset()
	f.cast_target(2)
	f.advance(60)
	check(f.units.size()==3 and f.units[2].team==1,"summoned unit retains opposing team")
	f.target_code = "Nfir"
	f.reset(450)
	var defense := f.armor(f.hero)
	f.advance(60)
	check(f.armor(f.hero)==defense,"passive is opt-in")
	check(f.activate_target(),"enable target without casting")
	f.advance(1)
	check(f.armor(f.hero)==defense-3 and f.has(f.hero,"魔王降临"),"target presence aura")
	check(not f.state.has("foe_last") and f.dummy.mp==f.dummy.max_mp and not f.counter,"no invented spell, mana or attack")
	f.hero.hp = 10.0
	f.cast_target(1)
	f.advance(134)
	check(not f.alive(f.hero) and f.opponent.state.souls==12,"opposing Shadow Fiend receives souls")
	f.reset()
	check(f.armor(f.hero)==defense and not f.has(f.hero,"魔王降临") and not f.opponent,"reset returns to passive dummy")
	f.target_code = "E032"
	f.reset(450)
	check(f.state.trees.size()==3 and f.opponent==null,"trees visible before target activation")
	check(f.cast_target(1),"opponent auto-aims chain")
	f.advance(100)
	check(f.state.trees.size()==2 and f.dummy.pos.x<0 and f.hero.hp<f.hero.max_hp,"chain crosses caster")
	f.scepter = true
	f.select("Hamg",16,false)
	var tree: Vector2 = f.state.trees[1]
	check(f.cast(4,tree),"player places eyes")
	f.advance(145)
	check(tree in f.state.eyes and f.cast_target(1,tree),"target chooses tree with eyes")
	f.advance(120)
	check(f.dummy.pos==tree and f.state.eyes.is_empty() and tree not in f.state.trees,"tree cut removes eyes")
	f.scepter = false
	f.select("Emns",16,false)
	f.cast(0)
	f.advance(60)
	check(f.has(f.dummy,"发芽") and f.state.trees.size()==11,"enemy trapped in sprout")
	check(f.cast_target(0),"target cuts sprout")
	f.advance(50)
	check(not f.has(f.dummy,"发芽") and f.state.trees.size()<=3,"tree cut frees target")
	f.advance(280)
	check(f.state.trees.size()<=3,"expiry never removes unrelated trees")
	f.select("H004",16,false)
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
