extends "res://scenes/rpg/hunt_battle.gd"
## A single open world. The Hunt contexts own actions, never world ticks.
const Member = preload("res://scenes/rpg/survival/member.gd")
const Arsenal = preload("res://scenes/hunt/classic/arsenal.gd")
# Preserve the three original role IDs stored by formations.
const AVAILABLE := [1,2,0,3,4]
const EXPEDITION := [1,3,4,1,2,0]
const WOODLAND := [1,2,0,1,2,0]
const Rogue = preload("res://scenes/rpg/survival/rogue_book.gd")
const RogueMagic = preload("res://scenes/rpg/survival/rogue_magic.gd")
const Camps = preload("res://scenes/rpg/survival/rogue_camps.gd")
const CampAI = preload("res://scenes/rpg/survival/rogue_camp_ai.gd")
const ROGUE := [5,6,7,5,6,7]
const Growth = preload("res://scenes/rpg/survival/growth.gd")
const Items = preload("res://scenes/hunt/items.gd")
const Orders = preload("res://scenes/rpg/survival/orders.gd")
const Loot = preload("res://scenes/rpg/survival/loot.gd")
const Companions = preload("res://scenes/rpg/survival/companions.gd")
const Wilds = preload("res://scenes/rpg/survival/wilds.gd")
const TeamMagic = preload("res://scenes/rpg/survival/team_magic.gd")
const WARNING_SECONDS := 12.0
const TRAVEL_SPEED := 6
const FIRE_RADIUS := 144.0
const FIRE_POS := Groups.SPAWN
var wilds := Wilds.new()
var team_magic := TeamMagic.new()
var rests := 0
var _fought := false
var actors: Array[Member] = []
var growth: Growth
var seed_used: int
var hunts := 0
var defeated_hunts := 0
var rescues := 0
var _reward_count := 0
var _retry_at := 0.0
var incoming := Vector2.ZERO
var fast_travel := false
var loot_roll := RandomNumberGenerator.new()
var loot := Loot.new()
var _opening_seal := false
var _next_unit := MAX_MEMBERS
var roster: Array[int] = []
var rogue := false
var rogue_magic := RogueMagic.new()
var camps := Camps.new()
var allow_stunned_queue := false


class TeamBuild extends Arsenal:
	func _init() -> void:
		super()
		uses_secret_shop = false
		shop_hint = "全装备随时购买与合成（无神秘商店限制）"

	# A transfer moves a physical instance. Never mint a fresh item, refund
	# it or run automatic crafting on the way through the shared stash.
	func receive(piece: Dictionary, slot: int) -> bool:
		if piece.is_empty() or slot < -1 or slot>=gear.size(): return false
		if slot==-1:
			bag.append(piece)
		else:
			if gear[slot]>=0 or material_only(piece.item): return false
			_put(slot,piece)
			_rebuild()
		return true

	func material_only(id: int) -> bool:
		return Items.scroll(id) and not Items.active(id)

	func free_slot(id: int) -> int:
		if Items.scroll(id) and Items.active(id): return gear.find(-1)
		return super(id)

	func equip(index: int, slot := -1) -> bool:
		if index>=0 and index<bag.size() and material_only(bag[index].item):
			return _fail("配方卷轴只能存入共享背包")
		return super(index,slot)

	func claim(id: int, slot: int = -1, from_chest := false) -> bool:
		if slot>=0 and material_only(id): return false
		return super(id,slot,from_chest)

	func swap_slots(first: int, second: int) -> bool:
		if not super(first,second): return false
		_rebuild()
		return true

	func roster() -> Array:
		return Profiles.WOODS + Profiles.PURSUERS

	func _rows_for(definition: Dictionary) -> Array:
		var rows := super(definition)
		for i in RAZES.size():
			var row: Dictionary = rows[RAZES[i]]
			row.desc = "沿当前朝向在 %d 距离爆发。三段共享等级，各自冷却 10 秒。选中英雄可见落点。" % roundi(row.reach/Skills.SCALE)
		return rows

	func item_description(id: int) -> String:
		var text := super(id)
		if id in [78,83,107,158,171,179]: return "主动惠及 260 范围内的队友。"+text
		return text


class RogueBuild extends TeamBuild:
	var squad_bonuses := {}

	func set_hero(index: int) -> void:
		if index not in Rogue.ROLES:
			super(index)
			return
		profile = Rogue.profile(index)
		hero_id = profile.code
		base = Profiles.stats(profile)
		melee = base.projectile_speed<=0.0
		ranger = false
		skill_rows = Rogue.rows().duplicate()
		group_count = Rogue.END
		known.clear()
		slots.fill(-1)
		slots[0] = profile.opening[0]
		known[slots[0]] = 1
		sync_skills()

	func sync_skills() -> void:
		# Use private rows for values that scale with the owner's rank.
		for id in [Rogue.BLINK,Rogue.GRAVE,Rogue.WORD,Rogue.ASSASSINATE,Rogue.VACUUM]:
			var n := maxi(1,learned_rank(id))
			var row: Dictionary = Rogue.rows()[id].duplicate()
			match id:
				Rogue.BLINK: row.reach = [925,1000,1075,1150][n-1]*Skills.SCALE
				Rogue.WORD: row.reach = [525,600,675,750][n-1]*Skills.SCALE
				Rogue.GRAVE: row.reach = (400+150*n)*Skills.SCALE
				Rogue.ASSASSINATE:
					row.reach = (1500+500*n)*Skills.SCALE
					row.windup = [1.7,1.65,1.5][n-1]
				Rogue.VACUUM: row.radius = (150+100*n)*Skills.SCALE
			skill_rows[id] = row
		super()

	func stats_with(gear_slots: Array, effects: Dictionary) -> Dictionary:
		if not free_build: return super(gear_slots,effects)
		var merged := effects.duplicate()
		for stat in squad_bonuses:
			merged[stat] = merged.get(stat,0.0)+squad_bonuses[stat]
		var n := skill_rank(Rogue.BLOOD)
		if n>0:
			merged.armor = merged.get("armor",0.0)+3*n
			merged.hp_regen = merged.get("hp_regen",0.0)+1+n
		var result := super(gear_slots,merged)
		result.range += 100*skill_rank(Rogue.AIM)
		return result


func _init(seed_value := -1, opening_seal := false, size := 3, roles := []) -> void:
	rogue = not roles.is_empty() and roles[0] in Rogue.ROLES
	var pool: Array = Rogue.ROLES if rogue else AVAILABLE
	for i in clampi(size,1,MAX_MEMBERS):
		var fallback: int = ROGUE[i] if rogue else ROLES[i%ROLES.size()]
		roster.append(roles[i] if i<roles.size() and roles[i] in pool else fallback)
	seed_used = randi() if seed_value < 0 else seed_value
	_opening_seal = opening_seal
	growth = Growth.new(seed_used,rogue)
	loot_roll.seed = seed_used ^ 0x4C4F4F54
	super("survival",roster.size(),seed_used)
	command_queue = Orders.new()
	objective = {}
	for h in party:
		actors.append(_new_member(h,seed_used+7919*(h.party_index+1)))
		actors.back().project_order()
	exploration.update(self)


func _new_member(h: Dictionary, seed_value: int) -> Member:
	return Member.new(self,h,seed_value)


func _build(index: int, seed_value: int):
	var run: TeamBuild = RogueBuild.new() if rogue else TeamBuild.new()
	run.start_build(roster[index],seed_value)
	if index > 0: run.stash = party[0].build.stash
	if roster[index] == 0 and _opening_seal:
		run.slots[0] = Book.SEAL
		run.known = {Book.SEAL:1}
		run.sync_skills()
	run.claim(36,2)
	run.claim(18,3)
	if index == 0: run.claim(48)
	for item in [36,18,48]: loot.note_item(item)
	return run


func _setup_world() -> void:
	if rogue: camps.setup(self)
	else: super()


func _create_squad(p: Vector2, level: int, boss: bool, lineup := "", fixed_camp := false) -> Dictionary:
	if not boss and (lineup=="centaurs" or (squads.size()==2 and p==Groups.OPENING[2])):
		# The clearing is a fixed pair, independent of chosen squad size.
		if lineup.is_empty():
			# Keep the seeded formation draw for the rest of the map.
			Groups.formation({"boss":false,"level":level,"tier":Groups.tier_for(level,false)},_rng)
		var group := super(p,level,false,"GG",fixed_camp)
		wilds.populate(group,roll)
		return group
	if rogue and lineup in ["","trail","high","ancients"]:
		var codes := camps.composition(self,p,level,boss,lineup)
		var roles := ""
		for code in codes: roles += code if code in ["B","S","H"] else "G"
		var group := super(p,level,boss,roles,fixed_camp)
		camps.configure(self,group,codes,lineup)
		return group
	var count := roster.size()
	if count==3 or not lineup.is_empty(): return super(p,level,boss,lineup,fixed_camp)
	# Roll the original camp exactly once. Scale from departure strength,
	# never current selection, losses, rescues or temporary units.
	var basis := {"boss":boss,"fixed_camp":fixed_camp,"level":level,"tier":Groups.tier_for(level,boss)}
	var base := Groups.formation(basis,_rng)
	var roles := base
	if count>3:
		roles += "GSG".left(count-3) if level>1 and not boss else "G".repeat(count-3)
	elif not boss:
		roles = base.left(maxi(1,base.length()+count-3))
	# Keep all four opening boss roles even on a solo run.
	var group := super(p,level,boss,roles,fixed_camp)
	var hp_scale: float = ([0.44,0.73,1.0,1.15,1.3,1.45] if boss else [0.8,0.93,1.0,1.04,1.08,1.12])[count-1]
	var attack_scale: float = ([0.46,0.73,1.0,1.0,1.0,1.0] if boss else [0.65,0.85,1.0,1.0,1.0,1.0])[count-1]
	for u: Dictionary in group.members:
		u.max_hp = roundf(u.max_hp*hp_scale)
		u.hp = u.max_hp
		u.dmg *= attack_scale
		u.spell_power *= attack_scale
	# Normalize ordinary camp rewards, including the opening 230 XP / 56
	# gold. Splitting the last remainder avoids rounding extra team income.
	if not boss:
		var xp := 105+17*level+(base.length()-1)*(45+9*level)
		var gold := 32+2*mini(10,level)+(base.length()-1)*(10+mini(10,level))
		var left: int = group.members.size()
		for u: Dictionary in group.members:
			u.camp_xp = floori(xp/float(left))
			u.camp_gold = floori(gold/float(left))
			xp -= u.camp_xp
			gold -= u.camp_gold
			left -= 1
	return group


func current() -> Member:
	return actors[hero.get("owner_index",hero.party_index)]


func command_units() -> Array[Dictionary]:
	if item_effects.summons.is_empty(): return party
	return party + item_effects.summons


func unit_at(index: int) -> Dictionary:
	if index < MAX_MEMBERS: return super(index)
	return members.get(-index-1,{})


func select_member(index: int) -> bool:
	if index < MAX_MEMBERS: return super(index)
	var unit := unit_at(index)
	if unit.get("hp",0)<=0: return false
	hero = unit
	# The HUD still needs the team's gold and experience. Personal commands
	# are rejected for this unit before any build or inventory lookup.
	loadout = current().loadout
	_project_selection()
	return true


func add_companion(owner: Member, kind: String, power: float, duration: float) -> Dictionary:
	var unit := Companions.make(self,owner,_next_unit,kind,power,duration)
	_next_unit += 1
	members[unit.id] = unit
	item_effects.summons.append(unit)
	return unit


func _expire_companions() -> void:
	for i in range(item_effects.summons.size()-1,-1,-1):
		var s: Dictionary = item_effects.summons[i]
		var owner := actors[s.owner_index]
		if s.hp>0 and owner.hero.hp>0 and clock+EPS<s.until: continue
		s.hp = 0
		owner.item_effects.summons.erase(s)
		item_effects.summons.remove_at(i)
		command_queue.clear(s.party_index)
		members.erase(s.id)
		if hero.id == s.id:
			if not select_member(s.owner_index):
				for h in party:
					if select_member(h.party_index): break
		for u in enemies:
			if u.get("victim",-1)!=s.id: continue
			_cancel(u)
			u.erase("victim")
			u.erase("trail")
			u.erase("attack_id")
		for j in range(bolts.size()-1,-1,-1):
			if bolts[j].target_id==s.id: bolts.remove_at(j)


func member_cue(kind: String, pos: Vector2, to: Vector2, value: float, h: Dictionary) -> void:
	cue_actor = h
	cue.emit(kind,pos,to,value)
	cue_actor = {}


func blocked() -> bool:
	return phase != "fight" or not growth.pending.is_empty() or rescues > 0 or not loot.opened.is_empty()


func can_speed_up() -> bool:
	if blocked() or in_combat or boss_count>0 or clock+EPS>=next_boss_at-WARNING_SECONDS: return false
	for h in command_units():
		if h.hp>0 and h.order in ["attack","cast","channel"]: return false
	return true


func credit(member: Member, u: Dictionary, group: Dictionary) -> void:
	if not _by_id.has(u.id): return
	_dirty = true
	_fought = true
	_by_id.erase(u.id)
	if u.get("dominated",false): return
	member.magic.collect(member.hero,u)
	if u.has("hero_id"):
		u.record.defeated_at = clock
		member.magic.requiem(member,u,true)
	kills += 1
	if u.captain:
		group.captain_id = -1
		if group.boss:
			boss_kills += 1
			if group.members.any(func(v): return v.hp>0):
				notice.emit("首领已倒下，宝箱已落地  ·  清完随从才能救援")
		else: captain_kills += 1
		chests.append({"id":group.id,"pos":u.pos,"tier":group.tier,"level":u.level,
			"squad_id":group.id,"boss":group.boss})
		cue.emit("pickup",u.pos,u.pos,0.0)
	member._award_kill(u)
	growth.share(self,member.loadout)


func _sweep() -> void:
	_dirty = false
	var refreshed := false
	for i in range(enemies.size()-1,-1,-1):
		var u := enemies[i]
		if u.hp>0: continue
		var group: Dictionary = _by_squad[u.squad_id]
		group.members.erase(u)
		enemies.remove_at(i)
		if not group.members.is_empty(): continue
		_by_squad.erase(group.id)
		squads.erase(group)
		cleared_squads += 1
		if group.boss:
			boss_count -= 1
			if group.has("record"): group.record.cleared_at = clock
			defeated_hunts += 1
			_reward_count += 1
			if rogue:
				refreshed = true
				notice.emit("追兵已肃清  ·  全图营地已刷新为第 %d 阶防线" % defeated_hunts)
			else:
				notice.emit("追兵已肃清  ·  继续探索")
		elif group.has("separate_aggro"):
			wilds.camp = {}
			_pending.append({"at":clock+30.0,"from":group.home,"centaurs":true})
		else: _queue_respawn(group)
	if rogue:
		if refreshed: camps.refresh_map(self)
		camps.retire(self)


func _unsafe() -> bool:
	if boss_count>0 or not bolts.is_empty(): return true
	if rogue and rogue_magic.pending_damage(): return true
	for g in squads:
		if g.active: return true
	for a in actors:
		if a.has_pending_damage(): return true
	for s in item_effects.summons:
		if s.hp>0 and s.windup>=0: return true
	return false


func _resolve_encounter() -> void:
	# Skill refresh is a single edge after contact, never a per-frame
	# cooldown bypass for casting in an empty clearing. Include instant kills.
	if not _fought and not _active.is_empty(): _fought = true
	in_combat = _unsafe()
	if in_combat or not _fought: return
	for a in actors:
		if a.hero.hp>0: a.spells.refresh(a)
	_fought = false


func away_from_fire() -> Dictionary:
	for h in party:
		if h.hp>0 and h.pos.distance_to(spawn_point)>FIRE_RADIUS: return h
	return {}


func rest_blocker() -> String:
	if blocked() or _living().is_empty(): return "小队暂时无法休整"
	if boss_count>0: return "仍有追兵，清完随从才能休整"
	if in_combat or _unsafe(): return "尚未脱战，等待攻击和持续伤害结清"
	var away := away_from_fire()
	if not away.is_empty(): return "F%d %s 尚未回到篝火圈内" % [away.party_index+1,away.name]
	for a in actors:
		if a.hero.hp>0 and a.hero.order=="channel": return "等待队员完成引导"
	return ""


func rest() -> bool:
	if not rest_blocker().is_empty(): return false
	rests += 1
	fast_travel = false
	for a in actors:
		var i: int = a.hero.party_index
		command_queue.clear(i)
		a.rest_at(spawn_point+_offset(i))
	_separate()
	_project_views()
	cue.emit("heal",spawn_point,spawn_point,0.0)
	notice.emit("篝火休整完毕  ·  全队已恢复，追兵出发时间不变")
	return true


func _living() -> Array[Dictionary]:
	return party.filter(func(h): return h.hp>0)


func rescue(index: int) -> bool:
	if phase != "fight" or rescues <= 0 or index < 0 or index >= party.size(): return false
	if not party[index].dead or hero.hp <= 0: return false
	actors[index].revive(hero.pos)
	rescues -= 1
	exploration.update(self)
	notice.emit("%s 已归队" % party[index].name)
	return true


func _check_party() -> void:
	_expire_companions()
	for h in party:
		if h.hp<=0 and not h.dead:
			command_queue.clear(h.party_index)
			actors[h.party_index].die()
	super()
	if phase == "lost":
		growth.choices.clear()
		growth.pending.clear()
		rescues = 0
		_reward_count = 0


func _squad_focus() -> Vector2:
	# Even the caster's flank and the initial facing must be independent
	# of portrait selection. Initial camps are made before heroes exist.
	var living := _living()
	return spawn_point if living.is_empty() else living[hunts%living.size()].pos


func _outside_sight(p: Vector2, boss: bool) -> bool:
	# Reject the entire escort ring, including the small fog refresh margin.
	var radius := 88.0 if boss else 72.0
	var limit := maxf(620.0 if boss else 0.0,Exploration.SIGHT+radius+6.0)
	for h in command_units():
		if h.hp>0 and h.pos.distance_to(p)<=limit: return false
	# Read the owners directly. A ward can be placed immediately before
	# this tick, before the next render projection merges the observers.
	for a in actors:
		for ward in a.supplies.wards:
			if ward.item==200 and ward.until>clock and ward.pos.distance_to(p)<=Exploration.WARD_SIGHT+radius:
				return false
	return true


func _location(boss: bool, old: Vector2) -> Vector2:
	var focus := _squad_focus()
	var context := {"hero":{"pos":focus},"squads":squads,"obstacles":obstacles}
	var fallback := Vector2.ZERO
	var roll := _rng
	for attempt in 12:
		var p := Groups.location(context,roll,boss,old)
		if p == Vector2.ZERO or not _outside_sight(p,boss): continue
		if not boss or p.distance_to(focus)<=1020.0: return p
		# Near a corner the global sampler can miss the local ring. Retain
		# a safe fallback and retry without rerolling subsequent camps.
		if fallback == Vector2.ZERO:
			roll = RandomNumberGenerator.new()
			roll.seed = _rng.state
		if fallback == Vector2.ZERO or p.distance_to(focus)<fallback.distance_to(focus):
			fallback = p
	return fallback


func _retire_hunt() -> void:
	var oldest := {}
	for g in squads:
		if not g.boss: continue
		if oldest.is_empty(): oldest = g
		if g.captain_id == -1:
			oldest = g
			break
	if oldest.is_empty(): return
	for u in oldest.members:
		u.hp = 0.0
		_by_id.erase(u.id)
		enemies.erase(u)
	_active = _active.filter(func(u): return u.squad_id!=oldest.id)
	for i in range(bolts.size()-1,-1,-1):
		var bolt := bolts[i]
		if not bolt.friendly and bolt.attacker.squad_id == oldest.id: bolts.remove_at(i)
	for a in actors:
		for i in range(a.effects.size()-1,-1,-1):
			if a.effects[i].owner.get("squad_id",-1)==oldest.id: a.effects.remove_at(i)
	_by_squad.erase(oldest.id)
	squads.erase(oldest)
	boss_count -= 1


func _schedule() -> void:
	if clock+EPS >= next_boss_at-WARNING_SECONDS and clock >= _retry_at:
		_schedule_hunt()
	for i in range(_pending.size()-1,-1,-1):
		var entry := _pending[i]
		if clock < entry.at: continue
		# A centaur camp that was still fighting during a full refresh can
		# die later. Its replacement must now follow the upgraded tier.
		if entry.has("centaurs") and (not rogue or camps.camp_tier == 0):
			if not wilds.near_home(self,entry.from):
				_create_squad(entry.from,5,false,"centaurs")
				_pending.remove_at(i)
			continue
		var p := camps.replacement(self,entry.from) if rogue else _location(false,entry.from)
		if p == Vector2.ZERO: entry.at = clock+1.0
		else:
			var level := camps.respawn_level(self,p) if rogue else Groups.level_for(self,_rng,false)
			_create_squad(p,level,false)
			_pending.remove_at(i)


func next_captain() -> Dictionary:
	return Profiles.ALL[Profiles.PURSUERS[hunts%Profiles.PURSUERS.size()]]


func _schedule_hunt() -> void:
	# Reserve a real point before the deadline. Recheck after movement and
	# camp respawns, keeping the old hunters alive if no safe site is left.
	if incoming!=Vector2.ZERO and (not _outside_sight(incoming,true)
			or not Groups.spaced(incoming,squads,200.0,"home")
			or not Groups.spaced(incoming,squads,185.0)):
		incoming = Vector2.ZERO
	if incoming == Vector2.ZERO:
		incoming = _location(true,Vector2.ZERO)
		if incoming == Vector2.ZERO:
			_retry_at = clock+1.0
			return
		if clock+EPS < next_boss_at: cue.emit("warn",hero.pos,incoming,0)
	if clock+EPS < next_boss_at: return
	if boss_count >= BOSS_LIMIT: _retire_hunt()
	var group := _create_squad(incoming,Groups.level_for(self,_rng,true),true)
	group.departure = clock
	hunts += 1
	var difficulty: int = group.level
	var lead := Wilds.Source.captain(group,hunts,difficulty,clock)
	if rogue: Camps.Creeps683d.tune_pursuer(self,group,lead)
	# The captain caps at 25, escort levels continue to grow.
	group.level = difficulty if not rogue else maxi(difficulty,lead.level)
	notice.emit("第 %d 轮追猎  ·  Lv.%d %s率队出发" % [hunts,lead.level,lead.name])
	next_boss_at += BOSS_INTERVAL
	incoming = Vector2.ZERO


func visible_at(point: Vector2) -> bool:
	if super(point): return true
	for ward in supplies.wards:
		if ward.item == 200 and point.distance_to(ward.pos) <= Exploration.WARD_SIGHT: return true
	return false


func march_target(h: Dictionary, approach_allowed := true) -> Dictionary:
	if h.get("item_hidden",false) or h.get("item_disarm",false): return {}
	var best := {}
	# Melee must notice the pack before walking straight through its front rank.
	var limit: float = maxf(h.range,ALERT_RANGE) if approach_allowed else h.range
	var nearest := limit*limit
	for u in enemies:
		if u.hp <= 0 or u.get("item_invulnerable",false): continue
		var d: float = h.pos.distance_squared_to(u.pos)
		if d > nearest or is_blocked(h.pos,u.pos) or not visible_at(u.pos): continue
		nearest = d
		best = u
	return best


func _victim(u: Dictionary) -> Dictionary:
	var best := {}
	var distance := INF
	for h in command_units():
		if h.hp<=0: continue
		var d: float = h.pos.distance_to(u.pos)
		if h.get("temporary",false):
			if u.boss and (d>ALERT_RANGE or is_blocked(u.pos,h.pos)): continue
		elif _concealed(h): continue
		if not u.boss and (d>Exploration.SIGHT or is_blocked(u.pos,h.pos)): continue
		if u.get("victim",-1)==h.id: return h
		if d < distance:
			best = h
			distance = d
	if best.is_empty() and u.boss:
		# If all heroes vanish the chase continues, without granting an
		# attack or a targeted cast through smoke or invisibility.
		for h in party:
			if h.hp>0 and h.pos.distance_to(u.pos)<distance:
				best = h
				distance = h.pos.distance_to(u.pos)
	return best


func _concealed(h: Dictionary) -> bool:
	if h.get("temporary",false): return false
	var a := actors[h.party_index]
	return h.get("item_hidden",false) or a.supplies.smoked(a)


func _tick_actor(u: Dictionary, dt: float, attack_speed := 1.0) -> void:
	if u.get("dazed_until",0.0)>clock: attack_speed *= 0.25
	super(u,dt,attack_speed)


func _mob_step(u: Dictionary, dt: float) -> void:
	if not rogue:
		_enemy_action(u,dt)
		return
	# Compose with item effects for this action only.
	var speed: float = u.get("item_speed",1.0)
	var silence: float = u.get("item_silence",0.0)
	u.item_silence = maxf(silence,u.get("sealed_until",0.0)-clock)
	var slow := 0.0
	if u.get("dazed_until",0.0)>clock: slow = 0.75
	if u.get("gush_until",0.0)>clock: slow = maxf(slow,0.4)
	if u.get("shrapnel_at",0.0)>clock: slow = maxf(slow,u.shrapnel_slow)
	u.item_speed = speed*(1.0-slow)
	var taunt: Dictionary = members.get(u.get("taunt",-1),{})
	if u.get("taunt_until",0.0)>clock and taunt.get("hp",0)>0:
		u.moving = false
		if u.has("hero_id"):
			# Keep the actual pursuer's attack point, projectile and timers.
			u.item_silence = maxf(u.item_silence,u.taunt_until-clock)
			Wilds.Source.pursue(actors[taunt.party_index],u,taunt.pos,dt)
		elif u.stun<=0 and u.recovery<=0 and not u.get("item_invulnerable",false):
			var reach: float = u.range+(26.0 if u.has("neutral") else 0.0)
			if u.pos.distance_to(taunt.pos)>reach or is_blocked(u.pos,taunt.pos):
				u.windup = -1.0
				_walk(u,taunt.pos,u.speed,dt)
			elif u.get("item_disarm",0.0)<=0: _attack(u,taunt,dt)
	else:
		_enemy_action(u,dt)
	u.item_speed = speed
	u.item_silence = silence


func _enemy_action(u: Dictionary, dt: float) -> void:
	if u.has("camp_code"):
		CampAI.step(self,u,dt)
		return
	if u.has("hero_id"):
		wilds.pursue(self,u,dt)
		return
	if u.has("neutral"):
		wilds.neutral_step(self,u,dt)
		return
	u.moving = false
	if u.stun>0 or u.recovery>0: return
	if u.cast!="":
		_advance_threat(u,dt)
		return
	var v := _victim(u)
	if v.is_empty():
		u.windup = -1.0
		if u.has("trail"): _walk(u,u.trail,u.speed,dt)
		return
	u.victim = v.id
	u.trail = v.pos
	if _concealed(v) or is_blocked(u.pos,v.pos) or u.pos.distance_to(v.pos)>Exploration.SIGHT:
		u.windup = -1.0
		_walk(u,v.pos,u.speed,dt)
		return
	var actor = View.new(self,v) if v.get("temporary",false) else actors[v.party_index]
	if u.get("item_silence",0.0)<=0 and _start_threat(actor,u,v):
		u.rush_contacts = {}
		for other in actors:
			if other != actor and other.hero.hp>0: other.item_effects.on_threat(other,u)
		return
	if EnemyAI.reposition(actor,u,dt): return
	if u.pos.distance_to(v.pos)>u.range:
		u.windup = -1.0
		_walk(u,v.pos,u.speed,dt)
	elif u.get("item_disarm",0.0)<=0: _attack(u,v,dt)


func _start_threat(actor, u: Dictionary, v: Dictionary) -> bool:
	if not v.get("temporary",false): return actor._begin_threat(u)
	var group: Dictionary = _by_squad[u.squad_id]
	if u.special=="" or u.next_cast>clock or group.spell_at>clock: return false
	var skill := EnemyAI.choose(actor,u,group)
	if skill=="": return false
	return EnemyAI.begin(actor,u,group,_patient(u) if skill=="heal" else v,skill)


func wound(victim: Dictionary, amount: float, label: String, spell: bool) -> void:
	if victim.get("temporary",false):
		Companions.wound(self,victim,amount,_attacker)
		return
	var runtime := actors[victim.party_index]
	runtime._attacker = _attacker
	runtime._hurt(amount,label,spell)
	runtime._attacker = {}


func _advance_bolts(dt: float) -> void:
	for i in range(bolts.size()-1,-1,-1):
		var bolt := bolts[i]
		if bolt.launched == clock: continue
		var v: Dictionary = enemy(bolt.target_id) if bolt.friendly else members.get(bolt.target_id,{})
		if not v.is_empty() and v.hp>0:
			bolt.dir = bolt.pos.direction_to(v.pos)
			bolt.pos = bolt.pos.move_toward(v.pos,bolt.speed*dt)
			if bolt.pos.distance_to(v.pos)>0.1: continue
			if bolt.friendly and bolt.attacker.get("temporary",false):
				Companions.damage(self,bolt.attacker,v,bolt.amount)
			elif bolt.friendly:
				actors[bolt.attacker.party_index]._resolve_hit(v,bolt.amount,false,bolt)
			else:
				_attacker = bolt.attacker
				wound(v,bolt.amount,bolt.source+"普攻",false)
				_attacker = {}
		bolts.remove_at(i)


func _project_views() -> void:
	effects.clear()
	supplies.wards.clear()
	for actor in actors:
		effects.append_array(actor.effects)
		supplies.wards.append_array(actor.supplies.wards)
	_project_selection()
	exploration.update(self)


func _separate() -> void:
	# Axe Squad 6.83d disables inter-unit pushing so tactical positioning,
	# kiting and AoE clustering stay unobstructed; terrain & formation slots remain.
	if rogue: return
	super()


func pick_height(u: Dictionary) -> float:
	return 20.0 if u.kind == "boss" else 14.0


func pick(pos: Vector2) -> int:
	if not rogue: return super(pos)
	var choice := -1
	var nearest := INF
	for u in enemies:
		if u.hp <= 0: continue
		var height := pick_height(u)
		var dist := pos.distance_to(u.pos - Vector2(0, height))
		if dist < nearest and dist <= height + 10.0 and visible_at(u.pos):
			nearest = dist
			choice = u.id
	return choice


func _settle_formation() -> void:
	if rogue: return
	# A late frontliner can push a faster backliner off an already reached
	# slot. Let the latter settle back at walking speed after the body passes.
	var units := command_units()
	for h in units:
		if not h.has("formation_goal") or h.order!="idle": continue
		if not h.has("settle_until"): h.settle_until = clock+1.0
		for other in units:
			if other.order in ["move","attack_move"] and other.pos.distance_to(h.pos)<135:
				h.settle_until = clock+1.0
		if h.hp<=0 or h.hold or h.windup>=0 or h.stun>0 or clock>=h.settle_until:
			h.erase("formation_goal")
			h.erase("settle_until")
			continue
		var goal: Vector2 = h.formation_goal
		if goal.distance_to(h.pos)<0.05: continue
		var clear := true
		for other in units:
			if other.id!=h.id and other.hp>0 and other.pos.distance_to(goal)<34:
				clear = false
				break
		if clear: h.pos = _outside(h.pos.move_toward(goal,90.0*DT),h.pos)


func step(dt: float) -> void:
	if blocked(): return
	if fast_travel and not can_speed_up(): fast_travel = false
	super(dt*TRAVEL_SPEED if fast_travel else dt)
	_project_views()


func _tick(dt: float) -> void:
	clock += dt
	_check_party()
	if phase != "fight": return
	for a in actors: a.clock = clock
	command_queue.advance(self)
	if _dirty: _sweep()
	_schedule()
	if clock >= _presence_check:
		_sense()
		if rogue: camps.retire(self)
		_presence_check = clock+0.12
	wilds.patrol(self,dt)
	team_magic.update_team(self)
	if rogue: rogue_magic.tick(self)
	loot.tick_ground(dt)
	for a in actors: a.advance_status(dt)
	_update_groups(dt)
	if _active.is_empty(): _separate()
	_advance_bolts(dt)
	for a in actors: a.act(dt)
	for s in item_effects.summons: Companions.step(self,s,dt)
	_settle_formation()
	if _dirty: _sweep()
	_check_party()
	if phase != "fight": return
	_resolve_encounter()
	if _reward_count>0:
		rescues = mini(_reward_count,party.size()-_living().size())
		_reward_count = 0
	growth.deal(party)
	loot.resolve(self)
	if fast_travel and not can_speed_up():
		# Discard the unspent accelerated time before the next attack tick.
		fast_travel = false
		_remainder = 0.0
	if blocked(): _remainder = 0.0


func can_command_for(h: Dictionary, action: String, point: Vector2, victim: int) -> bool:
	if allow_stunned_queue and h.stun > 0.0:
		var saved_stun: float = h.stun
		h.stun = 0.0
		var ok := can_command_for(h, action, point, victim)
		h.stun = saved_stun
		return ok
	if blocked() or h.hp<=0: return false
	if h.get("temporary",false) and (action not in Companions.ACTIONS or not members.has(h.id)): return false
	if h.kind=="ward" and action not in ["move","guard","stance","stop"]: return false
	if action in ["stop","guard","stance"]: return true
	if action == "attack":
		var foe := enemy(victim)
		return h.stun<=0 and not foe.is_empty() and visible_at(foe.pos) and not foe.get("item_invulnerable",false)
	if action in ["move","attack_move"]: return h.stun<=0 and point.is_finite()
	var a := actors[h.party_index]
	if action.begins_with("swap_"):
		var slot := int(action.get_slice("_",1))
		return slot>=0 and slot<6 and victim>=0 and victim<6 and slot!=victim and h.build.gear[slot]>=0
	if action.begins_with("item_"):
		var slot := int(action.get_slice("_",1))
		if slot<0 or slot>=6: return false
		var id: int = h.build.gear[slot]
		return Items.active(id) and a.item_aim_error(id,point,victim).is_empty()
	if h.stun>0: return false
	if loot.is_transfer(action):
		return loot.transfer_error(self,h,action,point,victim).is_empty()
	if action in ["pickup","collect"]: return loot.can_pick(self,a,victim,action=="collect")
	if action in ["potion","mana"]: return a.potion_cd<=EPS
	if action == "cast" or action.begins_with("skill_"):
		var slot := 0 if action=="cast" else int(action.get_slice("_",1))
		return a.can_aim(slot) and a.aim_error(slot,point,victim).is_empty()
	return false


func command_for(h: Dictionary, action: String, point := Vector2.ZERO, victim := -1) -> bool:
	if not can_command_for(h,action,point,victim): return false
	if action.begins_with("swap_"): return swap_gear(h,int(action.get_slice("_",1)),victim)
	if action not in ["potion","mana"]:
		h.erase("formation_goal")
		h.erase("settle_until")
	if h.get("temporary",false):
		Companions.command(self,h,action,point,victim)
		_record(h,action,point,victim)
		if h.id == hero.id: _project_selection()
		return true
	var a := actors[h.party_index]
	match action:
		"guard": a.stand(true)
		"stance": a.stand(true,true) # H: strict stop until the next order.
		"stop": a.stand(false)       # S: cancel the order and resume alert.
		"pickup","collect": loot.start(self,a,victim,action=="collect")
		"move","attack_move":
			a.move_to(point)
			a._attack_move = action == "attack_move"
		"attack": a.pursue(victim)
		"potion","mana":
			if not a.use_potion(0 if action == "potion" else 1): return false
			h.potions_used += 1
		_:
			var slot := 0 if action == "cast" else int(action.get_slice("_",1))
			if loot.is_transfer(action):
				loot.start_transfer(a,action,point,victim)
			elif action.begins_with("item_"):
				if not a.order_item(slot,point,victim): return false
				a.end_delivery(true)
				_expire_companions()
				# Instant item kills can level the team outside a physics tick.
				growth.deal(party)
			else:
				if not a.cast_at(slot,point,victim): return false
				a.end_delivery(true)
	a.project_order()
	_record(h,action,point,victim)
	if h.id == hero.id: _project_selection()
	return true


func swap_gear(h: Dictionary, source: int, dest: int) -> bool:
	if blocked() or h.hp<=0 or h.get("temporary",false): return false
	if source<0 or source>=6 or h.build.gear[source]<0: return false
	if not h.build.swap_slots(source,dest): return false
	actors[h.party_index].refresh_equipment()
	loot.received.emit({"owner":h.party_index,"item":h.build.gear[dest],"slot":dest,"replaced":false})
	return true


func nearest_chest() -> Dictionary:
	return loot.nearest(self,-1,false)


func open_chest(id: int) -> Dictionary:
	if hero.get("temporary",false): return {}
	return loot.open(self,current(),id)
