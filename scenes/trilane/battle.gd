extends "res://scenes/rpg/survival/battle.gd"
const Valley = preload("res://scenes/trilane/valley.gd")
const ValleyCamps = preload("res://scenes/trilane/camps.gd")
var valley := Valley.new()


class ValleyVision extends PartyVision:
	const PIXELS := 320

	func init_fog(unseen := UNSEEN) -> void:
		_memory = Image.create_empty(PIXELS,PIXELS,false,Image.FORMAT_RGBA8)
		_memory.fill(unseen)

	func _disk(image: Image, p: Vector2, radius: float, tint: Color) -> void:
		var factor := PIXELS * CELL / Valley.SIZE.x
		super(image,p*factor,radius*factor,tint)


class ValleyMember extends Member:
	var valley: Valley

	func _init(world, h: Dictionary, seed_value: int) -> void:
		valley = world.valley
		super(world,h,seed_value)
		spawn_point = world.spawn_point

	func use_item(slot: int, point := Vector2.INF, id := -1) -> bool:
		# Supply actions search the standing trees. Normal movement uses the
		# grid instead of scanning thousands of circular obstacles each tick.
		if slot<0 or slot>=loadout.gear.size() or loadout.gear[slot] not in [193,196]:
			return super(slot,point,id)
		var saved := obstacles
		obstacles = valley.trees
		var used := super(slot,point,id)
		obstacles = saved
		return used

	# Hero actions and the original 6.83d pursuer both move through the
	# individual Hunt context. Preserve its turning, buffs and root checks.
	func _outside(point: Vector2, _previous: Vector2) -> Vector2:
		return valley.landing(point)

	func is_blocked(a: Vector2, b: Vector2) -> bool:
		return not valley.clear(a,b)

	func _walk(u: Dictionary, goal: Vector2, speed: float, dt: float) -> void:
		super(u,valley.waypoint(u,goal),speed,dt)


func _init(seed_value := -1, opening_seal := false, size := 3, roles := ROGUE) -> void:
	camps = ValleyCamps.new()
	super(seed_value,opening_seal,size,roles)


func _setup_world() -> void:
	world_extent = Valley.SIZE
	spawn_point = Valley.HOME
	super()


func _new_vision() -> PartyVision:
	return ValleyVision.new()


func _new_member(h: Dictionary, seed_value: int) -> Member:
	return ValleyMember.new(self,h,seed_value)


func member_cue(kind: String, pos: Vector2, to: Vector2, value: float, h: Dictionary) -> void:
	if kind == "fell": valley.fell(pos)
	super(kind,pos,to,value,h)


func _location(boss: bool, old: Vector2) -> Vector2:
	return (camps as ValleyCamps).pick(self,boss,old)


func _outside(point: Vector2, _previous: Vector2) -> Vector2:
	return valley.landing(point)


func is_blocked(a: Vector2, b: Vector2) -> bool:
	return not valley.clear(a,b)


func _walk(u: Dictionary, goal: Vector2, speed: float, dt: float) -> void:
	super(u,valley.waypoint(u,goal),speed,dt)
