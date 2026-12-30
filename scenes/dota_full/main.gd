extends Node2D
## Playable entry point for the complete Dota 1 (6.83d) replica.
## Hero pick -> 5v5 three-lane match with 112 heroes, 448 skills, 192 items.

const Sim = preload("res://scenes/dota_full/sim.gd")
const Render = preload("res://scenes/dota_full/render.gd")
const Hud = preload("res://scenes/dota_full/hud.gd")
const Catalog = preload("res://scenes/dota_full/catalog.gd")
const SkillEngine = preload("res://scenes/dota_full/skill_engine.gd")

var sim = null
var world: Node2D
var camera: Camera2D
var hud: Control
var phase := "pick"
var pending_cast := -1
var speed_mul := 1.0
var _acc := 0.0
var _fog_acc := 0.0
var seed := 683
var sel := {
	"hero": "Nfir", "filter": "全部", "page": 0, "filtered": [],
}


func _ready() -> void:
	world = Render.new()
	add_child(world)
	camera = Camera2D.new()
	camera.position = Vector2(512, 512)
	add_child(camera)
	var ui_layer := CanvasLayer.new()
	ui_layer.layer = 1
	add_child(ui_layer)
	hud = Hud.new()
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(hud)
	hud.set_anchors_preset(Control.PRESET_TOP_LEFT)
	hud.offset_left = 0.0
	hud.offset_top = 0.0
	hud.offset_right = 1280.0
	hud.offset_bottom = 720.0
	hud.sim = null
	hud.phase = "pick"
	hud.sel = sel
	hud.ui = {}
	_refresh_pick()
	# Start a background preview simulation so the pick screen has a live map
	_start_match(sel.hero, false)


func _refresh_pick() -> void:
	var all: Array = Catalog.hero_list()
	var f := str(sel.filter)
	var out: Array = []
	for h in all:
		if f == "近卫" and not str(h.tavern).contains("近卫"): continue
		if f == "天灾" and not str(h.tavern).contains("天灾"): continue
		if f in ["力量", "敏捷", "智力"] and Hud._main_attr(h) != f: continue
		out.append(h)
	sel.filtered = out
	sel.page = clampi(int(sel.page), 0, maxi(0, (out.size() - 1) / 48))
	hud.sel = sel


func _start_match(hero_id: String, enter_play := true) -> void:
	sim = Sim.new()
	sim.setup(hero_id, [], [], seed)
	world.bind(sim)
	hud.sim = sim
	hud.ui = {"shop": false, "scores": false, "help": false, "paused": false, "shop_cat": 0}
	pending_cast = -1
	_acc = 0.0
	_update_fog()
	if enter_play:
		phase = "play"
		hud.phase = "play"
		_center_camera()


func _center_camera() -> void:
	if sim != null and not sim.player_hero.is_empty():
		camera.position = sim.player_hero.pos


func _process(delta: float) -> void:
	if sim == null: return
	if phase == "play" and not bool(hud.ui.get("paused", false)):
		_acc += delta * speed_mul
		var steps := 0
		while _acc >= 1.0 / 30.0 and steps < 8:
			sim.step(1.0 / 30.0)
			_acc -= 1.0 / 30.0
			steps += 1
			if sim.winner != "":
				phase = "over"
				hud.phase = "over"
				break
		_fog_acc += delta
		if _fog_acc > 0.2:
			_fog_acc = 0.0
			_update_fog()
		if not sim.player_hero.is_empty() and bool(sim.player_hero.alive):
			camera.position = camera.position.lerp(sim.player_hero.pos, clampf(delta * 4.0, 0.0, 1.0))
	world.queue_redraw()
	hud.queue_redraw()


func _update_fog() -> void:
	var sight := 1400.0
	for u in sim.units:
		if int(u.team) == 0 or int(u.team) < 0:
			u.visible[0] = true
		else:
			u.visible[0] = false
	for u in sim.units:
		if int(u.team) != 0 or not bool(u.alive): continue
		var sr := sight * (1.3 if u.kind == "tower" else 1.0)
		for e in sim.units:
			if int(e.team) == 1 and e.pos.distance_to(u.pos) <= sr:
				e.visible[0] = true


func _screen_to_world(s: Vector2) -> Vector2:
	return s + camera.position - get_viewport_rect().size * 0.5


func _in_rect(p: Vector2, r: Rect2) -> bool:
	return r.has_point(p)


func _hit_rects(p: Vector2, rects: Array) -> Dictionary:
	for item in rects:
		if _in_rect(p, item.rect): return item
	return {}


func _input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton or event is InputEventKey): return
	var mb := event as InputEventMouseButton
	var key := event as InputEventKey
	if phase == "pick":
		_handle_pick(mb, key)
		return
	_handle_battle(mb, key)


func _handle_pick(mb: InputEventMouseButton, key: InputEventKey) -> void:
	if key != null and key.pressed:
		if key.keycode == KEY_ENTER or key.keycode == KEY_SPACE:
			_start_match(str(sel.hero), true)
			return
	if mb == null or not mb.pressed: return
	var p := mb.position
	for fr in sel.get("filter_rects", []):
		if _in_rect(p, fr.rect):
			sel.filter = fr.id
			sel.page = 0
			_refresh_pick()
			return
	var card := _hit_rects(p, sel.get("cards", []))
	if not card.is_empty():
		sel.hero = card.id
		return
	var pr: Dictionary = sel.get("page_rects", {})
	if pr.has("prev") and _in_rect(p, pr.prev) and int(sel.page) > 0:
		sel.page = int(sel.page) - 1
		return
	if pr.has("next") and _in_rect(p, pr.next) and int(sel.page) < 2:
		sel.page = int(sel.page) + 1
		return
	if sel.has("start_rect") and _in_rect(p, sel.start_rect):
		_start_match(str(sel.hero), true)


func _ui_click(p: Vector2) -> bool:
	var ui: Dictionary = hud.ui
	if ui.has("shop_close") and bool(ui.get("shop", false)) and _in_rect(p, ui.shop_close):
		ui.shop = false
		return true
	if ui.has("scores_close") and bool(ui.get("scores", false)) and _in_rect(p, ui.scores_close):
		ui.scores = false
		return true
	if ui.has("help_close") and bool(ui.get("help", false)) and _in_rect(p, ui.help_close):
		ui.help = false
		return true
	if ui.has("over_restart") and phase == "over" and _in_rect(p, ui.over_restart):
		seed += 1
		_start_match(str(sel.hero), true)
		return true
	for b in ui.get("buttons", []):
		if _in_rect(p, b.rect):
			match b.id:
				"shop": ui.shop = not bool(ui.shop); ui.scores = false; ui.help = false
				"scores": ui.scores = not bool(ui.scores); ui.shop = false; ui.help = false
				"help": ui.help = not bool(ui.help); ui.shop = false; ui.scores = false
				"pause": ui.paused = not bool(ui.paused)
				"restart": seed += 1; _start_match(str(sel.hero), true)
			return true
	if bool(ui.get("shop", false)):
		for cr in ui.get("shop_cat_rects", []):
			if _in_rect(p, cr.rect):
				ui.shop_cat = cr.id
				return true
		for ir in ui.get("shop_item_rects", []):
			if _in_rect(p, ir.rect):
				sim.buy_item(int(ir.id))
				return true
	if _in_rect(p, Rect2(10, 578, 470, 134)):
		var bags: Array = ui.get("bag_rects", [])
		for bi in range(bags.size()):
			if _in_rect(p, bags[bi]):
				sim.sell_item(bi)
				return true
		var skills: Array = ui.get("skill_rects", [])
		for si in range(skills.size()):
			if _in_rect(p, skills[si]):
				if _try_learn(si): return true
				_pending_skill(si)
				return true
	if ui.has("minimap") and _in_rect(p, ui.minimap):
		var mr: Rect2 = ui.minimap
		var w: Vector2 = (p - mr.position) * Sim.WORLD / mr.size.x
		camera.position = w
		sim.order_player(w)
		return true
	return false


func _try_learn(slot: int) -> bool:
	var h: Dictionary = sim.player_hero
	if h.is_empty() or int(h.skill_points) <= 0: return false
	return sim.learn_skill(h, slot)


func _pending_skill(slot: int) -> void:
	var h: Dictionary = sim.player_hero
	if h.is_empty() or slot < 0 or slot >= h.skills.size(): return
	var rule: Dictionary = h.skills[slot]
	var t := str(rule.get("target", "unit"))
	if t == "self" or t == "toggle" or t == "passive" or t == "aura":
		sim.cast_player_skill(slot, h.pos, {})
		pending_cast = -1
	else:
		pending_cast = slot


func _handle_battle(mb: InputEventMouseButton, key: InputEventKey) -> void:
	if key != null and key.pressed:
		match key.keycode:
			KEY_ESCAPE:
				hud.ui.shop = false
				hud.ui.scores = false
				hud.ui.help = false
				pending_cast = -1
			KEY_B: hud.ui.shop = not bool(hud.ui.shop)
			KEY_TAB: hud.ui.scores = not bool(hud.ui.scores)
			KEY_H: hud.ui.help = not bool(hud.ui.help)
			KEY_P:
				if phase == "play": hud.ui.paused = not bool(hud.ui.paused)
			KEY_F9:
				seed += 1
				_start_match(str(sel.hero), true)
			KEY_F10:
				phase = "pick"
				hud.phase = "pick"
				_refresh_pick()
			KEY_SPACE: _center_camera()
			KEY_Q, KEY_W, KEY_E, KEY_R:
				if phase == "play" and not bool(hud.ui.get("paused", false)):
					var slot: int = int({KEY_Q: 0, KEY_W: 1, KEY_E: 2, KEY_R: 3}[key.keycode])
					if not _try_learn(slot):
						_pending_skill(slot)
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6:
				pass
	if mb == null or not mb.pressed: return
	var p := mb.position
	if _ui_click(p): return
	if phase != "play" or bool(hud.ui.get("paused", false)): return
	var w := _screen_to_world(p)
	if mb.button_index == MOUSE_BUTTON_RIGHT:
		pending_cast = -1
		var target: Dictionary = sim.nearest_enemy(w, 0, 28.0)
		if not target.is_empty():
			sim.player_hero.attack_target = target
			sim.player_hero.order = "move"
			sim.player_hero.move_goal = target.pos
		else:
			sim.order_player(w)
	elif mb.button_index == MOUSE_BUTTON_LEFT and pending_cast >= 0:
		var target: Dictionary = sim.nearest_enemy(w, 0, 28.0)
		sim.cast_player_skill(pending_cast, w, target)
		pending_cast = -1
