extends "res://scenes/hunt/spellcraft.gd"
## Enemy spells stay with the action context of the hero targeted at cast
## start. Area hits resolve against each body, even after switching control.
var _fade_until := 0.0
const Rogue = preload("res://scenes/rpg/survival/rogue_book.gd")


func release(b, h: Dictionary, action: int, target: Dictionary) -> void:
	if action<Rogue.CALL:
		super(b,h,action,target)
		return
	h.released_at = b.clock
	h.released_action = action
	h.fired += 1
	b.team().rogue_magic.release(b,action,target)


func _targets(b, caster: Dictionary) -> Array:
	return b.enemies if caster.id<=0 else b.team().command_units()


func _impact(b, h: Dictionary, v: Dictionary, damage: float, label: String, pure := false, stun := 0.0, dying := false) -> void:
	if h.id<=0:
		super(b,h,v,damage,label,pure,stun,dying)
		return
	if v.hp<=0 or v.get("item_cyclone",false) or v.get("item_invulnerable",false): return
	if not pure and v.immune>0: return
	if v.get("temporary",false):
		if stun>0: Core.extend_status(v,"stun",stun)
		b.team().Companions.wound(b.team(),v,damage,h)
		return
	var victim = b.team().actors[v.party_index]
	if stun>0:
		victim.stop()
		Core.extend_status(v,"stun",stun)
	victim.hostile_hit(h,damage,label,pure)


# Auras overlap in the squad. Evaluate the strongest in range once, never
# let the last member to take an action overwrite a stronger teammate's aura.
func update_team(world) -> void:
	var sources: Array[Dictionary] = []
	var threats: Array[Dictionary] = []
	for a in world.actors:
		var h: Dictionary = a.hero
		if h.hp>0 and h.build.skill_rank(B.AURA)>0: sources.append(h)
	if world.boss_count>0:
		for g in world.squads:
			if not g.boss or g.captain_id<0: continue
			var u: Dictionary = world.enemy(g.captain_id)
			if u.has("build") and u.hp>0 and u.build.skill_rank(B.AURA)>0: threats.append(u)
	if not sources.is_empty() or world.clock<_fade_until:
		for u: Dictionary in world.enemies:
			if u.hp>0: _reduce_armor(u,_nearby_rank(u,sources),world.clock)
		if not sources.is_empty(): _fade_until = world.clock+maxf(OPEN.aura_hero,OPEN.aura_unit)+0.1
	for a in world.actors:
		var h: Dictionary = a.hero
		_reduce_armor(h,_nearby_rank(h,threats),world.clock)
		var slow: bool = h.get("weak_until",0.0)>world.clock
		if slow!=h.build.weakened:
			h.build.weakened = slow
			h.build._rebuild()


func _nearby_rank(target: Dictionary, sources: Array[Dictionary]) -> int:
	var loss := 0
	for h in sources:
		if target.pos.distance_squared_to(h.pos)<=S.AURA_RANGE*S.AURA_RANGE:
			loss = maxi(loss,S.AURA_REDUCTION[h.build.skill_rank(B.AURA)-1])
	return loss
