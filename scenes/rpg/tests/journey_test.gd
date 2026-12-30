extends SceneTree
## Inject boundary conditions that a live route cannot reliably arrange.
## journey_route_test.gd covers the two full runs using only player commands.
const Journey = preload("res://scenes/rpg/journey_battle.gd")
const Queue = preload("res://scenes/rpg/tactics/command_queue.gd")
const DT := 1.0 / 60.0
var checks := 0
var failures := 0


func _initialize() -> void:
	for test in [_reward, _rest, _overlap, _projectiles, _retreat, _loss, _sizes]:
		_check(test.call() == true, "%s completed" % test.get_method())
	print("RPG journey: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _clear(b: Journey, group: Dictionary) -> void:
	for u in group.members:
		if u.hp > 0: b.strike(b.hero,u,100000,"pure")
	b.step(DT)


func _reward() -> bool:
	var b := Journey.new()
	var guard := b.party[0]
	var ranger := b.party[1]
	_check(not b.camp_cleared and b.elite.is_empty() and not b.give_reward(0),"locked at start")
	b.strike(guard,b.camp.members[0],100000,"pure")
	_check(b.chests.size() == 1 and not b.reward_available(),"captain drop is not a clear")
	guard.mp = 1
	guard.cd[0] = 4.0
	b.wound(guard,80,"test",false)
	var hp: float = guard.hp
	_clear(b,b.camp)
	_check(b.phase == "fight" and b.camp_cleared and not b.camp.active and b.objective.id == b.elite.id,"elite unlocked in place")
	_check(guard.hp == hp and guard.mp == guard.max_mp and guard.cd[0] == 0,"restore skills only")
	guard.mp -= 15
	b.step(DT)
	_check(guard.mp == guard.max_mp - 15,"restore once on transition, not every idle tick")
	_check(not b.give_reward(-1) and not b.give_reward(3),"reject invalid recipients")
	b.party[2].hp = 0
	b.step(DT)
	_check(not b.give_reward(2) and b.reward_available(),"dead recipient keeps reward pending")
	_check(b.rest() and b.reward_available(),"unassigned reward survives rest")
	var armor: float = guard.build.stats.armor
	b.select_member(1)
	b.wound(guard,100,"before",false)
	var before: float = guard.max_hp - guard.hp
	_check(b.give_reward(0) and b.reward_owner == 0 and b.chests.is_empty(),"selected recipient only")
	_check(b.hero.id == ranger.id and not ranger.build.gear.has(b.MAIL),"no change of main hero")
	_check(guard.build.stats.armor > armor,"mail applies armor")
	hp = guard.hp
	b.wound(guard,100,"after",false)
	_check(hp - guard.hp < before,"mail reduces a matching physical hit")
	_check(not b.give_reward(1) and not b.give_reward(0),"cannot claim twice")
	_clear(b,b.camp)
	_check(b.chests.is_empty() and not b.reward_available(),"refreshed guards do not drop another reward")
	_check(b.rest() and guard.build.gear.count(b.MAIL) == 1 and b.camp_cleared,"rest preserves loot and milestone")
	return true


func _rest() -> bool:
	var b := Journey.new()
	var fallen := b.party[0]
	var survivor := b.party[1]
	b.command_queue = Queue.new()
	survivor.pos = b.camp_pos
	_check(not b.rest() and b.rests == 0,"cannot teleport a distant companion")
	survivor.pos = b.fire_pos
	b.wound(survivor,60,"test",false)
	b.command_for(survivor,"potion")
	_check(survivor.potions == 1 and survivor.potions_used == 1,"potion consumed")
	b.command_for(fallen,"cast",b.camp_pos)
	b.step(DT)
	var order := {"action":"move","point":b.elite_pos,"target":-1}
	b.command_queue.issue(b,fallen,order,true,true)
	b.command_queue.issue(b,survivor,order,true,true)
	fallen.hp = 0
	fallen.pos = b.elite_pos
	b.step(DT)
	_check(fallen.dead and b.hero.id == survivor.id and not b.visible_at(b.elite_pos),"death transfers control and loses sight")
	var now := b.clock
	_check(b.rest() and b.rests == 1 and b.clock == now,"rest does not reset time")
	for h in b.party:
		_check(h.hp == h.max_hp and not h.dead and h.potions == 2 and h.potion_left == 0,"revive and resupply")
		_check(h.cast == "" and h.order == "idle" and b.command_queue.plans_for(h.party_index).is_empty(),"stale casts and orders removed")
		_check(b.exploration.eyes.has(h.id) and b.select_member(h.party_index),"restored sight and selection")
	_check(survivor.potions_used == 1,"cumulative potion count survives refill")
	b.step(0.5)
	_check(fallen.pos == b.SPAWN and fallen.cd[0] == 0,"no ghost action after revival")
	b.select_member(0)
	_check(b.command("move",b.SPAWN+Vector2(65,0)),"can command revived member")
	b.step(0.25)
	_check(fallen.pos.x > b.SPAWN.x,"revived member can move")
	fallen.hp = 0
	b.step(DT)
	_check(fallen.dead and b.hero.id == survivor.id,"second casualty transfers control")
	return true


func _overlap() -> bool:
	var b := Journey.new()
	_clear(b,b.camp)
	b.rest()
	b.party[0].pos = b.camp_pos
	b.party[1].pos = b.elite_pos
	b.step(0.15)
	_check(b.camp.active and b.elite.active,"split party pulls both camps")
	b.hero.mp = 2
	b.hero.cd[0] = 5.0
	_clear(b,b.camp)
	_check(b.in_combat and b.elite.active and b.hero.mp == 2 and b.hero.cd[0] > 0,"one active camp prevents recovery")
	_check(not b.rest() and not b.reward_available(),"no rest or claim under fire")
	_clear(b,b.elite)
	_check(b.phase == "won" and not b.rest(),"clear both, no post-victory rest")
	return true


func _projectiles() -> bool:
	var b := Journey.new()
	var last: Dictionary = b.camp.members[0]
	var target := b.hero
	b._shoot(last,target,50,400)
	b.hero.mp = 5
	_clear(b,b.camp)
	_check(b.in_combat and not b.camp_cleared and not b.rest() and not b.give_reward(0),"arrow still in flight")
	b.select_member(1)
	b.step(1.5)
	_check(target.hp < target.max_hp and b.hero.hp == b.hero.max_hp,"late shot hits original victim")
	_check(b.camp_cleared and target.mp == target.max_mp,"resolve after impact")
	var caster := b.party[2]
	_check(b.command_for(caster,"cast",caster.pos+Vector2(110,0)),"issue wave")
	for frame in 120:
		b.step(DT)
		if not b.effects.is_empty(): break
	_check(not b.effects.is_empty() and not b.rest(),"traveling spell blocks rest")
	_check(caster.mana_spent > 0,"mana usage recorded")
	b.step(2.0)
	_check(b.rest() and caster.mana_spent > 0,"mana total survives a safe rest")
	return true


func _retreat() -> bool:
	var b := Journey.new()
	b.strike(b.hero,b.camp.members[0],100000,"pure")
	for h in b.party:
		h.pos = b.fire_pos + Vector2(-55, (h.party_index - 1) * 55)
	b.step(0.2)
	_check(b.chests.size() == 1 and not b.reward_available(),"retreat before clearing cannot grant armor")
	_check(b.rest() and b.chests.is_empty() and b.camp.members.size() == 3,"abandoned drop removed on rest")
	_clear(b,b.camp)
	var old: int = b.elite.id
	var original: int = b.elite.members.size()
	b.hero.pos = b.elite_pos
	b.strike(b.hero,b.elite.members[0],100000,"pure")
	b.step(DT)
	_check(b.elite.members.size() == original - 1,"one defender lost")
	b.hero.pos = b.SPAWN
	b.step(0.2)
	_check(not b.in_combat and b.elite.id != old and not b._by_squad.has(old),"retreat retires old roster")
	_check(b.elite.members.size() == original and b.enemies.size() == original,"full defenders on retry")
	for i in 3:
		_check(b.rest() and b.squads.size() == 2 and b._by_id.size() == original + 3,"rest replaces instead of stacking patrols")
	return true


func _loss() -> bool:
	var b := Journey.new(1)
	_clear(b,b.camp)
	var sniper: Dictionary = b.elite.members.back()
	b._shoot(sniper,b.hero,10000,400)
	_clear(b,b.elite)
	_check(b.phase == "fight" and b.in_combat,"last shot defers victory")
	b.step(4.0)
	_check(b.phase == "lost" and not b.rest() and not b.give_reward(0),"mutual kill is a loss")
	return true


func _sizes() -> bool:
	for size in range(1,7):
		var b := Journey.new(size)
		_check(b.party.size() == size and b.phase == "fight" and b.rest_blocker() == "","initial party at fire")
		_check(b.rests == 0 and b.reward_owner == -1 and not b.camp_cleared,"fresh progress")
		_clear(b,b.camp)
		_check(b.give_reward(size-1) and b.rest(),"claim and rest at all sizes")
		_clear(b,b.elite)
		_check(b.phase == "won","elite objective persists across rest")
	return true
