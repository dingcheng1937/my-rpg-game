extends SceneTree
## Exercise the defense recipes, shared spending and active item owners
## against the real party, queue, armor and damage calculation.
const Defense = preload("res://scenes/rpg/defense_battle.gd")
const Queue = preload("res://scenes/rpg/tactics/command_queue.gd")
const Items = preload("res://scenes/hunt/items.gd")
const DT := 1.0/60.0
var checks := 0
var failures := 0


func _initialize() -> void:
	for test in [_purchase, _rest, _bearers, _group_heal, _force, _ward, _cyclone, _closing]:
		_check(test.call() == true,"%s completed" % test.get_method())
	print("RPG defense economy: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _purchase() -> bool:
	var b := Defense.new()
	var e = b.economy
	var h := b.party[1]
	_check(e.gold == 1200 and e.acquired.is_empty() and e.mail_owner < 0,"fresh team wallet")
	for id in [169,107,98,104]:
		_check(e.price(b,1,id) == Items.price(id) and not e.buy(b,1,id),"need a source of gold")
	_check(not e.claim_mail(b,1) and not e.buy(b,1,42),"no early reward or unrestricted shop")
	b.near_cleared = true
	_check(not e.claim_mail(b,-1) and e.claim_mail(b,1) and not e.claim_mail(b,0),"one recipient")
	_check(e.price(b,1,107) == 1750 and e.price(b,0,107) == 2300,"only owner gets component credit")
	e.gold = 1749
	_check(not e.buy(b,1,107) and e.gold == 1749 and h.build.gear.has(42),"failed craft keeps mail and gold")
	e.gold = 6000
	h.hp /= 2.0
	h.mp /= 4.0
	b.step(DT)
	_check(e.buy(b,1,107) and e.gold == 4250 and h.build.gold == 0,"exact team charge")
	_check(e.item_id(h,0) == 107 and not h.build.gear.has(42) and e.price(b,1,107) == 2300,"consume mail once and equip X")
	_check(is_equal_approx(h.hp,h.max_hp*0.5) and h.mp < h.max_mp*0.26,"wearer keeps resource fractions")
	_check(not e.buy(b,2,107) and not e.buy(b,1,107) and e.gold == 4250,"no duplicate purchase")
	_check(e.buy(b,1,169) and e.item_id(h,1) == 169 and e.gold == 2000,"equip C without overwriting X")
	_check(not e.buy(b,0,104) and e.acquired.size() == 2,"budget excludes cheapest third item")
	var entry: Dictionary = e.acquired[0]
	_check(entry.id == 107 and entry.price == 1750 and entry.owner == 1 and entry.at == b.clock,"ledger records acquisition")
	b = Defense.new()
	e = b.economy
	e.gold = 6000
	b.party[2].hp = 0
	_check(not e.buy(b,2,98) and e.buy(b,0,98) and e.buy(b,1,104) and e.gold == 0,"most expensive pair exactly fits")
	return true


func _rest() -> bool:
	var b := Defense.new()
	var e = b.economy
	var h := b.party[0]
	var remote := b.party[1]
	var fallen := b.party[2]
	remote.pos = b.near_pos
	remote.potions = 1
	_check(not e.rest(b,1) and not e.rest(b,0) and e.gold == 1200,"no remote or unnecessary purchases")
	h.hp -= 10
	h.mp = 5
	h.potions = 0
	var enemy: Dictionary = b.enemies.front()
	enemy.pos = b.fire_pos
	_check(not e.rest(b,0) and e.gold == 1200,"unsafe fire blocks payment")
	enemy.pos = enemy.home
	b._engage(b.near_camp)
	_check(e.rest(b,0) and e.gold == 800 and e.rests == 1,"distant combat permits local resupply")
	_check(h.hp == h.max_hp and h.mp == h.max_mp and h.potions == 2 and remote.potions == 1,"only one member replenished")
	e.gold = 2650
	_check(e.buy(b,2,169),"gear before death")
	fallen.build._worn[0].cd = 8.0
	fallen.hp = 0
	fallen.potions = 0
	fallen.potions_used = 2
	b.step(DT)
	h.pos = b.far_pos
	_check(not e.rest(b,2) and e.gold == 400,"revival requires a living witness")
	h.pos = b.fire_pos
	var cd: float = fallen.build._worn[0].cd
	_check(e.rest(b,2) and e.revives == 1 and e.rests == 2 and e.gold == 0,"pay for one revival")
	_check(not fallen.dead and fallen.hp == fallen.max_hp and fallen.potions == 2,"revived and replenished")
	_check(fallen.potions_used == 2 and fallen.build._worn[0].cd == cd,"usage and item clock preserved")
	fallen.hp -= 20
	_check(not e.rest(b,2) and e.rests == 2,"no credit")
	return true


func _bearers() -> bool:
	for index in 3:
		var b := Defense.new()
		var h := b.party[index]
		b.economy.gold = 3200
		_check(b.economy.buy(b,index,107),"equip group heal on any member")
		h.hp -= 10
		var mana: float = h.mp
		_check(mana >= Items.cost(107) and b.command_for(h,"item_0"),"starting mana covers group heal")
		b.step(30*DT)
		_check(h.hp == h.max_hp and h.mp == mana-225,"heal and spend once without instant mana recovery")
		_check(is_equal_approx(h.build._worn[0].cd,44.5),"equipped instance tracks battle time even when unselected")
	return true


func _group_heal() -> bool:
	var b := Defense.new()
	var e = b.economy
	e.gold = 3200
	var h := b.party[2]
	_check(e.buy(b,2,107) and not e.use(b,h,0,h.pos,-1),"no wasted group heal at full health")
	h.hp -= 300
	b.party[0].hp -= 40
	b.party[1].pos = b.far_pos
	b.party[1].hp -= 80
	var other_hp: float = b.party[1].hp
	var orders := b.order_log.size()
	b.economy = null
	_check(not b.command_for(h,"item_0"),"reject equipment without economy")
	b.economy = e
	h.mp = 224.0
	_check(not b.command_for(h,"item_0") and h.mp == 224.0 and e.acquired[0].uses == 0 and b.order_log.size() == orders,"insufficient mana leaves no order")
	h.mp = h.max_mp
	_check(b.command_for(h,"item_0") and h.hp == h.max_hp-50 and b.party[0].hp == b.party[0].max_hp,"heal nearby allies up to cap")
	_check(b.party[1].hp == other_hp and h.mana_spent == 225 and e.acquired[0].uses == 1,"distance and payment")
	h.mp = h.max_mp
	_check(not b.command_for(h,"item_0") and h.build._worn[0].cd == 45.0,"cooldown prevents repeated heal")
	_check(b.order_log.size() == orders+1 and h.mana_spent == 225 and e.acquired[0].uses == 1,"record and pay only for successful heal")
	e.tick(b,45.0)
	b.party[0].hp = 0
	h.mp = h.max_mp
	_check(e.use(b,h,0,h.pos,-1) and b.party[0].hp == 0,"healing does not revive")
	return true


func _force() -> bool:
	var b := Defense.new()
	var e = b.economy
	var h := b.party[1]
	e.gold = 3200
	_check(e.buy(b,1,169),"buy force")
	b.command_queue = Queue.new()
	var origin: Vector2 = h.pos
	var order := {"action":"item_0","point":origin+Vector2.RIGHT*100,"target":-1}
	_check(b.command_queue.issue(b,h,order,false,true) and h.pos == origin and h.mp == h.max_mp,"paused push only queues")
	b.select_member(2)
	b.step(DT)
	_check(h.pos.x > origin.x+160 and h.mana_spent == 25 and b.hero.mana_spent == 0,"push follows original owner")
	_check(h.build._worn[0].cd == 20 and e.acquired[0].uses == 1,"push recorded once")
	e.tick(b,20.0)
	var u: Dictionary = b.enemies.front()
	u.pos = h.pos+Vector2.RIGHT*120
	order.target = u.id
	_check(b.command_queue.issue(b,h,order,false,true),"enemy in range at planning time")
	var orders := b.order_log.size()
	u.pos = b.near_pos
	b.step(DT)
	_check(h.mana_spent == 25 and h.build._worn[0].cd == 0 and b.order_log.size() == orders,"recheck target after unpausing")
	u.pos = h.pos+Vector2.RIGHT*120
	_check(e.use(b,h,0,u.pos,u.id) and u.pos.x > h.pos.x+280,"push enemy away from holder")
	e.tick(b,20.0)
	b._spawn_lord()
	b.boss.pos = b.boss_pos+Vector2.RIGHT*(b.BOSS_RADIUS-10)
	h.pos = b.boss.pos-Vector2.RIGHT*100
	_check(e.use(b,h,0,b.boss.pos,b.boss.id) and b.boss.pos.distance_to(b.boss_pos) <= b.BOSS_RADIUS,"flag bounds forced movement")
	return true


func _ward() -> bool:
	var b := Defense.new()
	var e = b.economy
	e.gold = 3200
	var h := b.party[0]
	var u: Dictionary = b.enemies.front()
	h.pos = u.pos-Vector2.RIGHT*120
	_check(e.buy(b,0,98) and not e.use(b,h,0,u.pos,u.id),"no charge lost on unarmored target")
	u.ward = 5.0
	var reduced := b.strike(h,u,50.0,"physical")
	_check(e.use(b,h,0,u.pos,u.id) and u.ward == 0 and h.build._worn[0].charges == 7,"purge removes armor")
	_check(b.strike(h,u,50.0,"physical") > 2*reduced,"purge restores physical damage")
	e.tick(b,2.0)
	_check(u.item_speed == 0.5,"slow decays")
	e.tick(b,2.0)
	_check(u.item_speed == 1.0 and u.ward == 0,"slow expires independently of armor")
	for i in 7:
		u.ward = 5.0
		e.tick(b,8.0)
		_check(e.use(b,h,0,u.pos,u.id),"use remaining dispel")
	u.ward = 5.0
	e.tick(b,8.0)
	_check(not e.use(b,h,0,u.pos,u.id) and u.ward == 5.0 and e.acquired[0].uses == 8,"exhaustion leaves armor intact")
	return true


func _cyclone() -> bool:
	var b := Defense.new()
	var e = b.economy
	var h := b.party[2]
	var u: Dictionary = b.far_camp.members[0]
	h.pos = u.pos-Vector2.RIGHT*90
	u.cast = "heal"
	u.cast_left = 0.5
	e.gold = 3200
	_check(e.buy(b,2,104) and e.use(b,h,0,u.pos,u.id),"cast wind staff")
	_check(u.cast == "" and b.interrupts == 1 and u.stun == 2.5,"lift interrupts healing")
	_check(b.strike(b.hero,u,60.0,"physical") == 0.0 and u.item_invulnerable,"lift protects from focus fire")
	e.tick(b,2.4)
	_check(u.item_invulnerable and h.dealt == 0,"no premature landing damage")
	e.tick(b,0.1)
	_check(not u.item_invulnerable and h.dealt > 0 and b.hero.dealt == 0,"landing damage belongs to original caster")
	var amount: float = h.dealt
	e.tick(b,DT)
	_check(h.dealt == amount and e.acquired[0].uses == 1,"landing happens once")
	return true


func _closing() -> bool:
	var b := Defense.new()
	var e = b.economy
	e.gold = 6000
	b.near_cleared = true
	var h := b.party[0]
	h.hp -= 10
	_check(e.buy(b,0,107) and e.can_use(b,h,0,h.pos,-1),"valid before killing the lord")
	b.boss_dead = true
	_check(not e.claim_mail(b,1) and not e.buy(b,1,169),"no new gear while projectiles resolve")
	_check(not e.rest(b,0) and not e.use(b,h,0,h.pos,-1),"no healing after final blow")
	_check(not b.command_for(h,"item_0") and b.order_log.is_empty() and h.mana_spent == 0,"no equipment order after final blow")
	_check(e.gold == 3700 and e.mail_owner < 0 and h.hp < h.max_hp and e.acquired[0].uses == 0,"ledger and health stay frozen")
	return true
