extends RefCounted
## Secondary spell sets share the combatants, visuals and clock. Only one side
## resolves events at a time. A borrowed spell has its own timers and rank.
static func create(field, opposing:bool, slot:=-1):
	var side = field.get_script().new("")
	side.owner_field = weakref(field)
	side.reversed = opposing
	side.code = field.target_code
	side.target_code = field.code
	side.level = field.dummy.level
	side.ranks = side.Book.ranks(side.code,side.level)
	side.hero = field.dummy if opposing else field.hero
	side.dummy = field.hero if opposing else field.dummy
	side.units = field.units
	side.distance = field.distance
	side.clock = field.clock
	side.ticks = field.ticks
	side.random.seed = 683
	side.visuals = field.visuals
	side.history = field.history
	side.night = field.night
	if not opposing:
		side.scepter = field.scepter
		side.ranks.fill(0)
		side.ranks[slot] = field.opponent.ranks[slot]
		side.state.slot = slot
	flip(side)
	side.Kits.start(side)
	side.refresh_commands()
	flip(side)
	return side


static func flip(side) -> void:
	if not side.reversed: return
	for u in side.units: u.team = 1-u.team


static func tick(field,side) -> void:
	if not side: return
	flip(side)
	side.ticks = field.ticks
	side.clock = field.clock
	side.run_events()
	var h: Dictionary = side.hero
	if not side.action.is_empty():
		if not side.alive(h) or side.disabled(h) or side.has(h,"沉默"):
			side.stop()
		else:
			side.step_order()
	if side.ticks%6==0: side.Kits.pulse(side)
	flip(side)


static func issue(field,side,index:int,point:Vector2) -> bool:
	if field.paused: return field.fail("训练已暂停")
	flip(side)
	var ok: bool = side.cast(index,point)
	flip(side)
	if not ok: return field.fail(side.message)
	field.message = ("靶子 · " if side.reversed else "窃取 · ")+side.message
	return true


static func announce(side,o:Dictionary) -> void:
	var field = side.owner_field.get_ref()
	if not field: return
	if not side.reversed:
		field.state.last = side.state.last
		return
	flip(side)
	field.state.foe_last = {"id":o.id,"label":o.name,"skill":o.skill.duplicate(),"slot":o.slot,
		"rank":o.rank,"target":o.victim,"actor":side.hero,"at":field.clock}
	if field.behavior:
		field.behavior.enemy_spell(field,side.hero,o.skill.cost)
	flip(side)


static func incoming(field,v:Dictionary,value:float,source:Dictionary,kind:int) -> float:
	var side = field.opponent
	if side and v==side.hero:
		flip(side)
		value = side.Kits.before_hit(side,v,value,source,kind)
		flip(side)
	return value


static func on_hit(field,v:Dictionary,value:float,source:Dictionary,kind:int,label:String) -> void:
	var side = field.opponent
	if not side: return
	flip(side)
	side.Kits.on_hit(side,v,value,source,kind,label)
	if not side.alive(v): side.Kits.death(side,v,source)
	flip(side)
