extends SceneTree
## Headless checks for the hunt-only drop tables, bounty caps and resale economy.
const Battle = preload("res://scenes/hunt/battle.gd")
const Run = preload("res://scenes/hunt/loadout.gd")
const Items = preload("res://scenes/hunt/items.gd")
var failures := 0
var checks := 0


func _initialize() -> void:
	await process_frame
	var music := root.get_node_or_null("SoundManager/Music") as AudioStreamPlayer
	if music: music.stop()
	_drafts()
	_bounty_caps()
	for seed_value in [23,55,104]:
		_cash_route(seed_value)
	print("Hunt economy: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _check(ok: bool, reason: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	push_error(reason)


func _drafts() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var limits := [0,549,1000,1600,2250]
	var seen := {}
	for rank in 4:
		for i in 256:
			var draft := Items.choices(rank,rng,11)
			_check(draft.size()==3 and draft[0]!=draft[1] and draft[0]!=draft[2] and draft[1]!=draft[2], "three distinct rewards")
			var premium := 0
			for id in draft:
				_check(not Items.scroll(id) and id not in Items.REFERENCE, "no scrolls or retired items")
				if id in [51,52,56,57,60,204,205]:
					seen[id] = true
					premium += 1
				else:
					_check(Items.price(id)>limits[rank] and Items.price(id)<=limits[rank+1], "reward price band")
			_check(premium == (1 if rank == 3 else 0), "one premium choice only in boss chests")
	_check(seen.size()==7, "all five premium components, Cheese and Aegis can drop")
	for level in [5,8]:
		for i in 128:
			var chest := Items.choices(3,rng,level)
			_check(51 not in chest and 60 not in chest, "no free sword parts before the third hunt")
	var b := Battle.new(Run.new(), 23)
	b.clock = 540.0 - b.EPS/2
	_check(b.Groups.level_for(b,b._rng,true)==11,"third hunt level agrees with 60 Hz spawn deadline")


func _bounty_caps() -> void:
	var run := Run.new()
	var battle := Battle.new(run,23)
	battle.start()
	for boss in [false,true]:
		battle._create_squad(battle.SPAWN,95,boss)
		var group: Dictionary = battle.squads.back()
		var before := run.gold
		battle.deal(group.members[0],99999,"pure")
		_check(run.gold == before + (500 if boss else 52), "capped captain bounty")
		before = run.gold
		battle.deal(group.members[1],99999,"pure")
		_check(run.gold == before+20, "capped escort bounty")


# Fixed workloads, not a playthrough or a measurement of elapsed time.
# Sell the most expensive offer in each chest, with no spending or crafting.
func _cash_route(seed_value: int) -> void:
	var run := Run.new()
	var battle := Battle.new(run,seed_value)
	battle.start()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var balances := []
	var expected := run.gold
	for stage in 3:
		if stage > 0: expected += _clear_and_sell(battle,rng,5+(stage-1)*3,true)
		for level in [[1,3,5],[5,7,9],[9,11,13]][stage]:
			for i in 5: expected += _clear_and_sell(battle,rng,level,false)
		balances.append(run.gold)
		_check(run.gold == expected and run.bag.is_empty(), "balance matches bounties plus half-price sales at stage %d" % stage)
	print("Seed %d, gold after 15/30/45 ordinary camps + 0/1/2 boss squads: %s" % [seed_value,balances])


func _clear_and_sell(battle, rng: RandomNumberGenerator, level: int, boss: bool) -> int:
	battle._create_squad(battle.SPAWN,level,boss)
	var group: Dictionary = battle.squads.back()
	var bounty := 250 + 10*level if boss else mini(52,32+2*level)
	bounty += (group.members.size()-1) * mini(20,10+level)
	for enemy in group.members: battle.deal(enemy,99999,"pure")
	battle._sweep()
	var chest: Dictionary = battle.open_chest(group.id)
	_check(not chest.is_empty(), "captain chest can be opened")
	if chest.is_empty(): return 0
	var draft := Items.choices(chest.tier,rng,chest.level)
	var best: int = draft[0]
	for id in draft:
		if Items.price(id)>Items.price(best): best = id
	var run = battle.loadout
	var before: int = run.gold
	_check(run.claim(best,-1,true) and run.sell(0), "sell one chest reward")
	var refund := floori(Items.price(best)/2.0)
	_check(run.gold == before + refund, "sale yields half the price rounded down")
	return bounty + refund
