extends SceneTree
const B = preload("res://scenes/rpg/survival/battle.gd")
const R = B.Rogue
const Allies = B.RogueMagic.Allies
var checks := 0
var failures := 0


func _check(ok: bool, why: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	push_error(why)


func _initialize() -> void:
	await process_frame
	for test in [_call,_bonds,_ammo,_attacks,_damage,_allies,_summons,_ults]:
		_check(test.call()==true,test.get_method()+" completed")
	print("Survival rogue combat: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _world() -> B:
	var b := B.new(683,false,3,B.ROGUE)
	b.obstacles.clear()
	for h in b.party:
		h.timer = 100
		h.build.level = 16
		h.build._rebuild()
		b.actors[h.party_index].sync_stats()
		h.mp = h.max_mp
		h.hp = h.max_hp
	var g: Dictionary = b.squads[0]
	g.home = b.hero.pos+Vector2.RIGHT*60
	for i in g.members.size():
		var u: Dictionary = g.members[i]
		u.pos = g.home+Vector2(0,[0,56,-56][i])
		u.home = u.pos
		u.stun = 99.0
		u.hp = 5000
		u.max_hp = u.hp
	return b


func _equip(a, id: int, n := 1, slot := 0) -> void:
	var l = a.loadout
	var old: int = l.slots.find(id)
	if old>=0: l.slots[old] = -1
	l.slots[slot] = id
	l.known[id] = n
	l.sync_skills()
	a.skill_changed()


func _cast(b: B, index: int, id: int, target: Dictionary, n := 1, time := 0.55) -> void:
	var a := b.actors[index]
	var h := a.hero
	_equip(a,id,n)
	h.mp = h.max_mp
	var fired: int = h.fired
	var label: String = h.name+" "+h.build.skill_rows[id].name
	_check(b.command_for(h,"skill_0",target.pos,target.get("id",-1)),label+" order")
	b.step(time)
	_check(h.fired==fired+1 and h.released_action==id,label+" released")


func _call() -> bool:
	var b := _world()
	var a := b.actors[0]
	var u := b.enemies[0]
	u.stun = 0
	u.victim = b.party[1].id
	u.timer = 0.6
	var armor: float = a.loadout.stats.armor
	_cast(b,0,R.CALL,a.hero)
	_check(a.loadout.stats.armor==armor+40 and u.taunt==a.hero.id and u.victim==a.hero.id,"call forces target and adds armor")
	b.step(1.2)
	_check(a.hero.taken>0 and b.party[1].taken==0,"forced attack actually released")
	b.step(1.0)
	_check(a.loadout.stats.armor==armor,"armor expires")
	_equip(a,R.HELIX,2,4)
	var hp: float = u.hp
	for i in 19: a._hurt(5,"盾卫普攻",false)
	_check(hp>u.hp and a.hero.helix_at>b.clock,"counter actually damages")
	var after: float = u.hp
	for i in 19: a._hurt(5,"盾卫普攻",false)
	_check(after==u.hp,"counter internal cooldown")
	_equip(a,R.BLOOD,2,5)
	_check(a.loadout.stats.armor==armor+6,"dragon blood")
	return true


func _bonds() -> bool:
	var b := _world()
	var u := b.enemies[0]
	_cast(b,2,R.BONDS,u)
	_check(b.rogue_magic.bonds[0].ids.size()==3,"three targets at first rank")
	b.actors[0].deal(u,100,"pure")
	_check(u.hp==4900 and b.enemies[1].hp==4975 and b.enemies[2].hp==4975,"100 => 25 each, no recursion")
	_check(b.party[2].dealt==50 and b.party[0].dealt==100,"credit split")
	b.actors[0].deal(u,10,"pure")
	_check(b.enemies[1].hp==4975,"strict transfer threshold")
	b.enemies[1].hp = 20
	b.actors[0].deal(u,100,"pure")
	_check(b.kills==1 and b.party[0].build.xp==b.party[2].build.xp and b.party[0].build.xp>0,"transfer kill paid once")
	b.step(0.1)
	_check(b.kills==1,"sweep pays nothing extra")
	return true


func _ammo() -> bool:
	var b := _world()
	var a := b.actors[1]
	var u := b.enemies[0]
	_cast(b,1,R.SHRAPNEL,u)
	b.step(0.8)
	_check(u.hp==5000,"1.2 seconds from release, not from order")
	b.step(0.3)
	_check(u.hp==4988 and u.shrapnel_at>b.clock,"first tick")
	_cast(b,1,R.SHRAPNEL,u)
	_cast(b,1,R.SHRAPNEL,u)
	var reload_at: float = a.hero.reload_at
	b.select_member(2)
	a.spells.refresh(a)
	_equip(a,R.SHRAPNEL,1,3)
	_check(a.hero.ammo==0 and not a.can_aim(3) and a.hero.reload_at==reload_at,"no free reload on equip or refresh")
	_check(b.actors[0].hero.get("ammo",3)==3,"per owner")
	b.step(2.1)
	_check(u.hp==4952,"overlapping areas cannot multiply ticks")
	b.clock = reload_at-b.DT
	b.step(b.DT)
	_check(a.hero.ammo==1 and a.can_aim(3),"one charge per 40 seconds")
	return true


func _attacks() -> bool:
	var b := _world()
	var a := b.actors[0]
	var u := b.enemies[0]
	_equip(a,R.HEADSHOT,2,4)
	_equip(a,R.FERVOR,2,5)
	var start: float = a.loadout.stats.ias
	for i in 40: a._hit(u,1,false)
	b.step(b.DT)
	_check(a.hero.fervor==4 and a.loadout.stats.ias==start+88 and u.dazed_until>b.clock,"headshot and four stacks")
	a._hit(b.enemies[1],2,false)
	b.step(b.DT)
	_check(a.hero.fervor==1 and a.loadout.stats.ias==start+22,"changing target")
	_equip(a,R.AIM,3,5)
	b.step(b.DT)
	_check(a.loadout.stats.ias==start and a.hero.range>105,"unequip clears stacks, melee range bonus")
	# Verify no unit-to-unit separation pushing in rogue mode + DOTA 2 motion buffer
	var p0: Vector2 = b.party[0].pos
	b.party[1].pos = p0
	b._separate()
	_check(b.party[0].pos == p0 and b.party[1].pos == p0, "rogue mode disables inter-unit pushing")
	# Verify bespoke Counter Helix VFX cue fires without changing damage
	var seen_cues: Array[String] = []
	b.cue.connect(func(kind: String, _p: Vector2, _to: Vector2, _v: float): seen_cues.append(kind))
	_equip(a, R.HELIX, 2, 4)
	a.hero.helix_at = 0.0
	for i in 22: a._hurt(5, "盾卫普攻", false)
	_check("helix" in seen_cues, "Counter Helix emits dedicated helix VFX cue")
	_cast(b,0,R.BLINK,{"pos":a.hero.pos+Vector2.RIGHT*800})
	_check(absf(a.hero.pos.distance_to(B.FIRE_POS)-1000*R.SCALE)<1.0,"blink clamped")
	return true


func _damage() -> bool:
	var b := _world()
	var u := b.enemies[0]
	_equip(b.actors[2],R.STATIC_FIELD,1,4)
	_cast(b,2,R.SEAL,u)
	_check(u.sealed_until>b.clock and is_equal_approx(u.hp,4675),"silence with one amplified static proc")
	_cast(b,2,R.ARC,u,2,1.1)
	_check(is_equal_approx(u.hp,4675-4675*0.05*1.3-130),"arc has only one static proc")
	_check(is_equal_approx(b.enemies[2].hp,5000*0.95*0.95-100),"one jump per enemy")
	b = _world()
	u = b.enemies[0]
	_cast(b,1,R.GUSH,u,2,1.0)
	_check(u.hp==4840 and u.gush_armor==3 and u.gush_until>b.clock,"gush")
	_cast(b,0,R.VACUUM,u,3,1.0)
	_check(u.hp==4720 and b.enemies[1].hp==4880,"vacuum")
	_cast(b,1,R.STORM,u,1,1.3)
	_check(u.hp==4620 and b.enemies[1].hp==4780,"storm impact and splash %s/%s distance %s" % [u.hp,b.enemies[1].hp,u.pos.distance_to(b.enemies[1].pos)])
	var total: float = b.enemies[0].hp+b.enemies[1].hp+b.enemies[2].hp
	_cast(b,0,R.CASK,u,1,2.2)
	_check(total-b.enemies[0].hp-b.enemies[1].hp-b.enemies[2].hp==225,"cask first hit and two bounces")
	_cast(b,2,R.WORD,u,1,1.6)
	_check(u.hp<4620,"hostile word")
	return true


func _allies() -> bool:
	var b := _world()
	var h := b.hero
	var a := b.actors[2]
	var mana: float = a.loadout.stats.regen
	_equip(a,R.BRILLIANCE,2,4)
	_equip(b.actors[0],R.BRILLIANCE,1,4)
	b.step(b.DT)
	_check(is_equal_approx(a.loadout.stats.regen,mana+3),"strongest aura, personal double")
	_cast(b,2,R.GRAVE,h)
	b.actors[0]._hurt(4000,"测试",false)
	_check(is_equal_approx(h.hp,1),"zero id target, grave prevents death")
	_cast(b,1,R.WORD,h,1,1.6)
	_check(h.hp>=16,"friendly word heals")
	_cast(b,0,R.SHELL,h,1,0.65)
	_check(b.enemies[0].hp<5000,"shell on self")
	var ias: float = b.party[1].build.stats.ias
	_cast(b,2,R.BLOODLUST,b.party[1])
	_check(b.party[1].build.stats.ias==ias+20,"negative party id buff")
	_equip(a,R.WORD)
	var fired: int = a.hero.fired
	a.hero.mp = a.hero.max_mp
	_check(b.command_for(a.hero,"skill_0",h.pos,h.id),"lock ally")
	b.step(0.18)
	h.hp = 0
	b.step(0.45)
	_check(a.hero.fired==fired and a.hero.cd[0]==0 and a.hero.mp==a.hero.max_mp,"dead target cancels without payment")
	_check(not b.command_for(a.hero,"skill_0",h.pos,h.id),"cannot select a fallen ally")
	return true


func _summons() -> bool:
	var b := _world()
	var a := b.actors[2]
	_equip(a,R.INNER_BEAST,3,4)
	_equip(b.actors[1],R.INNER_BEAST,1,4)
	_cast(b,2,R.WOLVES,a.hero)
	var wolf: Dictionary = b.item_effects.summons[0]
	_check(b.command_units().size()==5 and wolf.squad_ias==35,"two wolves, strongest aura once")
	_cast(b,1,R.WOLVES,b.party[1])
	a.spells.refresh(a)
	_cast(b,2,R.WOLVES,a.hero)
	_check(not b.members.has(wolf.id) and b.command_units().size()==7,"only the caster's pack replaced")
	_cast(b,0,R.TRANCE,b.hero)
	_check(b.item_effects.summons[0].squad_ias==95,"trance includes summons")
	_cast(b,0,R.WARD,{"pos":b.hero.pos})
	var ward: Dictionary = b.item_effects.summons.back()
	var h := b.hero
	h.hp = 200
	b.step(1.0)
	_check(h.hp>=200+h.max_hp*0.02 and ward.attacks==0,"ward recovery, no attack")
	b.Companions.wound(b,ward,1,b.enemies[0])
	b.step(b.DT)
	_check(not b.members.has(ward.id),"ward can be destroyed")
	var u := b.enemies[0]
	u.hp = 5
	var s: Dictionary = b.item_effects.summons[0]
	b.Companions.damage(b,s,u,50)
	b.Companions.damage(b,s,u,50)
	_check(b.kills==1 and b.chests.size()==1,"summon kill pays once")
	return true


func _ults() -> bool:
	var b := _world()
	var u := b.enemies[0]
	u.hp = 250
	_cast(b,0,R.CULL,u)
	_check(u.hp==0 and b.hero.cd[0]==0 and b.party[1].boons.has(R.CULL),"execute reset and shared haste")
	b = _world()
	u = b.enemies[0]
	_cast(b,1,R.ASSASSINATE,u,1,2.2)
	_check(u.hp==4645,"assassinate")
	_cast(b,0,R.POLARITY,b.hero)
	_check(u.hp==4595 and b.enemies[1].hp==4950,"polarity affects the group")
	_cast(b,2,R.OFFERING,u,1,1.4)
	var first: Dictionary = b.item_effects.summons.back()
	_check(first.kind=="infernal" and first.max_hp==900,"offering summons infernal")
	b.actors[2].spells.refresh(b.actors[2])
	_cast(b,2,R.OFFERING,u,1,1.4)
	_check(not b.members.has(first.id) and b.item_effects.summons.size()==1,"replace infernal")
	_cast(b,1,R.ANGEL,b.party[1])
	_check(b.hero.build.stats.armor>999,"physical defense")
	return true
