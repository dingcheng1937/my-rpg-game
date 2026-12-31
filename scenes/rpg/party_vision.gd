extends "res://scenes/hunt/exploration.gd"

var eyes: Dictionary = {}

func update(b) -> void:
	var next := {}
	for h in b.command_units():
		if h.hp <= 0: continue
		var old: Vector2 = eyes.get(h.id, Vector2.INF)
		if old.distance_squared_to(h.pos) < 36.0:
			next[h.id] = old
		else:
			next[h.id] = h.pos
			_reveal(h.pos,SIGHT)
	if next.size() != eyes.size(): _dirty = true
	eyes = next
	var observers: Array[Vector2] = []
	for ward in b.supplies.wards:
		if ward.item != 200: continue
		observers.append(ward.pos)
		if ward.pos not in _observers: _reveal(ward.pos,WARD_SIGHT)
	if _observers != observers:
		_observers = observers
		_dirty = true

func fog() -> ImageTexture:
	if not _dirty: return _fog
	if not _mask: _mask = _memory.duplicate()
	_mask.copy_from(_memory)
	for i in range(7,-1,-1):
		for p in eyes.values():
			_disk(_mask,p,SIGHT-70+i*10,Color(EXPLORED,i*0.07))
		for p in _observers:
			_disk(_mask,p,WARD_SIGHT-70+i*10,Color(EXPLORED,i*0.07))
	if _fog: _fog.update(_mask)
	else: _fog = ImageTexture.create_from_image(_mask)
	_dirty = false
	return _fog
