extends "res://scenes/rpg/survival/field.gd"
const Valley = preload("res://scenes/trilane/valley.gd")
const Ground = preload("res://Sprites/Trilane/Valley.png")


class ValleyFloor extends SurvivalFloor:
	var valley: Valley

	func generate(world: Vector2, obstacles: Array) -> void:
		if not valley: super(world,obstacles)
		queue_redraw()

	func _draw() -> void:
		if valley:
			draw_texture_rect(Ground,Rect2(Vector2.ZERO,Valley.SIZE),false)
			for tree in valley.trees:
				_draw_tree(tree.pos,tree.art)
		else:
			super()

	func _draw_tree(p: Vector2, art: Vector4) -> void:
		var style := int(art.z)
		var light := 0.82 + (int(art.x*93+art.y*17)%13)/50.0
		var color := Color(0.76*light,0.93*light,1.08*light)
		if style == 2: color = Color(0.86*light,0.72*light,1.39*light)
		if style == 3: color = Color(1.13,0.96,1.15)
		var column := [0,1,1,2][style] as int
		var w := art.w * Valley.CELL / 6.0
		var base := (3.0 if style==3 else 4.0) * Valley.CELL / 6.0
		var dest := Rect2(p + Vector2(-w*0.5,base-w),Vector2.ONE*w)
		draw_texture_rect_region(NATURE,dest,Rect2(32*column,0,32,32),color)


func _make_terrain() -> Terrain:
	return ValleyFloor.new()


func bind(battle) -> void:
	# F8 keeps the old mixed and woodland rosters on their own terrain.
	(_grove as ValleyFloor).valley = battle.valley if battle.rogue else null
	super(battle)
