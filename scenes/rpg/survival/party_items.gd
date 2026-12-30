extends "res://scenes/hunt/item_effects.gd"
## Personal buffs and charges stay on the owner. Area support checks each
## living ally at release, independently of the currently selected portrait.
const AID_RADIUS := 260.0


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
