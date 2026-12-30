extends SceneTree
## The same Hunt run can belong to a party member with a negative actor ID.
const Run = preload("res://scenes/hunt/loadout.gd")
const Hunt = preload("res://scenes/hunt/battle.gd")
var checks := 0
var failures := 0


func _check(ok: bool, reason: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	push_error(reason)


func _initialize() -> void:
	await process_frame
	var a := Run.new()
	var b := Run.new()
	var c := Run.new()
	for l in [a,b,c]:
		l.start_build(0,18)
		l.stash = a.stash
	a.gold = 2300
	_check(b.buy(42) and c.gold == 1750 and a.bag.size() == 1,"shared wallet")
	var first: int = a.bag[0].uid
	_check(c.forge(107) and b.gold == 0 and a.bag[0].uid != first,"single component, distinct instance")
	_check(b.equip(0,0) and b.gear[0] == 107 and a.gear[0] == -1,"personal gear")
	b._worn[0].cd = 14.0
	_check(b.unequip(0),"stow item")
	for l in [a,b,c]: l.tick(1.0,l==a)
	_check(c.equip(0,0) and c.item_cd(0) == 13.0,"one second regardless of party size")
	var battle := Hunt.new(c,18)
	battle.hero.id = -3
	battle.start()
	var target := battle.enemies[0]
	battle.hero.pos = target.pos-Vector2.RIGHT*110
	battle.hero.dir = Vector2.RIGHT
	var hp: float = target.hp
	_check(battle.cast_at(0,target.pos),"nonzero caster")
	battle.step(0.75)
	_check(target.hp < hp and battle.hero.cd[0]>0,"friendly travelling spell")
	battle._shoot(battle.hero,target,10,500)
	_check(battle.bolts.back().friendly and battle.bolts.back().has("bonus"),"outgoing attack snapshot")
	c.claim(169,1)
	battle.hero.mp = battle.hero.max_mp
	var start: Vector2 = battle.hero.pos
	_check(battle.use_item(1,start+Vector2.UP*120) and battle.hero.pos != start,"push owner")
	_check(a.stash != Run.new().stash,"no inventory bleed into another game")
	print("Shared builds: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
