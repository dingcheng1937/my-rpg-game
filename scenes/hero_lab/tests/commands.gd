extends RefCounted
## Establish prerequisites through the same orders as the player. A missing
## release after this setup is a test failure even if the order was accepted.
static func prepare(field,side,skill:Dictionary) -> Vector2:
	var opponent: bool = side!=field
	if opponent and field.dummy.ready>field.clock: field.advance(60)
	match skill.id:
		"A21Y":
			for i in 3:
				if opponent: field.cast_target(2)
				else: field.cast(2)
		"A2E3": return side.state.trees[1]
		"A2QI":
			if opponent: field.cast_target(4)
			else: field.cast(4)
			field.advance(20)
		"A27H":
			if opponent: field.cast(0)
			else: field.cast_target(0)
			field.advance(55)
	return Vector2.INF
