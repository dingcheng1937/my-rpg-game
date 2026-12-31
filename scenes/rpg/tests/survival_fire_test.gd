extends "res://scenes/rpg/tests/survival_ui_test.gd"
const Battle = preload("res://scenes/rpg/survival/battle.gd")


func _initialize() -> void:
	await process_frame
	_spawn()
	_encounter()
	_return()
	_chase()
	game.queue_free()
	await process_frame
	print("Survival campfire: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _encounter() -> void:
	var b := Battle.new(19)
	var hero := b.party[0]
	var mage := b.party[2]
	hero.hp -= 250
	hero.build.potions[0] = 0
	hero.build.claim(83,0)
	_check(b.command_for(hero,"item_0"),"armor active before contact")
	var item_cd: float = hero.build.item_cd(0)
	mage.mp -= 100
	mage.cd[0] = 9.0
	var a := b.actors[2]
	var l = mage.build
	l.known[Book.HUSH] = 1
	l.slots[0] = Book.HUSH
	l.sync_skills()
	a.skill_changed()
	mage.cd[0] = 5.0
	b.party[1].hp = 0
	b._check_party()
	var group := b.squads[0]
	b._engage(group)
	b._resolve_encounter()
	_check(b.in_combat and not b.rest(),"active camp blocks rest")
	var hp: float = hero.hp
	b._shoot(group.members[0],hero,52,320)
	for u in group.members: a.deal(u,99999,"pure")
	b._sweep()
	b._resolve_encounter()
	_check(b.in_combat and mage.cd[0]>0 and b.bolts.size()==1,"last incoming bolt delays skill refresh")
	_check(hero.hp-hp<=hero.max_hp-738 and not hero.build.potions[0],"no heal or refill on clear")
	b.clock += 0.25
	b._advance_bolts(2.0)
	b._resolve_encounter()
	_check(not b.in_combat and b.bolts.is_empty() and hero.hp<hero.max_hp-200,"wounds carried out of combat")
	_check(mage.cd[0]==0 and mage.mp<mage.max_mp and b.party[1].dead,"skill refresh, mana and deaths persist")
	l.slots[0] = Book.WAVE
	l.sync_skills()
	a.skill_changed()
	_check(mage.cd[0]==0 and hero.build.item_cd(0)==item_cd,"also refresh stowed skill, never item")
	mage.cd[0] = 3
	b._resolve_encounter()
	_check(mage.cd[0]==3,"idle does not continuously reset cooldowns")
	var remaining: Dictionary = b.squads[0].members[0]
	l.claim(67,0)
	a.item_effects.on_attack(a,remaining,10)
	b._resolve_encounter()
	_check(b.in_combat and not b.rest(),"damage over time counts as pending")
	a.clock = b.clock+5.0
	a.item_effects._tick_debuffs(a)
	_check(not a.item_effects.pending_damage(),"last damage ends")


func _return() -> void:
	game.start_run("survival",6)
	_key(KEY_ENTER)
	var b = game.battle
	var hero: Dictionary = b.party[0]
	var fallen: Dictionary = b.party[5]
	hero.hp -= 300
	hero.mp -= 100
	hero.build.potions.assign([0,4])
	_key(KEY_D)
	_check("篝火" in game.toast and hero.build.potions==[0,4],"empty bottle points to the new resupply rule")
	fallen.hp = 0
	fallen.build.claim(42,0)
	b._check_party()
	hero.pos = b.FIRE_POS+Vector2(0,-218)
	var away: Vector2 = hero.pos
	b.clock = 153.0
	_key(KEY_J)
	_check(game.panel=="" and b.rests==0 and hero.pos==away and not game._following,"J from afar only inspects the fire")
	_key(KEY_F1)
	var home: Vector2 = game.hud._map_pos(game.hud.map_region(b),b.FIRE_POS)
	_click(home,true)
	_check(hero.order=="move" and hero.goal==b.FIRE_POS,"minimap fire is a real move")
	for i in 70:
		game._process(0.05)
		if hero.pos.distance_to(b.FIRE_POS)<10: break
	_check(b.clock>153.5 and hero.pos.distance_to(b.FIRE_POS)<10 and fallen.dead,"walk takes time and does not revive")
	_check(hero.hp<hero.max_hp-200 and not hero.build.potions[0],"entering circle is not a heal")
	var before: Array = [b.clock,b.next_boss_at,b.loadout.gold,b.loadout.xp,b.squads.size(),b.chests.size(),b._pending.size()]
	_click(game.hud.FIRE)
	game._process(5.0)
	_check(game.panel=="rest" and b.clock==before[0],"confirmation pauses")
	_key(KEY_ESCAPE)
	_check(game.panel=="" and b.rests==0 and fallen.dead,"dismiss without mutation")
	_key(KEY_P)
	_click(Vector2(746,329),true)
	_key(KEY_J)
	_key(KEY_ENTER)
	_check(game.panel=="" and game.tactical_pause and game.plans_for(0).is_empty(),"explicit rest clears planned orders only after acceptance")
	_check(b.rests==1 and not fallen.dead and fallen.build.gear[0]==42,"revival keeps worn mail")
	_check(b.party.all(func(h): return h.hp==h.max_hp and h.mp==h.max_mp and not h.dead),"all recovered")
	_check(hero.build.potions==[2,4],"rest tops up basics without taking excess")
	_key(KEY_J)
	_click(game.hud.ACCEPT)
	_check(before==[b.clock,b.next_boss_at,b.loadout.gold,b.loadout.xp,b.squads.size(),b.chests.size(),b._pending.size()],"no time shift, bonus, spawn or chest change")
	_check(hero.build.potions==[2,4],"no potion farming")
	_key(KEY_P)


func _chase() -> void:
	var b = game.battle
	b.clock = b.next_boss_at
	b._schedule()
	var group: Dictionary = b.squads.back()
	_key(KEY_J)
	_check(game.panel=="" and not b.rest() and b.boss_count==1,"cannot rest through pursuit")
	b.actors[0].deal(group.members[0],99999,"pure")
	b._sweep()
	_check(not b.rest() and b.boss_count==1 and group.captain_id<0,"remaining escorts still block rest")
