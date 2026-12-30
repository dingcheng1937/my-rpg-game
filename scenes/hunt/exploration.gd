extends RefCounted
## Only the current run owns the chart, landmarks, and encounter deadlines.
## Exact distances gate combat and picking. The raster is for display only.
const Groups = preload("res://scenes/hunt/squads.gd")
const SIGHT := 480.0
const WARD_SIGHT := 380.0
const SHOP_RANGE := 110.0
const CHALLENGE_SECONDS := 32.0
const CHALLENGE_GOLD := 320
const REGION_NAMES := ["暮杉林", "烬林腹地", "东境遗迹"]
const CELL := 15.0
const UNSEEN := Color("0c2029")
const EXPLORED := Color("0b1e3299")
var shop := Vector2.INF
var shop_found := false
var near_shop := false
var events: Array[Dictionary] = []
var _memory: Image
var _mask: Image
var _fog: ImageTexture
var _last_pos := Vector2.INF
var _observers: Array[Vector2] = []
var _dirty := true


# Only authored Adventure maps place a merchant.
func place_at(location: Vector2, unseen := UNSEEN) -> void:
	shop = location
	init_fog(unseen)


func init_fog(unseen := UNSEEN) -> void:
	var size := Vector2i(Groups.WORLD_SIZE/CELL)
	_memory = Image.create_empty(size.x,size.y,false,Image.FORMAT_RGBA8)
	_memory.fill(unseen)


func populate(b) -> void:
	# Use the nearest random camp to each quadrant's centre. This gives the
	# event real guards, leash behaviour and loot without spawning a second pack.
	for corner in [Vector2(0.27,0.27),Vector2(0.72,0.24),Vector2(0.74,0.75),Vector2(0.24,0.72)]:
		var centre: Vector2 = corner * Groups.WORLD_SIZE
		var nearest := INF
		var chosen := {}
		for squad in b.squads:
			if squad.id <= Groups.OPENING.size() or squad.has("event"): continue
			var d: float = squad.home.distance_squared_to(centre)
			if d < nearest:
				nearest = d
				chosen = squad
		if chosen.is_empty(): continue
		var timed := events.size() % 2 == 1
		var event := {"pos":chosen.home, "squad_id":chosen.id, "timed":timed,
			"title":"限时挑战" if timed else "守卫宝藏", "found":false,
			"until":0.0, "state":"waiting"}
		chosen.event = event
		events.append(event)
	update(b)


func region_at(p: Vector2) -> String:
	return REGION_NAMES[clampi(floori(3.0*p.x/Groups.WORLD_SIZE.x),0,2)]


func visible_at(b, p: Vector2) -> bool:
	if b.hero.pos.distance_squared_to(p) <= SIGHT*SIGHT: return true
	for ward in b.supplies.wards:
		# Sentries detect camouflage but do not grant distant vision.
		if ward.item == 200 and ward.pos.distance_squared_to(p) <= WARD_SIGHT*WARD_SIGHT:
			return true
	return false


func update(b) -> void:
	var p: Vector2 = b.hero.pos
	if b.loadout.uses_secret_shop:
		near_shop = p.distance_squared_to(shop) <= SHOP_RANGE*SHOP_RANGE
		b.loadout.near_shop = near_shop
		if not shop_found and visible_at(b,shop):
			shop_found = true
			b.notice.emit("发现神秘商店  ·  已标在地图上")
	for ev in events:
		if ev.state == "done" or ev.state == "failed": continue
		if not ev.found and visible_at(b,ev.pos): ev.found = true
		if not ev.timed: continue
		if ev.state == "waiting" and p.distance_squared_to(ev.pos) <= 200.0*200.0:
			begin(b,ev)
		if ev.state == "active" and b.clock > ev.until:
			ev.state = "failed"
			b.notice.emit("挑战超时  ·  营地仍可正常清剿")
	# Only stamp new terrain after walking a fraction of a cell or placing a ward.
	if _last_pos.distance_squared_to(p) >= 36.0:
		_last_pos = p
		_reveal(p,SIGHT)
	var observers: Array[Vector2] = []
	for ward in b.supplies.wards:
		if ward.item != 200: continue
		observers.append(ward.pos)
		if ward.pos not in _observers: _reveal(ward.pos,WARD_SIGHT)
	if _observers != observers:
		_observers = observers
		_dirty = true


func challenge_text(ev: Dictionary, now: float) -> String:
	var seconds := ceili(maxf(0.0,ev.until-now)) if ev.state == "active" else int(CHALLENGE_SECONDS)
	var label := "剩余" if ev.state == "active" else "限时"
	return "%s %d 秒清队  ·  +%d 金" % [label,seconds,CHALLENGE_GOLD]


func active_challenges() -> int:
	var count := 0
	for ev in events:
		if ev.state == "active": count += 1
	return count


func begin(b, ev: Dictionary) -> void:
	if not ev.timed or ev.state != "waiting": return
	ev.state = "active"
	ev.found = true
	ev.until = b.clock + CHALLENGE_SECONDS
	b.notice.emit("限时挑战  ·  %d 秒内清剿整队，额外获得 %d 金" % [CHALLENGE_SECONDS,CHALLENGE_GOLD])


func cleared(b, squad: Dictionary) -> void:
	var ev: Dictionary = squad.event
	if ev.state == "failed" or ev.state == "done": return
	if ev.timed:
		if ev.state != "active" or b.clock > ev.until:
			ev.state = "failed"
			b.notice.emit("挑战超时")
			return
		b.loadout.gold += CHALLENGE_GOLD
		b.cue.emit("gold",b.hero.pos,b.hero.pos,CHALLENGE_GOLD)
		b.notice.emit("挑战完成  ·  获得 %d 金" % CHALLENGE_GOLD)
	else:
		b.chests.append({"id":1000000+squad.id, "pos":ev.pos+Vector2(0,72),
			"tier":2, "level":squad.level, "boss":false, "squad_id":squad.id})
		b.notice.emit("守卫已清除  ·  营地出现额外宝箱")
	ev.state = "done"


func _reveal(p: Vector2, radius: float) -> void:
	_disk(_memory,p,radius,EXPLORED)
	_dirty = true


func _disk(image: Image, p: Vector2, radius: float, tint: Color) -> void:
	var centre := p/CELL
	var r := radius/CELL
	for y in range(ceili(centre.y-r-0.5),floori(centre.y+r-0.5)+1):
		var dy := y+0.5-centre.y
		var w := sqrt(maxf(0.0,r*r-dy*dy))
		var left := ceili(centre.x-w-0.5)
		var right := floori(centre.x+w-0.5)
		if right >= left: image.fill_rect(Rect2i(left,y,right-left+1,1),tint)


func fog() -> ImageTexture:
	# The field and minimap share one texture. Rebuild only on a visual change,
	# never inside the simulation or during headless combat tests.
	if not _dirty: return _fog
	if not _mask: _mask = Image.create_empty(_memory.get_width(),_memory.get_height(),false,Image.FORMAT_RGBA8)
	_mask.copy_from(_memory)
	for i in range(7,-1,-1):
		var tint := Color(EXPLORED,i*0.07)
		_disk(_mask,_last_pos,SIGHT-70+i*10,tint)
		for centre in _observers: _disk(_mask,centre,WARD_SIGHT-70+i*10,tint)
	if _fog: _fog.update(_mask)
	else: _fog = ImageTexture.create_from_image(_mask)
	_dirty = false
	return _fog
