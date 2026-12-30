extends "res://scenes/hunt/spellcraft.gd"
## Hunt's travelling wave stores its owner at launch. All playable mages
## target the same enemy roster, including those whose unit ID isn't zero.
func _targets(b, _caster: Dictionary) -> Array:
	return b.enemies

func _impact(b, h: Dictionary, v: Dictionary, damage: float, _label: String, pure := false, _stun := 0.0, _dying := false) -> void:
	b.strike(h,v,damage,"pure" if pure else "magic")
