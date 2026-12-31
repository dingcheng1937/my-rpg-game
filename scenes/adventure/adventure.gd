extends RefCounted

const Core = preload("res://combat/core.gd")
## State owned by one run. Resolve after the combat tick, once all hits and removals
## have finished. A single area spell can kill a captain and clear the camp.
var title: String
var sites: Dictionary
var paths: Array[PackedVector2Array]
var objectives: Array[Dictionary]
var required: int
var spawn: Vector2
var shop_pos: Vector2
var boss_pos: Vector2
var boss_name: String
var completed := 0
var unlocked := false
var boss_id := -1
var camps := {}


func _init(map) -> void:
	title = map.title
	sites = map.sites
	paths = map.paths
	objectives = map.goals.duplicate(true)
	required = map.required
	spawn = map.landmarks.spawn.pos
	shop_pos = map.landmarks.shop.pos
	boss_pos = map.landmarks.boss.pos
	boss_name = map.landmarks.boss.title if map.landmarks.boss.title else "守关首领"


func _matches(goal: Dictionary, b) -> bool:
	match goal.event:
		"captain_defeated": return camps[goal.site].captain_id < 0
		"camp_cleared": return camps[goal.site].members.is_empty()
		"shop_discovered": return b.exploration.shop_found
		"area_entered": return b.hero.pos.distance_to(goal.pos) <= goal.radius
	return false


func _complete(i: int, b) -> void:
	var goal := objectives[i]
	goal.done = true
	completed += 1
	b.loadout.gold += goal.gold
	if goal.gold > 0: b.cue.emit("gold",b.hero.pos,b.hero.pos,goal.gold)
	var h: Dictionary = b.hero
	if goal.restore > 0:
		Core.restore(h, h.max_hp * goal.restore / 100.0)
		Core.restore(h, h.max_mp * goal.restore / 100.0, true)
	if goal.chest:
		b.chests.append({"id":2000000+i,"pos":goal.pos,"tier":1,"level":b.loadout.level,"squad_id":-1,"boss":false})
	b.notice.emit("目标完成  ·  %s%s" % [goal.title,"  ·  获得额外宝箱" if goal.chest else ""])


func evaluate(b) -> void:
	for i in objectives.size():
		if not objectives[i].done and _matches(objectives[i],b): _complete(i,b)
	if not unlocked and completed >= required:
		unlocked = true
		b.spawn_guardian()
		b.notice.emit("封印已解开  ·  前往小地图红色标记，挑战%s" % boss_name)
		b.cue.emit("upgrade",b.hero.pos,b.hero.pos,0)
