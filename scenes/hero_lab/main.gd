extends "res://scenes/hero_lab/paint.gd"

const Book := preload("res://scenes/hero_lab/book.gd")
const Field := preload("res://scenes/hero_lab/field.gd")
const Stage := preload("res://scenes/hero_lab/stage.gd")
const Reference := preload("res://scenes/hero_lab/reference.gd")
const Detail := preload("res://scenes/hero_lab/detail.gd")
const Enemies := preload("res://scenes/hero_lab/enemies.gd")
const RogueRun := preload("res://scenes/hero_lab/rogue/run.gd")
const RogueUI := preload("res://scenes/hero_lab/rogue/rogue_ui.gd")
const Samples := preload("res://scenes/hero_lab/samples.gd")
const Symbols := preload("res://scenes/hero_lab/symbols.gd")
const Art := preload("res://scenes/frontline/opening_art.gd")
const SFX := {
	"cast": preload("res://Audio/Sounds/Magic & Skill/Magic1.wav"),
	"hit": preload("res://Audio/Sounds/Hit & Impact/Hit1.wav"),
	"heavy": preload("res://Audio/Sounds/Hit & Impact/Impact2.wav"),
	"stun": preload("res://Audio/Sounds/Hit & Impact/Impact2.wav"),
	"heal": preload("res://Audio/Sounds/Magic & Skill/Heal.wav"),
}
const FIELD := Rect2(304, 161, 960, 278)
const ROWS := 11
const PROFILES := [1, 6, 16, 25]
const DISTANCES := [200, 450, 700]
var lab_field := Field.new()
var field := lab_field
var reference := Reference.new()
var stage := Stage.new()
var modal := Detail.new()
var rogue_run := RogueRun.new()
var rogue_ui := RogueUI.new()
var rogue_mode := false
var inactive_view := {"aim": Vector2.INF, "locked": {}, "accumulator": 0.0}
var search_box := LineEdit.new()
var filtered := Book.search()
var offset := 0
var attribute := ""
var team := ""
var classic := true
var buttons := []
var mouse := Vector2(-2, -2)
var accumulator := 0.0
var toast := ""
var toast_time := 0.0
var selected_tab := "heroes"
var shortcut := -1
var pending := false
var muted := false
var sfx_players: Array[AudioStreamPlayer] = []
var sfx_next := 0


func _ready() -> void:
	setup_font()
	get_window().title = "城镇训练场  ·  DOTA 1   6.83d"
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	var music := get_node_or_null("/root/SoundManager/Music") as AudioStreamPlayer
	if music: music.stop()
	stage.game = field
	stage.reference = reference
	stage.position = FIELD.position
	stage.size = FIELD.size
	add_child(stage)
	search_box.position = Vector2(28,86)
	search_box.size = Vector2(249,38)
	search_box.placeholder_text = "搜索英雄、别名或技能"
	search_box.max_length = 40
	search_box.clear_button_enabled = true
	search_box.add_theme_font_override("font",font)
	search_box.add_theme_font_size_override("font_size",15)
	search_box.add_theme_color_override("font_color",WHITE)
	search_box.add_theme_color_override("font_placeholder_color",MUTED)
	for mode in ["normal", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = DARK
		style.border_color = HAIR if mode == "normal" else GREEN
		style.set_border_width_all(1)
		style.content_margin_left = 12
		style.content_margin_right = 8
		search_box.add_theme_stylebox_override(mode,style)
	add_child(search_box)
	search_box.text_changed.connect(func(_value): filter_roster())
	search_box.text_submitted.connect(func(_value):
		if not filtered.is_empty(): choose(filtered[0])
		search_box.release_focus()
	)
	modal.app = self
	modal.size = Vector2(1280,720)
	modal.hide()
	rogue_ui.app = self
	rogue_ui.run = rogue_run
	rogue_ui.size = Vector2(1280, 720)
	rogue_ui.hide()
	add_child(rogue_ui)
	add_child(modal)
	for i in 4:
		var p := AudioStreamPlayer.new()
		p.volume_db = -10.0
		add_child(p)
		sfx_players.append(p)
	set_process_input(true)


func _drain_sounds() -> void:
	if field.sounds.is_empty(): return
	if not muted and DisplayServer.get_name() != "headless":
		for kind in field.sounds:
			if not SFX.has(kind): continue
			var p := sfx_players[sfx_next]
			sfx_next = (sfx_next + 1) % sfx_players.size()
			p.stream = SFX[kind]
			p.play()
	field.sounds.clear()


func _process(dt: float) -> void:
	if not modal.visible and not field.paused:
		accumulator += minf(0.25,dt)
		var steps := floori(accumulator / field.TICK)
		accumulator -= steps * field.TICK
		if rogue_mode:
			if rogue_run.phase == "combat":
				rogue_run.step(steps)
		else:
			field.advance(steps)
		_drain_sounds()
	toast_time = maxf(0,toast_time - dt)
	stage.visible = (not rogue_mode) or (rogue_run.phase == "combat")
	stage.hovered = shortcut
	if stage.visible: stage.queue_redraw()
	if rogue_ui.visible: rogue_ui.queue_redraw()
	if modal.visible: modal.queue_redraw()
	queue_redraw()


func set_rogue_mode(enabled: bool) -> void:
	if rogue_mode == enabled: return
	# Only the active field advances. Samples can also force classic keys in the lab.
	var leaving := {"aim": stage.aim, "locked": stage.locked, "accumulator": accumulator, "classic": classic}
	rogue_mode = enabled
	field = rogue_run.field if rogue_mode else lab_field
	stage.game = field
	stage.aim = inactive_view.aim
	stage.locked = inactive_view.locked
	accumulator = inactive_view.accumulator
	classic = inactive_view.get("classic", classic)
	inactive_view = leaving
	shortcut = -1
	search_box.release_focus()
	search_box.visible = not rogue_mode
	rogue_ui.visible = rogue_mode
	stage.visible = not rogue_mode or rogue_run.phase == "combat"
	modal.hide()
	buttons.clear()
	rogue_ui.buttons.clear()
	if rogue_mode:
		notify("已返回试炼 · 空格继续" if field.paused else "已进入试炼 · 按 F7 返回训练场", 2.5)
	else:
		notify("已返回训练场 · 按 F7 回到试炼", 2.0)
	queue_redraw()


func inspect_rogue_in_lab() -> void:
	if not rogue_mode or rogue_run.phase == "draft": return
	var snap: Dictionary = rogue_run.export_lab_snapshot()
	set_rogue_mode(false)
	_action("tab", "heroes")
	offset = clampi(filtered.find(snap.code)-4, 0, filtered.size()-ROWS)
	field.target_code = snap.target_code
	field.scepter = snap.scepter
	field.hero_items = snap.items
	field.select(snap.code, int(snap.level), bool(snap.manual))
	if snap.manual:
		field.ranks = snap.ranks
		field.bonus = int(snap.bonus)
		field.reset()
	stage.aim = Vector2.INF
	accumulator = 0.0
	notify("已载入 %s（%s）配置 · 按 F7 返回原局" % [Book.HEROES[snap.code].name, snap.stage_name], 4.5)
	queue_redraw()


func notify(text: String, duration := 3.0) -> void:
	toast = text
	toast_time = duration


func filter_roster() -> void:
	if rogue_mode: return
	filtered = Book.search(search_box.text, team, attribute)
	offset = 0
	if filtered.size() == 1:
		if selected_tab == "heroes":
			select(filtered[0])
		else:
			field.target_code = filtered[0]
			reset_field()
	queue_redraw()


func choose(id: String) -> void:
	if rogue_mode: return
	if selected_tab == "target":
		field.target_code = id
		reset_field()
		notify("靶子已换成 " + Book.HEROES[id].name + " · 10 级基础属性")
	else:
		select(id)


func sample(index:int,play:bool) -> void:
	if rogue_mode: return
	modal.hide()
	_action("tab","heroes")
	classic = true
	Samples.setup(field,index,play)
	offset = clampi(filtered.find(field.code)-4,0,filtered.size()-ROWS)
	stage.aim = Vector2.INF
	accumulator = 0
	shortcut = -1


func select(id: String) -> void:
	if id!=field.code:
		field.scepter = false
		field.hero_items.clear()
	field.select(id, field.level, field.manual)
	stage.aim = Vector2.INF
	toast_time = 0
	queue_redraw()


func reset_field(distance := -1) -> void:
	field.reset(distance)
	stage.aim = Vector2.INF
	toast_time = 0
	accumulator = 0


func open_panel(view: String) -> void:
	if rogue_mode and view not in ["help", "log", "skills", "learn", "gear"]:
		notify("训练场专用 · 按 F7 切换，试炼进度会保留")
		return
	search_box.release_focus()
	modal.show_view(view)


func hotkey(i: int) -> String:
	var s: Dictionary = field.casts[i]
	if s.passive: return "被动"
	if classic: return s.key
	return ["Q","W","E","R","D","F"][i] if i < 6 else str(i+1)


func cast_foe(i:int) -> void:
	if rogue_mode: return
	field.state.erase("trial")
	toast_time = 0
	if not field.cast_target(i,stage.aim): notify(field.message,1.8)


func activate(i: int) -> void:
	if i < 0 or i >= field.casts.size(): return
	var s: Dictionary = field.casts[i]
	toast_time = 0
	if s.rank == 0 and field.free_points() > 0:
		open_panel("learn")
	elif s.passive:
		open_panel("skills")
	else:
		Samples.cancel(field)
		field.cast(i,stage.aim,stage.locked)


func _key(code: Key) -> void:
	if code == KEY_F7:
		set_rogue_mode(not rogue_mode)
		return
	if modal.visible:
		if code in [KEY_ESCAPE, KEY_F1, KEY_F2, KEY_TAB]: modal.hide()
		elif modal.view=="log" and code in [KEY_PAGEUP,KEY_PAGEDOWN]:
			modal.browse(-1 if code==KEY_PAGEUP else 1)
		return
	if search_box.has_focus():
		if code == KEY_ESCAPE: search_box.release_focus()
		return
	if rogue_mode:
		if code in [KEY_SLASH, KEY_UP, KEY_DOWN, KEY_PAGEUP, KEY_PAGEDOWN]: return
		if rogue_run.phase != "combat" and code not in [KEY_F1, KEY_F6, KEY_F8]: return
	match code:
		KEY_F1: open_panel("help")
		KEY_F2: open_panel("samples")
		KEY_F3: open_panel("target_cast")
		KEY_F5: _action("reset")
		KEY_F6: open_panel("gear")
		KEY_F8: _action("mute")
		KEY_QUOTELEFT:
			if rogue_mode and rogue_run.phase == "combat":
				if not rogue_run.drink_bottle(): notify("魔瓶已空", 1.5)
		KEY_TAB: _action("distance", DISTANCES[(DISTANCES.find(field.distance)+1)%3])
		KEY_SPACE: _action("pause")
		KEY_ESCAPE:
			field.state.erase("trial")
			field.stop()
			stage.aim = Vector2.INF
		KEY_SLASH: search_box.grab_focus()
		KEY_PAGEUP: _action("page",-ROWS)
		KEY_PAGEDOWN: _action("page",ROWS)
		KEY_UP, KEY_DOWN:
			if filtered.is_empty(): return
			var i := filtered.find(field.code if selected_tab == "heroes" else field.target_code)
			i = clampi(i + (-1 if code == KEY_UP else 1), 0, filtered.size()-1)
			offset = clampi(offset, maxi(0, i - ROWS + 1), i)
			choose(filtered[i])
		_:
			for i in field.casts.size():
				if code == KEY_1+i or (not field.casts[i].passive and OS.get_keycode_string(code) == hotkey(i)):
					activate(i)
					return
			if code == KEY_A: _action("attack")
			if code == KEY_S: _action("cancel")


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if search_box.has_focus() and event.keycode not in [KEY_ESCAPE, KEY_F7]: return
		if event.shift_pressed and event.keycode>=KEY_1 and event.keycode<=KEY_6 and not modal.visible:
			cast_foe(event.keycode-KEY_1)
		elif event.alt_pressed and event.keycode>=KEY_1 and event.keycode<=KEY_6 and not modal.visible:
			var used: bool = rogue_run.use_item(event.keycode-KEY_1, stage.aim, stage.locked) if rogue_mode else field.use_item(event.keycode-KEY_1, stage.aim, stage.locked)
			if not used: notify(field.message, 1.8)
		else: _key(event.keycode)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion:
		mouse = event.position
		shortcut = -1
		if not modal.visible:
			for b in buttons:
				if b.action == "skill" and b.rect.has_point(mouse): shortcut = b.value
		return
	if not event is InputEventMouseButton or not event.pressed: return
	mouse = event.position
	var left: bool = event.button_index == MOUSE_BUTTON_LEFT
	if modal.visible:
		if left: modal.click(mouse)
		elif modal.view=="log" and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			modal.browse(-1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1)
		get_viewport().set_input_as_handled()
		return
	if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		if not rogue_mode and mouse.x < 293: _action("page", -3 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 3)
		return
	if rogue_mode:
		if left and rogue_ui.click(mouse): return
		if rogue_run.phase != "combat" and mouse.y >= 60: return
	if not rogue_mode and search_box.get_rect().has_point(mouse): return
	search_box.release_focus()
	if stage.visible and FIELD.has_point(mouse):
		var point := stage.world(mouse-FIELD.position)
		if left:
			notify(stage.mark(mouse-FIELD.position),1.5)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			Samples.cancel(field)
			if rogue_mode:
				var foe := field.nearest(point, 1, 95.0)
				if field.alive(foe):
					field.attack(foe.pos, foe)
					return
			field.move(point)
		return
	if left:
		for b in buttons:
			if b.rect.has_point(mouse):
				_action(b.action,b.value)
				return


func _action(action: String, value = 0) -> void:
	if rogue_mode:
		if action in ["attack", "cancel", "pause", "bottle", "skill"]:
			if rogue_run.phase != "combat": return
		elif action not in ["mode_lab", "mode_rogue", "inspect", "classic", "mute", "panel"]:
			notify("训练场专用 · 按 F7 切换，试炼进度会保留")
			return
	toast_time = 0
	match action:
		"hero": choose(value)
		"page": offset = clampi(offset + value,0,maxi(0,filtered.size()-ROWS))
		"attribute":
			attribute = "" if value == attribute else value
			filter_roster()
		"team":
			team = "近卫" if team == "" else ("天灾" if team == "近卫" else "")
			filter_roster()
		"tab":
			selected_tab = value
			search_box.clear()
			attribute = ""
			team = ""
			filter_roster()
		"level":
			field.select(field.code, value, field.manual)
			stage.aim = Vector2.INF
		"distance": reset_field(value)
		"toggle":
			field.set(value,not field.get(value))
			reset_field()
		"staff":
			field.scepter = not field.scepter
			if field.scepter:
				if "scepter" not in field.hero_items and field.hero_items.size() < 6:
					field.hero_items.append("scepter")
			else:
				field.hero_items.erase("scepter")
			reset_field()
		"souls":
			field.state.erase("trial")
			field.Kits.set_souls(field, 36 if field.state.souls == 0 else 0)
		"attack":
			field.state.erase("trial")
			field.attack(stage.aim,stage.locked)
		"cancel":
			Samples.cancel(field)
			field.stop()
			stage.aim = Vector2.INF
		"pause": field.paused = not field.paused
		"reset":
			if field.state.has("trial"):
				var index: int = field.state.trial.index
				Samples.setup(field,index,false)
				stage.aim = Vector2.INF
				accumulator = 0
			else: reset_field()
		"classic": classic = not classic
		"mute": muted = not muted
		"mode_lab": set_rogue_mode(false)
		"mode_rogue": set_rogue_mode(true)
		"inspect": inspect_rogue_in_lab()
		"bottle":
			if not rogue_run.drink_bottle(): notify("魔瓶已空", 1.5)
		"skill": activate(value)
		"panel": open_panel(value)
		"launch": launch_map()
	queue_redraw()


func launch_map() -> void:
	if pending: return
	if not reference.available():
		open_panel("reference")
		return
	modal.hide()
	pending = true
	notify("正在准备本机 6.83d 单人练习…")
	await get_tree().process_frame
	if rogue_mode:
		pending = false
		return
	var failure := reference.launch_field(field)
	pending = false
	if failure == "":
		field.paused = true
		notify("已启动原图 · 加载完按任意键，回到训练场后按空格继续", 6.0)
	else:
		notify(failure,6.0)


func button(rect: Rect2, label: String, action: String, value = 0, active := false, px := 15, primary := false) -> void:
	var hover := rect.has_point(mouse) and not modal.visible
	var fill := Color("274942") if active else (Color("29414c") if hover else PLATE)
	var tint := GREEN if active else (WHITE if hover else Color("cfdfdf"))
	var edge := Color("529f88") if active else (WASH if hover else HAIR)
	if primary:
		fill = Color("ffdd95") if hover else GOLD
		edge = fill
		tint = DARK
	panel(rect, fill, edge)
	center(rect.grow(-3),label,px,tint,primary)
	buttons.append({"rect":rect,"action":action,"value":value})


func _draw() -> void:
	buttons.clear()
	panel(Rect2(0,0,1280,720),BG)
	panel(Rect2(0,0,1280,60),PANEL)
	draw_line(Vector2(0,59),Vector2(1280,59),HAIR,1)
	diamond(Vector2(39,30),20,GOLD)
	diamond(Vector2(39,30),17,PANEL)
	diamond(Vector2(39,30),9,GOLD)
	draw_line(Vector2(39,12),Vector2(39,48),GOLD,2)
	write(70,40,"6.83d 城镇训练场",22,WHITE,250,HORIZONTAL_ALIGNMENT_LEFT,true)
	button(Rect2(326,13,74,34),"训练场","mode_lab",0,not rogue_mode,14)
	button(Rect2(406,13,92,34),"肉鸽   F7","mode_rogue",0,rogue_mode,14)
	button(Rect2(506,15,30,30),"静" if muted else "音","mute",0,not muted,13)
	if rogue_mode:
		center(Rect2(544,13,200,34), "F7 往返保留本局进度", 14, MUTED)
	else:
		button(Rect2(544,13,96,34),"样例   F2","panel","samples",field.state.has("trial"),14)
		button(Rect2(648,13,96,34),"靶子   F3","panel","target_cast",field.opponent!=null,14)
	button(Rect2(752,13,98,34), "经典键位" if classic else "Q W E R", "classic",0,classic,14)
	button(Rect2(858,13,70,34), "日志", "panel", "log",false,14)
	button(Rect2(936,13,72,34), "说明", "panel", "help",false,14)
	if not rogue_mode or rogue_run.phase == "combat":
		button(Rect2(1016,13,82,34), "继续" if field.paused else "暂停","pause",0,field.paused,14)
	if rogue_mode:
		button(Rect2(1109,10,155,40), "装备图鉴   F6", "panel", "gear", false,16,true)
	else:
		button(Rect2(1109,10,155,40), "原图实测  ↗" if reference.available() else "原图说明", "panel", "reference", false,16,true)
	if not rogue_mode:
		_roster()
		_profile()
		_controls()
		_cards()
		_summary()
	elif rogue_run.phase == "combat":
		_profile()
		_rogue_controls()
		_cards()
		_summary()


func _rogue_controls() -> void:
	var foes := Enemies.living_enemies(field).size()
	write(306, 472, "第 %d / 8 关 · 剩余敌人 %d" % [rogue_run.stage + 1, foes], 15, GOLD, 230)
	button(Rect2(542, 447, 134, 36), "魔瓶 %d/2   ~" % rogue_run.bottle, "bottle", 0, rogue_run.bottle > 0, 14)
	button(Rect2(686, 447, 102, 36), "普攻   A", "attack", 0, false, 14)
	button(Rect2(798, 447, 102, 36), "停止   S", "cancel", 0, false, 14)
	button(Rect2(910, 447, 126, 36), "暂停 / 继续", "pause", 0, field.paused, 14)
	button(Rect2(1046, 447, 218, 36), "切回训练场复核本关", "inspect", 0, false, 14)


func _roster() -> void:
	panel(Rect2(16,74,274,630),PANEL,HAIR)
	for i in 4:
		var label: String = ["全部","力量","敏捷","智力"][i]
		var value: String = "" if i == 0 else label
		button(Rect2(28+51*i,133,47,30),label,"attribute",value,attribute==value,14)
	button(Rect2(232,133,45,30),team if team!="" else "阵营","team",0,team!="",13)
	button(Rect2(28,174,121,32),"选英雄","tab","heroes",selected_tab=="heroes",15)
	button(Rect2(155,174,122,32),"换靶子","tab","target",selected_tab=="target",15)
	var selected: String = field.code if selected_tab == "heroes" else field.target_code
	for j in mini(ROWS,filtered.size()-offset):
		var id: String = filtered[offset+j]
		var entry: Dictionary = Book.HEROES[id]
		var y := 214 + j * 39
		var row := Rect2(23,y,254,38)
		if id == selected:
			panel(row,Color("25483f"))
			draw_rect(Rect2(23,y,3,38),GREEN)
		elif row.has_point(mouse):
			panel(row,Color("23363e"))
		if reference.icons.has(id):
			draw_picture(reference.icons[id],Rect2(35,y+5,28,28))
		else:
			draw_picture(Stage.figure(id,"portrait" if id=="H00U" else ""),Rect2(30,y,38,38))
		write(73,y+25,entry.name,16,GREEN if id == selected else WHITE,139)
		write(217,y+24,entry.team,13,MUTED,44,HORIZONTAL_ALIGNMENT_RIGHT)
		buttons.append({"rect":row,"action":"hero","value":id})
	if filtered.is_empty():
		center(Rect2(28,300,249,48),"没有匹配的英雄",17,WHITE)
		center(Rect2(28,334,249,35),"可尝试别名或清空筛选",14,MUTED)
	elif filtered.size()>ROWS:
		var track := 39.0 * ROWS
		draw_rect(Rect2(281,214,3,track),BG)
		draw_rect(Rect2(281,214+track*offset/filtered.size(),3,track*ROWS/filtered.size()),WASH)
	draw_line(Vector2(27,651),Vector2(277,651),HAIR)
	button(Rect2(28,661,44,31),"‹","page",-ROWS,false,21)
	button(Rect2(233,661,44,31),"›","page",ROWS,false,21)
	var label := "%d – %d  /  %d" % [mini(offset+1, filtered.size()),mini(offset+ROWS,filtered.size()),filtered.size()]
	center(Rect2(78,661,149,31),label,15,MUTED)


func _profile() -> void:
	var entry: Dictionary = Book.HEROES[field.code]
	var hero: Dictionary = field.hero
	var base: Dictionary = hero.base
	var color: Color = ACCENT[entry.attribute]
	panel(Rect2(304,74,960,87),PANEL,HAIR)
	crest(Vector2(336,102),entry.attribute,20)
	var name_width := mini(235, entry.name.length()*24 + 18)
	write(366,111,entry.name,24,WHITE,name_width,HORIZONTAL_ALIGNMENT_LEFT,true)
	write(366+name_width,109,entry.title,15,color,686-366-name_width)
	if rogue_mode:
		write(704,109,"Lv. %d   ·   %d 金   ·   %s" % [rogue_run.level, rogue_run.gold, rogue_run.EncounterData.STAGES[rogue_run.stage].name], 15, GOLD, 430, HORIZONTAL_ALIGNMENT_RIGHT)
		button(Rect2(1143,86,106,32),"查看加点","panel","learn",false,14)
	else:
		button(Rect2(704,86,34,32),"−","level",maxi(1,field.level-1),false,19)
		center(Rect2(738,86,68,32),"Lv. %d" % field.level,16,GOLD,true)
		button(Rect2(806,86,34,32),"+","level",mini(25,field.level+1),false,18)
		for i in PROFILES.size():
			button(Rect2(853+42*i,86,38,32),str(PROFILES[i]),"level",PROFILES[i],PROFILES[i]==field.level,14)
		button(Rect2(1030,86,103,32),"手动加点" if field.manual else "自动加点","panel","learn",field.manual,14)
		button(Rect2(1143,86,106,32),"神杖已装备" if field.scepter else "装备神杖","staff",0,field.scepter,14)
	var low := roundi(field.attack_damage(hero,base.low))
	var high := roundi(field.attack_damage(hero,base.high))
	var items := [["力量",str(base.str),ACCENT["力量"]],["敏捷",str(base.agi),ACCENT["敏捷"]],
		["智力",str(base.int),ACCENT["智力"]],["攻击","%d – %d" % [low,high],WHITE],
		["护甲","%.2f" % field.armor(hero),WHITE],["射程",str(roundi(base.reach + field.stat(hero,"reach"))),WHITE],
		["移速",str(roundi(field.speed(hero))),WHITE],["攻击间隔","%.2f 秒" % field.attack_period(hero),WHITE]]
	var x := 323
	for j in items.size():
		var cell: Array = items[j]
		write(x,144,cell[0],14,MUTED)
		write(x + (69 if j==7 else 41),144,cell[1],15,cell[2])
		x += [93,93,93,154,111,107,109,146][j]


func _controls() -> void:
	write(305,472,"站距",15,MUTED)
	for i in DISTANCES.size():
		button(Rect2(349+i*61,447,56,36),str(DISTANCES[i]),"distance",DISTANCES[i],field.distance==DISTANCES[i],15)
	button(Rect2(542,447,84,36),"靶魔免","toggle","immune",field.immune,14)
	button(Rect2(633,447,84,36),"靶反击","toggle","counter",field.counter,14)
	button(Rect2(724,447,72,36),"群体","toggle","pack",field.pack,14)
	if field.code == "Nfir":
		button(Rect2(803,447,94,36),"清空魂" if field.state.souls>0 else "补满魂","souls",0,field.state.souls>0,14)
	else:
		button(Rect2(803,447,94,36),"夜晚","toggle","night",field.is_night(),14)
	button(Rect2(914,447,99,36),"普攻   A","attack",0,false,14)
	button(Rect2(1020,447,103,36),"停止   S","cancel",0,false,14)
	button(Rect2(1131,447,133,36),"重置   F5","reset",0,false,15)


func skill_icon(id: String) -> Texture2D:
	if reference.icons.has(id): return reference.icons[id]
	var idx := ["A0EY","A0FH","A0F0","A29J"].find(id)
	if idx>=0: return Art.skill_icon(Stage.PIXELS.Nfir,idx)
	idx = ["A01F","A027","A18X","A01P"].find(id)
	if idx>=0: return Art.skill_icon(Stage.PIXELS.H004,idx)
	return Symbols.icon(id)


func _cards() -> void:
	var count := field.casts.size()
	var w := (960.0 - 9 * (count-1)) / count
	for i in count:
		var x := roundi(304 + i*(w+9))
		var s: Dictionary = field.casts[i]
		var box := Rect2(x,495,w,107)
		var left := field.remaining(s.id)
		var hover := box.has_point(mouse) and not modal.visible
		var can_pay: bool = s.cost <= field.hero.mp
		var tint := MUTED if s.rank == 0 else WHITE
		panel(box,PLATE if hover else PANEL, GOLD if hover else HAIR)
		var icon := skill_icon(s.id)
		var small := count > 4
		var ir := Rect2(x+10,502,32,32) if small else Rect2(x+12,508,42,42)
		draw_picture(icon,ir,Color.WHITE if s.rank>0 else Color("a6b3b4"))
		var key := hotkey(i)
		var kh := 42 if key.length()>1 else 28
		var label_x := x+53 if small else x+65
		if small:
			write(label_x,522,s.label,15 if s.label.length() <= 6 else 13,tint,w-58,HORIZONTAL_ALIGNMENT_LEFT,true)
		else:
			write(label_x,526,s.label,17,tint,w-68-kh-9,HORIZONTAL_ALIGNMENT_LEFT,true)
		var badge := Rect2(x+8,537,36 if s.passive else 32,21) if small else Rect2(x+w-kh-10,508,kh,25)
		panel(badge,DARK, WASH if not s.passive else HAIR)
		center(badge,key,14,GOLD if not s.passive else MUTED,true)
		var rank_count: int = Book.HEROES[field.code].skills[s.slot].mp.size() if s.slot >= 0 else maxi(1,s.rank)
		for j in rank_count:
			draw_rect(Rect2(label_x+j*11,540,8,4), GOLD if j < s.rank else HAIR)
		draw_line(Vector2(x+12,561),Vector2(x+w-12,561),HAIR)
		var status := "被动生效" if s.passive else ("已就绪" if can_pay else "缺蓝")
		if s.rank==0: status="未学习"
		elif left > 0: status="%.1f 秒" % left
		var data := "耗蓝 %d   冷却 %s" % [s.cost,str(float(s.cd)).trim_suffix(".0")]
		if s.passive and s.cost == 0: data = "被动"
		if small: data = "被动" if s.passive else "%d 蓝  %ss" % [s.cost,str(float(s.cd)).trim_suffix(".0")]
		write(x+10,587,data,13 if small else 14,BLUE,w-73)
		write(x+w-68,587,status,13 if small else 14,GREEN if left==0 and can_pay and s.rank>0 else MUTED,59,HORIZONTAL_ALIGNMENT_RIGHT)
		if left > 0:
			draw_rect(Rect2(x,598,w*minf(1,left/maxf(0.01,s.cd)),3),GOLD)
		buttons.append({"rect":box,"action":"skill","value":i})


func _summary() -> void:
	panel(Rect2(304,614,960,90),PANEL,HAIR)
	button(Rect2(319,626,100,29),"技能详情","panel","skills",false,14)
	var gear_label := "装备 (%d)" % field.hero.items.size() if not field.hero.items.is_empty() else "装备   F6"
	button(Rect2(319,660,100,29),gear_label,"panel","gear",not field.hero.items.is_empty(),14)
	var info := field.message if field.message != "" else "点技能或按快捷键施放，右键移动，左键选落点"
	if shortcut >= 0 and shortcut < field.casts.size() and field.casts[shortcut].tip != "":
		info = field.casts[shortcut].tip
	if toast_time > 0: info = toast
	var trial: Dictionary = field.state.get("trial",{})
	var verdict := ""
	if not trial.is_empty() and toast_time<=0 and shortcut<0:
		var c: Dictionary = Samples.CASES[trial.index]
		verdict = Samples.result(field)
		info = "%s   ·   原图%s   ·   %s" % [c.title,Samples.expectation(c),verdict]
	write(439,646,info,15,GREEN if verdict=="与样例一致" else WHITE,532)
	var sub := "靶子  %s   ·   护甲 %.2f   ·   魔抗 %d%%" % [field.dummy.name,field.armor(field.dummy),roundi(field.resistance(field.dummy)*100)]
	if field.state.has("last"):
		var e: Dictionary = field.state.last
		sub = "%s    出手 %.3f 秒    耗蓝 %d    命中 %d 次" % [e.name,e.delay,e.cost,field.hits]
	if not trial.is_empty():
		var c: Dictionary = Samples.CASES[trial.index]
		var keys: String = c.keys if classic else ""
		if not classic:
			for i in c.steps: keys += hotkey(i)+" "
		var suffix := "攻击 +%d" % field.stat(field.hero,"dmg") if c.has("attack") else "命中 %d 次" % field.hits
		var extra := "Esc 退出"
		if c.has("cast_time"):
			var timing := "–" if trial.delays.is_empty() else "%.3f" % trial.delays[-1]
			extra = "出手 %s / %.3f 秒" % [timing,c.cast_time]
		sub = "%s    耗蓝 %d / %d    %s    %s    F5 重试" % [keys,trial.spent,c.mana,suffix,extra]
	write(439,676,sub,14,MUTED,534)
	draw_line(Vector2(981,629), Vector2(981,689), HAIR)
	for i in 2:
		var x := 992 + i*131
		center(Rect2(x,625,129,24),"最近一击" if i==0 else "累计伤害",14,MUTED)
		center(Rect2(x,652,129,37),"%.2f" % (field.last_hit if i==0 else field.total),23,GOLD if i==0 else GREEN,true)
