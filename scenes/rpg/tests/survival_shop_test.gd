extends "res://scenes/rpg/tests/survival_ui_test.gd"
## The first clear funds a real purchase. Matching pursuit fixtures isolate
## the physical damage, interrupt and survival consequences of each build.
const Battle = preload("res://scenes/rpg/survival/battle.gd")


func _initialize() -> void:
	await process_frame
	_spawn()
	_purchase()
	_storage()
	var baseline := _encounter(-1)
	var staff := _encounter(104)
	var heal := _encounter(107)
	_check(baseline.healed>0 and staff.healed==0 and heal.healed==baseline.healed,"only a successful interruption stops the heal")
	_check(baseline.dead and staff.dead and not heal.dead,"group restoration saves a wounded ally before the same hit")
	print("Pursuit comparison ",baseline," staff ",staff," restoration ",heal)
	game.queue_free()
	await process_frame
	print("Survival shop: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _purchase() -> void:
	var b = game.battle
	_key(KEY_ENTER)
	for u in b.squads[0].members.duplicate():
		game._issue("attack",u.pos,u.id)
		for t in 250:
			game._process(0.05)
			if u.hp<=0: break
	_key(KEY_1)
	_key(KEY_2)
	_key(KEY_F1)
	var l = b.loadout
	var armor: float = l.stats.armor
	var other: float = b.party[1].build.stats.armor
	var before := _hit(b)
	_key(KEY_G)
	var f = game.gear.forge
	_check(l.gold==681 and f.listing.slice(0,3)==[42,104,107] and f._order.price==550,"mail, staff and group heal on first shelf")
	var time: float = b.clock
	_click(f.BUY)
	_check(f._pending_slot==4 and not f._pending.is_empty(),"preview empty passive slot")
	_key(KEY_F2)
	game._process(1.0)
	_check(b.hero==b.party[0] and b.clock==time and game.gear.owner_index==1,"changing buyer leaves commander and clock alone")
	_check(f._pending.is_empty() and f._pending_slot==-1,"changing buyer cancels the unconfirmed purchase")
	_click(f.EQUIP)
	_check(l.gold==681 and 42 not in l.gear and 42 not in b.party[1].build.gear,"stale confirmation cannot buy for either hero")
	_click(f._buyer_rect(0))
	_click(f.BUY)
	_click(f.EQUIP)
	_check(l.gear[4]==42 and l.gold==131 and l.stats.armor==armor+5,"payment and immediate armor")
	_key(KEY_G)
	_check(not game.gear.visible and b.party[1].build.stats.armor==other and b.party[1].build.gold==131,"shared expense, only owner receives stats")
	var after := _hit(b)
	print("Physical hit 100 before ",before," after ",after)
	_check(after>0 and after<before,"same strike deals less physical damage")
	_key(KEY_G)
	_click(f._entry_rect(2))
	_check(f.selected==107 and f._order.price==2300 and f._order.slots.is_empty(),"default protects worn items")
	_click(f.WORN)
	_check(f._order.price==1750 and f._order.slots==[4],"quote uses only current buyer's mail")
	l.gold = 1749
	var bag: Array = l.bag.duplicate(true)
	_click(f.BUY)
	_check(f._pending.is_empty() and l.gold==1749 and l.bag==bag and l.gear[4]==42,"one gold short")
	l.gold = 1750
	_click(f.BUY)
	_check(f._pending_slot==-1 and f._pending.slots==[4],"recipe explicitly replaces used slot")
	l.gold = 1749
	_click(f.YES)
	_check(l.gold==1749 and l.bag==bag and l.gear[4]==42,"quote also checked at payment")
	_check(f._pending.is_empty() and f._order.price==1750 and f._order.balance==1749,"payment requires a fresh confirmation but retains valid material choices")
	l.gold = 1750
	_click(f.BUY)
	_click(f.YES)
	_key(KEY_G)
	_check(l.gold==0 and l.gear[4]==107 and b.clock==time,"one debit keeps original slot")


func _hit(b) -> float:
	var before: float = b.hero.hp
	b.wound(b.hero,100.0,"盾卫普攻",false)
	return before-b.hero.hp


func _storage() -> void:
	game.start_run("survival",6)
	_key(KEY_ENTER)
	_key(KEY_F6)
	_key(KEY_G)
	var f = game.gear.forge
	var l = game.battle.loadout
	_check(game.gear.recipient=="F6 术士","distinguish duplicate roles")
	_click(f.BUY)
	_click(f.PACK)
	_check(l.gold==75 and l.bag.back().item==42 and 42 not in l.gear,"buy to bag")
	_key(KEY_G)
	_key(KEY_F1)
	_key(KEY_G)
	l = game.battle.loadout
	_check(l.bag.back().item==42 and f._order.price==550,"bag items do not discount another base copy")
	l.gold = 600
	_click(f.BUY)
	l.claim(36,f._pending_slot)
	_click(f.EQUIP)
	_check(l.gold==600 and l.gear[4]==36,"do not displace a newly occupied slot")
	for i in 6:
		if l.gear[i]<0: l.claim(36,i)
	var gear: Array = l.gear.duplicate()
	var count: int = l.bag.size()
	_click(f.BUY)
	_check(f._pending_slot==-1,"full gear goes to bag")
	_click(f.YES)
	_check(l.gear==gear and l.bag.size()==count+1 and l.gold==50,"no silent replacement")
	_key(KEY_G)


func _encounter(item: int) -> Dictionary:
	var b := Battle.new(3558)
	var g := b._create_squad(b.SPAWN+Vector2(110,15),5,true)
	var boss: Dictionary = g.members[0]
	var priest: Dictionary = g.members[2]
	var archer: Dictionary = b.party[1]
	var mage: Dictionary = b.party[2]
	boss.hp -= 175
	archer.hp = 60
	var wounded: float = boss.hp
	priest.victim = mage.id
	_check(b.EnemyAI.begin(b.actors[2],priest,g,boss,"heal"),"same pursuit healer starts")
	if item>=0:
		var owner := 2 if item==104 else 0
		var h := b.party[owner]
		h.build.claim(item,0)
		b.actors[owner].sync_stats()
		h.mp = h.max_mp
		_check(b.command_for(h,"item_0",priest.pos,priest.id if item==104 else -1) and h.build.item_cd(0)>0,"activate %d" % item)
	if priest.cast=="heal": b._advance_threat(priest,priest.cast_left)
	b.wound(archer,185.0,"物理狙击",false)
	b._check_party()
	return {"healed":boss.hp-wounded,"hp":archer.hp,"dead":archer.dead}
