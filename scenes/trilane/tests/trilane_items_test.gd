extends SceneTree
const B = preload("res://scenes/trilane/battle.gd")
const V = B.Valley
var checks := 0
var failures := 0


func _check(ok: bool, label: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	push_error(label)


func _initialize() -> void:
	await process_frame
	_supplies()
	_overlap()
	_return()
	print("Trilane items: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _supplies() -> void:
	var b := B.new(683)
	var original := B.new(683)
	var a := b.actors[0]
	var west := V.center(Vector2i(267,242))
	var inside := V.center(Vector2i(270,242))
	var beside := V.center(Vector2i(270,244))
	_check(b.valley.trees.size()==3676 and b.valley.grid==original.valley.grid,"shared pristine forest")
	_check(a.loadout.claim(193,0) and a.loadout.claim(196,1),"equip both tree items")
	_check(not b.command_for(a.hero,"item_0") and a.loadout.item_cd(0)==0,"cannot fell from campfire")
	a.hero.pos = beside
	_check(b.is_blocked(beside,inside) and a.is_blocked(inside,west),"trunk blocks both contexts")
	_check(b.camps._travel(west,beside)>west.distance_to(beside),"measure detour around trunk")
	_check(b.command_for(a.hero,"item_0"),"use quelling blade")
	_check(b.valley.felled==PackedVector2Array([Vector2(270,242)*V.CELL]) and b.valley.trees.size()==3675,"remove nearest canopy")
	_check(not b.is_blocked(beside,inside) and not a.is_blocked(inside,west),"open the cut-through")
	_check(is_equal_approx(b.camps._travel(west,beside),west.distance_to(beside)),"drop cached detour after cutting")
	_check(not b.valley.grid.is_point_solid(V.cell(inside)) and not b.valley.path(west,inside).is_empty(),"open search grid")
	_check(original.is_blocked(beside,inside) and original.valley.trees.size()==3676,"second run unaffected")
	_check(a.obstacles.is_empty() and not b.command_for(a.hero,"item_0"),"cooldown and obstacle list restored")
	_check(b.command_for(a.hero,"move",inside),"order through former trunk")
	for tick in 60:
		a.act(b.DT)
		if a.hero.pos.distance_to(inside)<3: break
	_check(a.hero.pos.distance_to(inside)<3,"walk into the opening")
	_check(b.command_for(a.hero,"item_1") and a.loadout.charges(1)==3 and 196 in a.supplies.recovery,"tango starts healing")
	_check(b.valley.trees.size()==3674 and b.valley.felled[0]!=b.valley.felled[1],"tango consumes another tree")
	b.defeated_hunts = 1
	b.camps.refresh_map(b)
	_check(b.valley.trees.size()==3674 and not b.is_blocked(beside,inside),"camp rotation preserves forest")
	var fresh := B.new(683)
	_check(fresh.valley.trees.size()==3676 and fresh.is_blocked(beside,inside),"new run restores forest")


func _overlap() -> void:
	var b := B.new(3558)
	var a := b.actors[0]
	var shared := Vector2i(309,263)
	_check(a.loadout.claim(196,0),"equip tango")
	a.hero.pos = V.center(Vector2i(307,264))
	_check(b.command_for(a.hero,"item_0"),"fell overlapping tree")
	_check(b.valley.felled[0]==Vector2(308,262)*V.CELL,"expected overlapping tree")
	_check(b.valley.space(shared)==0 and b.valley.space(Vector2i(308,262))>0,"second tree retains shared cells")
	_check(a.loadout.claim(193,1),"equip blade")
	a.hero.pos = V.center(Vector2i(335,295))
	_check(b.command_for(a.hero,"item_1"),"fell by cliff")
	_check(b.valley.felled[-1]==Vector2(335,293)*V.CELL,"tree on permanent terrain")
	var permanent := 0
	for y in range(291,295):
		for x in range(333,337):
			var i := y*V.SIDE+x
			if b.valley.cover[i]==0 and b.valley.clearance[i]==0: permanent += 1
	_check(permanent>0,"cliff remains impassable")


func _return() -> void:
	var b := B.new(683)
	var a := b.actors[1]
	_check(a.spawn_point==V.HOME and a.loadout.claim(195,0) and a.loadout.claim(199,1),"equip TP and bottle")
	a.hero.pos = V.center(Vector2i(231,271))
	a.hero.hp -= 150.0
	b.clock = 20.0
	a.clock = b.clock
	_check(b.command_for(a.hero,"item_1") and a.loadout.charges(1)==2,"bottle used away from home")
	_check(b.command_for(a.hero,"item_0") and a.supplies.channel>0,"begin TP")
	for i in 200:
		a.clock += b.DT
		a.advance_status(b.DT)
	_check(a.hero.pos==b.spawn_point and a.supplies.channel==0,"scroll returns to current campfire")
	_check(a.loadout.charges(1)==3,"bottle refills there")
