extends SceneTree
const Battle = preload("res://scenes/rpg/survival/battle.gd")
const Items = Battle.Items
const Book = Battle.Book

var checks := 0
var failures := 0


func _check(ok: bool, reason: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	push_error(reason)


func _initialize() -> void:
	await process_frame
	for i in 3:
		_check(_catalogue(i)==80,"every live recipe for member %d" % i)
		_check(_spells(i)==30,"every card for member %d" % i)
	for test in [_spending,_support,_draft,_cooldown,_instant,_debuffs]:
		_check(test.call()==true,test.get_method()+" completed")
	print("Survival builds: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _world(index: int):
	var b := Battle.new(303)
	b.obstacles.clear()
	for h in b.party:
		h.timer = 60.0
		h.dir = Vector2.RIGHT
	for u in b.enemies:
		u.stun = 30.0
		u.max_hp = 5000.0
		u.hp = u.max_hp
	var a := b.actors[index]
	for j in 3: b.enemies[j].pos = a.hero.pos+Vector2(30,j*10)
	a.hero.mp = 2000
	b.select_member((index+1)%3)
	return b


func _catalogue(index: int) -> int:
	var count := 0
	var actions := 0
	for id in Items.IDS:
		if id in Items.REFERENCE or Items.parts(id).is_empty(): continue
		var b: Battle = _world(index)
		var a := b.actors[index]
		var l = a.loadout
		var u := b.enemies[1]
		var label := "%d %s" % [index,Items.title(id)]
		l.bag.clear()
		b.loadout.gold = Items.price(id)-1
		_check(not l.forge(id) and l.gold == Items.price(id)-1 and l.bag.is_empty(),label+" missing gold")
		b.loadout.gold += 1
		_check(l.forge(id) and b.loadout.gold==0 and b.loadout.bag.size()==1,label+" full price")
		_check(l.equip(0,5) and b.loadout.gear[5]<0 and l.gear[5]==id,label+" equip")
		a.sync_stats()
		_check(not Items.mods(id).is_empty() or not Items.desc(id).is_empty(),label+" documented effect")
		if Items.active(id):
			a.hero.mp = 2000
			if id == 167: a.item_effects.on_threat(a,u)
			if id == 174: a.item_effects.on_kill(a,b.enemies[0])
			_check(b.command_for(a.hero,"item_5",u.pos,u.id),label+" active")
			actions += 1
		b.step(0.05)
		_check(a.hero.hp>0 and a.hero.pos.is_finite() and b.hero.party_index!=index,label+" owner")
		count += 1
	print("Member %d · %d products · %d active" % [index,count,actions])
	return count


func _spells(index: int) -> int:
	var count := 0
	for id in Book.ALL.size():
		var b: Battle = _world(index)
		var a := b.actors[index]
		var label := "%d %s" % [index,Book.ALL[id].name]
		var passive: bool = Book.ALL[id].target=="passive"
		var slot := 5 if passive else 3
		var l = a.loadout
		# Test the actual sixth-level mana budget that opens ultimate cards.
		l.gain_xp(l.Lane.EXPERIENCE.total_xp[5])
		l.pending_levels.clear()
		l.known.clear()
		l.slots.fill(-1)
		l.sync_skills()
		a.skill_changed()
		a.hero.mp = a.hero.max_mp
		b.growth.pending.append(6)
		b.growth.choices.assign([id])
		_check(b.growth.learn(b,id,index,slot) and l.skill_rank(id)==1,label+" learn")
		var target := b.enemies[0]
		if not passive:
			var mana: float = a.hero.mp
			_check(b.command_for(a.hero,"skill_3",target.pos,target.id),label+" cast")
			b.step(1.1)
			_check(a.hero.fired==1 and a.hero.cd[3]>0 and b.hero.cd[3]==0 and a.hero.mp<mana,label+" payment")
		else:
			a.hero.hp *= 0.3
			a.hero.mp = 10
			a.hero.plumes = 2
			var near: float = b.enemies[1].hp
			var hp: float = a.hero.hp
			a.spells.after_cast(a,a.hero)
			var shot := {}
			a.spells.on_swing(a,shot)
			a._resolve_hit(target,60,false,shot)
			match id:
				Book.EMBERS: _check(a.hero.stacks==1,label)
				Book.SIPHON: _check(a.hero.hp>hp,label)
				Book.VOLLEY: _check(shot.has("charged"),label)
				Book.AMBUSH: _check(shot.ambush>0,label)
				Book.SPLASH: _check(b.enemies[1].hp<near,label)
				Book.FOCUS: _check(a.hero.mp>10,label)
				Book.GRIT: _check(a.spells.absorb(a,100)<100,label)
				Book.REAP:
					a.deal(target,10000,"pure")
					_check(a.hero.hp>hp,label)
				Book.ECHO: _check(shot.bonus>0,label)
		count += 1
	return count


func _spending() -> bool:
	var b := Battle.new(44)
	var g = b.party[0].build
	var m = b.party[2].build
	g.claim(42,1)
	m.gold = 1749
	_check(m.offer(107,true).price==2300 and g.offer(107,true).price==1750,"protect teammate's mail")
	_check(not g.forge(107,true,true) and m.gold==1749 and g.gear[1]==42,"retain mail")
	m.gold += 1
	_check(not g.forge(107,true) and g.forge(107,true,true) and m.gold==0 and g.gear[1]==107,"worn confirmation")
	m.claim(33)
	_check(g.offer(98).price==2150 and g.offer(98).missing.count(33)==1,"duplicate leaf once")
	m.gold = 2850
	_check(g.forge(98) and m.offer(99).price==700 and m.forge(99) and g.gold==0,"nested difference")
	return true


func _support() -> bool:
	var b := Battle.new(33)
	var a := b.actors[2]
	a.loadout.claim(107,0)
	a.sync_stats()
	b.party[1].pos += Vector2(520,0)
	for h in b.party: h.hp -= 300
	_check(b.command_for(a.hero,"item_0"),"Mek activation")
	for i in 3:
		var h := b.party[i]
		_check(is_equal_approx(h.max_hp-h.hp,300.0 if i==1 else 50.0),"living in radius %d"%i)
	_check(a.loadout.unequip(0),"stow used item")
	b.step(1.0)
	_check(b.loadout.equip(b.loadout.bag.size()-1,0) and is_equal_approx(b.loadout.item_cd(0),44.0),"shared bag cooldown")
	_check(not b.command("item_0"),"new wearer has no free cast")
	return true


func _draft() -> bool:
	var b := Battle.new(36)
	b.loadout.gain_xp(900)
	b.growth.share(b,b.loadout)
	b.growth.deal(b.party)
	_check(b.growth.pending==[2,3,4] and b.growth.choices.size()==3,"levels queued once")
	var hand := b.growth.choices.duplicate()
	var id: int = hand[0]
	var slot: int = b.growth.sockets(id)[0]
	b.select_member(2)
	_check(not b.growth.learn(b,id,0,5 if slot==0 else 0) and b.growth.choices==hand,"illegal socket leaves hand")
	_check(b.growth.learn(b,id,0,slot),"first reward")
	_check(b.growth.rank_after(b.party[0],id)==2 and b.growth.rank_after(b.party[2],id)==1,"learn or upgrade")
	b.growth.choices.assign([id])
	_check(b.growth.learn(b,id,0) and b.party[0].build.skill_rank(id)==2 and b.growth.pending==[4],"rank with one award")
	return true


func _cooldown() -> bool:
	var b: Battle = _world(2)
	var a := b.actors[2]
	var l = a.loadout
	var target := b.enemies[0]
	b.command_for(a.hero,"skill_0",target.pos)
	b.step(0.38)
	var cd: float = a.hero.cd[0]
	_check(cd>0 and a.hero.fired==1,"launch before rebinding")
	var health: float = target.hp
	l.known[Book.HUSH]=1
	l.slots[0]=Book.HUSH
	l.sync_skills()
	a.skill_changed()
	b.step(0.6)
	_check(a.hero.cd[0]==0 and (target.hp<health or health<5000),"airborne spell retains owner")
	l.slots[0]=Book.WAVE
	l.sync_skills()
	a.skill_changed()
	_check(is_equal_approx(a.hero.cd[0],cd-0.6),"stored skill keeps cooldown")
	return true


func _instant() -> bool:
	var b: Battle = _world(1)
	var a := b.actors[1]
	a.loadout.claim(86,0)
	a.loadout.gain_xp(100)
	b.growth.share(b,a.loadout)
	var u := b.enemies[1]
	_check(b.command_for(a.hero,"item_0",u.pos,u.id),"instant Midas kill")
	_check(b.growth.choices.size()==3 and b.growth.pending==[2],"no empty pause outside simulation")
	return true


func _debuffs() -> bool:
	var b: Battle = _world(2)
	var u := b.enemies[0]
	var first := b.actors[0]
	var caster := b.actors[2]
	first.item_effects._tag(first,u,"medallion",6.0)
	caster.item_effects._tag(caster,u,"cyclone",0.2)
	b.step(0.25)
	_check(not u.item_invulnerable and first.hero.dealt==0 and caster.hero.dealt==50,"cyclone damage belongs to caster")
	return true
