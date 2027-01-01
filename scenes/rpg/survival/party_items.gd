extends "res://scenes/hunt/item_effects.gd"
## Personal buffs and charges stay on the owner. Area support checks each
## living ally at release, independently of the currently selected portrait.
const AID_RADIUS := 260.0
const Rogue = preload("res://scenes/rpg/survival/rogue_book.gd")
const Allies = preload("res://scenes/rpg/survival/rogue_allies.gd")


func on_hurt(b, source: Dictionary, amount: float, spell: bool, normal := false) -> float:
	var dealt := super(b,source,amount,spell,normal)
	if Allies.active(b.hero,Rogue.GRAVE,b.clock): return minf(dealt,maxf(0,b.hero.hp-1.0))
	return dealt


func modify_hit(b, u: Dictionary, amount: float, damage_type: String) -> float:
	# Let Hunt combine reductions with its item modifiers before mitigation.
	if damage_type!="physical" or u.get("gush_until",0.0)<=b.clock:
		return super(b,u,amount,damage_type)
	var loss: int = u.get("aura_loss",0)
	u.aura_loss = loss+u.gush_armor
	var result := super(b,u,amount,damage_type)
	u.aura_loss = loss
	return result


func pending_damage() -> bool:
	for u in _affected.values():
		if u.hp<=0: continue
		for key in ["poison","urn","cyclone","orchid"]:
			if key in u.afflictions: return true
	return false


func _summon(b, kind: String, power: float, duration: float) -> void:
	summons.append(b.team().add_companion(b,kind,power,duration))


func _retire(kinds: Array) -> void:
	for s in summons:
		if s.kind in kinds: s.hp = 0
	super(kinds)


func _tick_summons(_b, _dt: float) -> void:
	# All companions step together in the world after the heroes. The
	# single-hero follow/teleport behaviour must not overwrite their orders.
	pass


func _cast_self(b, slot: int, piece: Dictionary, point: Vector2) -> void:
	super(b,slot,piece,point)
	if piece.item not in [78,83,107,158,171,179]: return
	for ally in b.team().actors:
		if ally == b or ally.hero.hp <= 0: continue
		if ally.hero.pos.distance_to(b.hero.pos)>AID_RADIUS: continue
		var fx = ally.item_effects
		match piece.item:
			78: ally.spells._mana(ally,135)
			83,107:
				if piece.item == 107: fx._heal(ally,250)
				fx._buffs[piece.item] = b.clock+25.0
			158: fx._buffs[158] = b.clock+10.0
			171:
				fx._buffs[171] = b.clock+12.0
				fx._barrier = 400.0
			179:
				ally.loadout.drum_buff = 6.0
				ally.loadout._rebuild()
		fx._refresh(ally)
		ally.sync_stats()
