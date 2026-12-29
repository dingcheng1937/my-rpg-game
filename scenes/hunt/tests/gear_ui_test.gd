extends SceneTree
## Run headless for input tests. Use -- --preview with a renderer for screenshots in TEMP.
const GearPanel = preload("res://scenes/hunt/gear_panel.gd")
const Loadout = preload("res://scenes/hunt/loadout.gd")
const OFFERS = [18, 19, 21]
var ui := GearPanel.new()
var run := Loadout.new()
var checks := 0
var failures := 0
var closes := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(reason)


func _run() -> void:
	await process_frame
	var music := root.get_node_or_null("SoundManager/Music") as AudioStreamPlayer
	if music: music.stop()
	root.add_child(ui)
	ui.closed.connect(func(): closes += 1)
	_check(not ui.visible, "hidden before opening")
	_check(_chests(), "chest input completed")
	_check(_inventory(), "inventory input completed")
	_check(_active_item(), "active gear input completed")
	_check(_chest_sale(), "chest resale input completed")
	if "--preview" in OS.get_cmdline_user_args():
		await _preview()
	ui.queue_free()
	# Let the project music autoload release its playback on the audio thread.
	await create_timer(0.28).timeout
	print("Hunt gear panel: %s checks, %s failure(s)" % [checks, failures])
	quit(1 if failures else 0)


func _key(code: Key) -> void:
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = code
	ui.handle_input(key)


func _button(pos: Vector2, down: bool, button := MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.position = pos
	event.button_index = button
	event.pressed = down
	ui.handle_input(event)


func _move(pos: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = pos
	ui.handle_input(event)


func _drag(a: Vector2, b: Vector2) -> void:
	_button(a, true)
	_move(b)
	_button(b, false)


func _click(pos: Vector2) -> void:
	_button(pos, true)
	_button(pos, false)


func _gear(i: int) -> Vector2:
	return ui._gear_rect(i).get_center()


func _bag(i: int) -> Vector2:
	return ui._bag_rect(i).get_center()


func _chests() -> bool:
	ui.open_chest(run, OFFERS, 0, 1)
	_key(KEY_ESCAPE)
	_key(KEY_B)
	_drag(ui._card(0).get_center(), Vector2(20, 20))
	_check(ui.visible and closes == 0 and run.bag.is_empty(), "cannot skip or claim on invalid drop")
	_drag(ui._card(1).get_center(), _gear(1))
	_key(KEY_3)
	_check(not ui.visible and closes == 1 and run.gear[1] == OFFERS[1] and run.bag.is_empty(), "one claim per chest")
	ui.open_chest(run, OFFERS, 0, 1)
	_click(ui._stow(2).get_center())
	_check(run.bag.size() == 1 and run.bag[0].item == OFFERS[2], "explicitly keep in bag")
	ui.open_chest(run, OFFERS, 0, 1)
	_key(KEY_1)
	_check(OFFERS[0] in run.gear and closes == 3, "number key picks and equips")
	for i in 6:
		if run.gear[i] < 0: run.claim(OFFERS[0], i)
	ui.open_chest(run, OFFERS, 0, 1)
	var before := run.gear.duplicate()
	_click(ui._card(2).get_center())
	_check(run.bag.size() == 2 and run.gear == before, "full gear defaults to bag")
	ui.open_chest(run, OFFERS, 0, 1)
	_drag(ui._card(2).get_center(), _gear(1))
	_check(run.gear[1] == OFFERS[2] and run.bag.size() == 3 and run.bag.back().item == OFFERS[1], "explicit replacement")
	return true


func _inventory() -> bool:
	ui.open_inventory(run)
	var before := run.bag.duplicate(true)
	var gear := run.gear.duplicate()
	_drag(_bag(0), Vector2(15, 355))
	_button(_gear(2), true)
	_move(_bag(0))
	_key(KEY_ESCAPE)
	_button(_bag(0), false)
	_check(ui.visible and run.gear == gear and run.bag == before, "cancel/invalid drops do not mutate")
	_drag(_bag(0), _bag(1))
	_check(run.bag[1] == before[0] and run.bag[0] == before[1], "reorder identical copies")
	_drag(_gear(1), _gear(0))
	_check(run.gear[0] == gear[1] and run.gear[1] == gear[0], "swap worn instances")
	ui.begin_drag(0, Vector2(50, 310))
	_button(_bag(3), false)
	_check(run.gear[0] < 0 and run.bag.size() == 4 and run.bag[3].item == gear[1], "HUD drag to bag")
	_drag(_bag(3), _gear(0))
	_check(run.gear[0] == gear[1] and run.bag.size() == 3, "equip empty")
	_drag(_gear(0), _bag(2))
	_check(run.gear[0] == OFFERS[1] and run.bag.size() == 3 and run.bag[2].item == gear[1], "worn to occupied bag cell")
	_drag(_bag(2), _gear(0))
	_check(run.gear[0] == gear[1] and run.bag[2].item == OFFERS[1], "equip occupied")
	_click(_bag(0))
	_click(GearPanel.TRADE.get_center())
	_click(GearPanel.NO.get_center())
	_check(run.bag.size() == 3, "cancel salvage")
	var counts := run.potions.duplicate()
	_click(GearPanel.TRADE.get_center())
	_click(GearPanel.YES.get_center())
	_check(run.bag.size() == 2 and run.potions == [counts[0]+1, counts[1]+1], "salvage only after confirmation")
	for i in 20: run.add_item(OFFERS[i % 3])
	_button(_bag(0), true)
	_move(_bag(1))
	_button(_bag(0), true, MOUSE_BUTTON_WHEEL_DOWN)
	before = run.bag.duplicate(true)
	_button(_bag(0), false)
	_check(ui._page == 1 and run.bag[18] == before[0] and run.bag[0] == before[18], "drag across pages")
	_click(ui._page_button(-1).get_center())
	_check(ui._page == 0, "previous page")
	_key(KEY_B)
	_check(not ui.visible and closes == 6, "close returns once")
	return true


func _active_item() -> bool:
	run = Loadout.new()
	run.claim(179, 0)
	_check(run.activate(0), "drum starts charged")
	ui.open_inventory(run)
	_drag(_gear(0), _bag(0))
	_check(run.bag[0].charges == 5 and run.bag[0].cd > 0, "unequipping preserves charges and cooldown")
	_click(_bag(0))
	_click(_gear(1))
	_check(run.gear[1] == 179 and run.bag.is_empty(), "click to equip")
	_check(run.charges(1) == 5 and not run.activate(1), "re-equipping does not reset cooldown")
	_button(_gear(1), true)
	_move(_gear(2))
	_button(_gear(2), true, MOUSE_BUTTON_RIGHT)
	_button(_gear(2), false)
	_check(run.gear[1] == 179 and run.gear[2] < 0, "right-click cancels a drag")
	_key(KEY_ESCAPE)
	_check(not ui.visible, "escape closes inventory")
	return true


func _chest_sale() -> bool:
	run = Loadout.new()
	var gold := run.gold
	ui.open_chest(run, OFFERS, 0, 1)
	_drag(ui._card(0).get_center(), _gear(0))
	ui.open_inventory(run)
	_click(_gear(0))
	_check(ui._refund() == 16, "dropped circlet is worth 10 percent, rounded down")
	_drag(_gear(0), _bag(0))
	_click(_bag(0))
	_check(ui._refund() == 16, "bag transfer preserves the quoted resale price")
	_click(GearPanel.SELL_BUTTON.get_center())
	_click(GearPanel.YES.get_center())
	_check(run.gold == gold + 16 and run.bag.is_empty(), "chest sale pays the displayed price")
	_key(KEY_ESCAPE)
	return true


func _preview() -> void:
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280, 720)
	run = Loadout.new()
	for i in 4: run.claim([179,35,26,36][i], i)
	for id in [32, 41, 52, 40, 39, 53, 59, 60, 31, 56, 18]: run.add_item(id)
	ui.open_inventory(run)
	_move(_bag(0))
	await _snapshot("bag")
	ui.open_chest(run, [30,141,179], 3, 7)
	_move(ui._card(1).get_center())
	await _snapshot("chest")


func _snapshot(label: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var path := OS.get_environment("TEMP").path_join("hunt-gear-%s.png" % label)
	_check(root.get_texture().get_image().save_png(path) == OK, "render " + path)
	print(path)
