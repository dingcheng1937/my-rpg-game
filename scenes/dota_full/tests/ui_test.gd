extends SceneTree
## Headless UI smoke test for the playable Dota 1 replica entry.
## Godot --headless --path . --script res://scenes/dota_full/tests/ui_test.gd

const MainScene = preload("res://scenes/dota_full/main.tscn")

var checks := 0
var failures := 0


func _initialize() -> void:
	await process_frame
	var m = MainScene.instantiate()
	root.add_child(m)
	for i in range(8):
		await process_frame
	_check(int(m.sel.get("cards", []).size()) == 48, "pick screen rendered 48 hero cards")
	_check(int(m.sel.get("filter_rects", []).size()) == 6, "six hero filter buttons")
	_check(m.sel.has("start_rect"), "start button present")
	_check(m.phase == "pick", "starts on pick screen")
	_check(m.sim != null and m.sim.heroes.size() == 10, "preview match created")

	# Pick screen interaction
	var card: Dictionary = m.sel.cards[7]
	_click(m, card.rect.get_center())
	_check(m.sel.hero == card.id, "clicking hero card selects hero")
	var fr: Dictionary = m.sel.filter_rects[3]
	_click(m, fr.rect.get_center())
	_check(str(m.sel.filter) == "力量", "attribute filter applied")
	_check(int(m.sel.filtered.size()) > 0 and int(m.sel.filtered.size()) < 112, "filter narrowed hero list")
	_click(m, m.sel.page_rects.next.get_center())
	_check(int(m.sel.page) == 1, "pagination next works")
	_click(m, m.sel.page_rects.prev.get_center())
	_check(int(m.sel.page) == 0, "pagination prev works")

	# Enter match
	_click(m, m.sel.start_rect.get_center())
	await process_frame
	_check(m.phase == "play", "start button enters play")
	_check(m.hud.phase == "play", "hud switches to battle")
	_check(m.sim.player_hero.code == m.sel.hero, "selected hero is the player hero")
	_check(m.hud.ui.has("skill_rects"), "battle HUD rendered skill slots")
	_check(m.hud.ui.has("bag_rects"), "battle HUD rendered inventory")
	_check(int(m.hud.ui.get("buttons", []).size()) == 5, "battle HUD rendered 5 action buttons")
	_check(m.hud.ui.has("minimap"), "minimap rendered")

	# Shop open / category switch / buy
	var shop_btn: Dictionary = _button(m, "shop")
	_click(m, shop_btn.rect.get_center())
	_check(bool(m.hud.ui.get("shop", false)), "shop opened")
	await process_frame
	_check(int(m.hud.ui.get("shop_cat_rects", []).size()) > 0, "shop categories rendered")
	_check(int(m.hud.ui.get("shop_item_rects", []).size()) > 0, "shop items rendered")
	var gold_before: int = int(m.sim.player_hero.gold)
	var first_item: Dictionary = m.hud.ui.shop_item_rects[0]
	_click(m, first_item.rect.get_center())
	_check(int(m.sim.player_hero.gold) != gold_before or m.sim.player_hero.bag.size() > 0, "shop purchase processed")
	_click(m, m.hud.ui.shop_close.get_center())
	_check(not bool(m.hud.ui.get("shop", false)), "shop closed")

	# Scores / help / pause
	_click(m, _button(m, "scores").rect.get_center())
	_check(bool(m.hud.ui.get("scores", false)), "scoreboard opened")
	await process_frame
	_click(m, m.hud.ui.scores_close.get_center())
	_click(m, _button(m, "help").rect.get_center())
	_check(bool(m.hud.ui.get("help", false)), "help opened")
	await process_frame
	_click(m, m.hud.ui.help_close.get_center())
	_click(m, _button(m, "pause").rect.get_center())
	_check(bool(m.hud.ui.get("paused", false)), "pause toggled on")
	_click(m, _button(m, "pause").rect.get_center())
	_check(not bool(m.hud.ui.get("paused", false)), "pause toggled off")

	# Keyboard: learn skill, cast self/targeted, toggle overlays
	var h: Dictionary = m.sim.player_hero
	h.skill_points = 3
	_key(m, KEY_Q)
	_check(int(h.ranks[0]) >= 1, "Q learned first skill")
	_key(m, KEY_W)
	_check(int(h.ranks[1]) >= 1, "W learned second skill")
	_key(m, KEY_B)
	_check(bool(m.hud.ui.get("shop", false)), "B opens shop")
	_key(m, KEY_B)
	_key(m, KEY_TAB)
	_check(bool(m.hud.ui.get("scores", false)), "Tab opens scoreboard")
	_key(m, KEY_TAB)
	_key(m, KEY_H)
	_check(bool(m.hud.ui.get("help", false)), "H opens help")
	_key(m, KEY_H)
	_key(m, KEY_ESCAPE)

	# Right-click move and minimap command
	var rm := InputEventMouseButton.new()
	rm.button_index = MOUSE_BUTTON_RIGHT
	rm.pressed = true
	rm.position = Vector2(640, 360)
	_input(m, rm)
	_check(str(m.sim.player_hero.order) == "move", "right click orders hero to move")
	var mm: Rect2 = m.hud.ui.minimap
	_click(m, mm.position + Vector2(mm.size.x * 0.5, mm.size.y * 0.5))
	_check(camera_moved(m), "minimap click moved camera")

	# Run 120 frames of live play
	for i in range(120):
		await process_frame
	_check(m.sim.clock > 0.0, "live match advanced: clock=%.2f" % m.sim.clock)
	_check(m.world != null and m.hud != null, "renderer and hud alive")

	# Restart / back to pick
	var old_seed: int = m.seed
	_key(m, KEY_F9)
	_check(m.seed == old_seed + 1 and m.phase == "play", "F9 restarts match")
	_key(m, KEY_F10)
	_check(m.phase == "pick" and m.hud.phase == "pick", "F10 returns to hero pick")

	print("Dota 1 UI smoke test: %d checks, %d failure(s)" % [checks, failures])
	quit(1 if failures else 0)


func camera_moved(m) -> bool:
	return m.camera.position != Vector2(512, 512)


func _button(m, id: String) -> Dictionary:
	for b in m.hud.ui.get("buttons", []):
		if b.id == id: return b
	return {}


func _click(m, p: Vector2) -> void:
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	mb.pressed = true
	mb.position = p
	_input(m, mb)


func _key(m, code: int) -> void:
	var k := InputEventKey.new()
	k.keycode = code
	k.pressed = true
	_input(m, k)


func _input(m, ev: InputEvent) -> void:
	m._input(ev)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)
