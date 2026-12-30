extends RefCounted
## A read-only map definition. Each battle makes its own objective records.
const Site = preload("res://scenes/adventure/site.gd")
const Objective = preload("res://scenes/adventure/objective.gd")
const Map = preload("res://scenes/adventure/map.gd")
const Groups = preload("res://scenes/hunt/squads.gd")
const TARGET_KIND := {"captain_defeated":"camp", "camp_cleared":"camp", "shop_discovered":"shop", "area_entered":"ruin"}
const UNIQUE := ["spawn", "shop", "boss"]
var title := ""
var required := 0
var sites := {}
var paths: Array[PackedVector2Array] = []
var goals: Array[Dictionary] = []
var obstacles: Array[Dictionary] = []
var landmarks := {}


func read_scene(scene: PackedScene) -> PackedStringArray:
	if not scene or not scene.can_instantiate(): return PackedStringArray(["缺少地图场景"])
	var root := scene.instantiate()
	var problems := read(root)
	root.free()
	return problems


func read(root: Node) -> PackedStringArray:
	var errors := PackedStringArray()
	if not root is Map: return PackedStringArray(["地图根节点需挂载 adventure/map.gd"])
	sites = {}
	paths = []
	goals = []
	obstacles = []
	landmarks = {}
	title = root.title.strip_edges()
	required = root.required
	if title.is_empty(): errors.append("地图缺少名称")
	var camps := 0
	for node in root.get_children():
		if not node is Site: continue
		var id := str(node.name)
		var kind: String = node.kind
		var site := {"id":id, "kind":kind, "pos":node.position, "title":node.title,
			"radius":node.radius, "level":node.level, "lineup":node.lineup}
		sites[id] = site
		if not Site.COLORS.has(kind): errors.append("%s 不是支持的地点类型" % id)
		var margin := 110.0
		if kind in ["rock","tree"]:
			obstacles.append({"pos":node.position,"radius":node.radius,"kind":kind})
			margin += node.radius
		if not Rect2(Vector2.ZERO,Groups.WORLD_SIZE).grow(-margin).has_point(node.position):
			errors.append("%s 超出地图安全边界" % id)
		if kind in UNIQUE:
			if landmarks.has(kind): errors.append("重复的 %s 地点" % kind)
			landmarks[kind] = site
		if kind == "camp": camps += 1
		if kind in ["camp","boss"]:
			var valid: bool = node.lineup.length() > 0 and node.lineup.length() <= 8
			for i in node.lineup.length():
				var role: String = node.lineup[i]
				if (role == "B") != (kind == "boss" and i == 0) or not Groups.Encounters.ROLE.has(role):
					valid = false
			if not valid: errors.append("%s 阵容无效，首领须以 B 开头，其他成员可用 G/S/C/H" % id)
		for endpoint in node.roads:
			var other := root.get_node_or_null(NodePath(endpoint))
			if not other is Site or other.get_parent() != root or other == node:
				errors.append("%s 道路终点无效：%s" % [id,endpoint])
			else:
				paths.append(PackedVector2Array([node.position,other.position]))
	for kind in UNIQUE:
		if not landmarks.has(kind): errors.append("缺少 %s 地点" % kind)
	if camps == 0: errors.append("至少放置一处营地")
	for site in sites.values():
		if site.kind in ["rock","tree"]: continue
		for obstacle in obstacles:
			var clearance := 110.0 if site.kind in ["camp","boss"] else 30.0
			if site.pos.distance_to(obstacle.pos) < obstacle.radius + clearance:
				errors.append("%s 距障碍物过近" % site.id)
	var ids := {}
	var triggers := {}
	for node in root.get_children():
		if not node is Objective: continue
		var id: String = node.objective_id.strip_edges()
		if id.is_empty() or ids.has(id): errors.append("%s 目标编号为空或重复：%s" % [node.name,id])
		ids[id] = true
		if node.title.strip_edges().is_empty(): errors.append("%s 目标缺少名称" % id)
		var target := node.get_node_or_null(node.target)
		if not target is Site or target.get_parent() != root or target.kind != TARGET_KIND.get(node.event,""):
			errors.append("%s 目标地点不存在或不匹配事件 %s" % [id,node.event])
			continue
		var key := "%s/%s" % [target.name,node.event]
		if triggers.has(key): errors.append("%s 与 %s 重复监听同一地点事件" % [id,triggers[key]])
		triggers[key] = id
		goals.append({"id":id,"title":node.title,"event":node.event,"site":str(target.name),
			"pos":target.position,"radius":target.radius,"gold":node.gold,"restore":node.restore_percent,
			"chest":node.bonus_chest,"done":false})
	if goals.size() > 6: errors.append("当前任务栏最多显示六项目标")
	if required < 1 or required > goals.size(): errors.append("解锁数量必须介于 1 和有效目标总数之间")
	return errors
