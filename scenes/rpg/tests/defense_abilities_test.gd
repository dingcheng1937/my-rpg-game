extends SceneTree
## Stage targets, then use real party commands, ticks, spell impacts and fog.
const Abilities = preload("res://scenes/rpg/defense/abilities.gd")
const Queue = preload("res://scenes/rpg/tactics/command_queue.gd")
const DT := 1.0 / 60.0
var checks := 0
var failures := 0


class Arena extends Abilities:
	func _setup_world() -> void:
		# A remote camp keeps the battlefield live between staged encounters.
		_create_squad(SPAWN+Vector2.LEFT*1100,1,false,"G",true)

	func _resolve_encounter() -> void:
		pass

	func target(point: Vector2, role := "G") -> Dictionary:
		var group := _create_squad(point,5,false,role,true)
		var foe: Dictionary = group.members[0]
		foe.special = ""
		foe.speed = 0.0
		foe.timer = 100.0
		return foe


func _initialize() -> void:
	for test in [_post,_vault,_seal,_orders,_recovery]:
		_check(test.call() == true,"%s completed" % test.get_method())
	print("RPG defense abilities: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _post() -> bool:
	var b := Arena.new()
	var h := b.party[0]
	var post := b.fire_pos + Vector2.RIGHT*85
	b.party[1].pos += Vector2.UP*600
	b.party[2].pos += Vector2.DOWN*600
	_check(b.abilities()[1].name == "驻防" and b.radius(1) == b.GUARD_RADIUS, "guard W preview")
	_check(not b.command("ability",post+Vector2.RIGHT*90), "cannot post in the wilderness")
	_check(b.command("ability",post) and h.guarding and h.guard_pos == post, "assign a post")
	var decoy := b.target(post+Vector2.UP*70)
	var siege := b.target(post+Vector2.RIGHT*155)
	siege.siege = true
	b.select_member(1)
	b.step(1.5)
	_check(h.target_id == siege.id and siege.hp < siege.max_hp, "guard intercepts the siege unit off camera")
	_check(decoy.hp == decoy.max_hp and h.potions == 2 and h.mp == h.max_mp, "no accidental attack or supplies")
	siege.pos = post+Vector2.RIGHT*360
	decoy.pos = post+Vector2.DOWN*360
	b.step(2.0)
	_check(h.pos.distance_to(post)<2 and h.target_id == -1 and h.guarding, "return when both foes leave")
	decoy.pos = post+Vector2.RIGHT*136
	decoy.hp = 1
	b.step(4.0)
	_check(decoy.hp == 0 and h.pos.distance_to(post)<2 and h.guarding, "return after a kill")
	_check(b.command_for(h,"stop") and not h.guarding, "stop dismisses the guard")
	_check(b.command_for(h,"ability",post) and b.command_for(h,"move",post+Vector2.LEFT*150), "reassign and leave")
	b.step(2.0)
	_check(not h.guarding and h.pos.x < post.x-100, "explicit move releases the post")
	return true


func _vault() -> bool:
	var b := Arena.new()
	b.select_member(1)
	var h := b.hero
	var origin := b.SPAWN+Vector2(750,0)
	h.pos = origin
	h.timer = 4.0
	var price := b.cost(1)
	var near := b.target(origin+Vector2.RIGHT*68)
	var far := b.target(origin+Vector2.RIGHT*425)
	_check(b.abilities()[1].name == "逐风步" and price == 45, "vault data from Ranger")
	var landing := b.ability_point(h,origin+Vector2.LEFT*500)
	_check(is_equal_approx(landing.distance_to(origin),b.reach(1)), "long click preview uses maximum reach")
	_check(not b.command("ability",origin+Vector2.LEFT*500), "raw destination beyond reach rejected")
	b.obstacles.append({"pos":landing,"radius":20.0,"kind":"rock"})
	_check(not b.command("ability",landing) and h.mp == h.max_mp, "blocked landing costs nothing")
	b.obstacles[0].pos = origin+Vector2.LEFT*70
	_check(b.command("ability",landing),"vault over cover")
	b.select_member(0)
	b.step(0.4)
	_check(h.pos.distance_to(landing)<1 and h.timer==0, "move once and reset attack")
	_check(h.mana_spent == price and h.cd[1]>0 and h.cd[0]==0 and h.fired==1, "original ranger pays for W only")
	_check(near.hp < near.max_hp and near.stun > 0 and far.hp == far.max_hp,"damage and stun at the origin")
	_check(h.pos.distance_to(far.pos) > b.Exploration.SIGHT and b.exploration.eyes.get("scout") == origin, "origin remains a fog source")
	_check(b.visible_at(far.pos) and b.pick(far.pos)==far.id, "scout grants targeting and vision")
	_check(b.command_for(h,"cast",h.pos+Vector2.UP*75),"Q remains usable after W")
	b.step(0.6)
	_check(h.cd[0]>0 and h.fired==2 and b.scout_pos == origin,"Q retains its original slot")
	b.step(b.scout_until-b.clock-DT)
	_check(b.command_for(h,"attack",far.pos,far.id), "enemy targetable until scout expires")
	b.step(DT*3)
	_check(not b.visible_at(far.pos) and b.pick(far.pos)==-1 and not b.exploration.eyes.has("scout"),"scout expiry removes targeting and sight")
	_check(h.order=="idle" and not b.command_for(h,"attack",far.pos,far.id), "lost target ends pursuit")
	return true


func _seal() -> bool:
	var b := Arena.new()
	b.select_member(2)
	var mage := b.hero
	mage.pos = b.SPAWN+Vector2(600,0)
	var aim: Vector2 = mage.pos+Vector2.RIGHT*145
	var group := b._create_squad(aim,6,false,"GH",true)
	var patient: Dictionary = group.members[0]
	var healer: Dictionary = group.members[1]
	patient.pos = aim+Vector2.RIGHT*29
	patient.hp -= 75
	patient.speed = 0.0
	patient.special = ""
	healer.pos = aim+Vector2.LEFT*29
	healer.victim = mage.id
	b._engage(group)
	_check(b.EnemyAI.begin(b.View.new(b,mage),healer,group,patient,"heal"), "healer starts a real channel")
	var outside := b.target(aim+Vector2.UP*120)
	_check(b.abilities()[1].name == "烬光阵" and b.command("ability",aim), "order the ground seal")
	b.step(0.4)
	_check(b.effects.size()==1 and b.effects[0].owner.id==mage.id and b.effects[0].pos==aim, "delayed effect snapshots owner and aim")
	b.select_member(0)
	b.step(0.3)
	_check(healer.hp==healer.max_hp and healer.cast=="heal","no effect before detonation")
	b.step(0.2)
	_check(healer.stun > 1 and patient.stun > 1 and healer.cast=="", "area stun interrupts healing")
	_check(healer.hp < healer.max_hp and patient.hp < patient.max_hp-75 and outside.hp==outside.max_hp, "only targets within radius damaged")
	_check(b.interrupts==1 and mage.dealt>0 and b.hero.dealt==0, "individual damage and interrupt")
	_check(mage.mana_spent==100 and mage.cd[1]>0 and mage.cd[0]==0,"one W cost and cooldown")
	return true


func _orders() -> bool:
	var b := Arena.new()
	b.command_queue = Queue.new()
	var h := b.party[1]
	var point: Vector2 = h.pos+Vector2.UP*100
	var plan := {"action":"ability","point":point,"target":-1}
	var invalid := {"action":"ability","point":point+Vector2.UP*200,"target":-1}
	_check(b.command_queue.issue(b,h,plan,false,true),"accept W in pause")
	_check(not b.command_queue.issue(b,h,invalid,false,true),"invalid W cannot replace plan")
	_check(h.fired==0 and h.orders==0 and b.command_queue.plans_for(1).size()==1,"no early payment or release")
	h.mp = 1
	b.step(DT)
	_check(h.orders==0 and h.cd[1]==0 and h.mana_spent==0,"recheck mana after pause")
	h.mp = h.max_mp
	_check(b.command_queue.issue(b,h,plan,false,true), "queue W again")
	h.pos += Vector2.DOWN*180
	b.step(DT)
	_check(h.orders==0 and h.mana_spent==0 and h.cd[1]==0,"moved out of range before execution")
	h.pos -= Vector2.DOWN*180
	_check(b.command_queue.issue(b,h,plan,false,true), "queue W with original position")
	b.select_member(2)
	b.step(DT)
	_check(h.order=="cast" and h.orders==1 and b.hero.orders==0,"W assigned to original member")
	_check(b.command_for(h,"stop") and h.mp == h.max_mp and h.cd[1]==0, "interrupt before release costs nothing")
	_check(b.command_for(h,"ability",point),"resume casting")
	b.step(0.5)
	_check(h.fired==1 and not b.command_for(h,"ability",h.pos+Vector2.LEFT*90),"W cooldown blocks retry")
	return true


func _recovery() -> bool:
	var b := Arena.new()
	var guard := b.party[0]
	var mage := b.party[2]
	mage.pos += Vector2.DOWN*730
	b.target(guard.pos+Vector2.RIGHT*142)
	guard.mp = 10
	mage.mp = 10
	b.step(1.0)
	_check(guard.mp==10 and mage.mp>10 and mage.mp<mage.max_mp,"personal mana regen ignores distant guard fight")
	b.wound(mage,25.0,"test",false)
	var remaining: float = mage.mp
	b.step(4.0)
	_check(mage.mp==remaining,"recent damage delays mana regeneration")
	b.step(3.0)
	_check(mage.mp>remaining and guard.mp==10,"regeneration resumes independently")
	return true
