extends "res://scenes/auto_battle/main.gd"
## Reuse the proven clock controls, input capture, cancellation and pinned viewport.
const Data = preload("res://scenes/team_battle/roster.gd")
const Company = preload("res://scenes/team_battle/company.gd")
const TeamBattle = preload("res://scenes/team_battle/battle.gd")
const TeamBoard = preload("res://scenes/team_battle/board.gd")
const TeamHud = preload("res://scenes/team_battle/hud.gd")
const Report = preload("res://scenes/team_battle/report.gd")
var army := Company.new()
var hero := "ranger"
var rival := "mage"
var size_choice := 3
var level_choice := 1
var selected_recruit := -1
var current := {}
var previous := {}
var serial_number := 0
var confirm_clear := false
var starting_setup := {}
var hero_picked := false
var rival_picked := false

func _init() -> void:
	board.free()
	hud.free()
	board = TeamBoard.new()
	hud = TeamHud.new()
	battle = TeamBattle.new()

func _ready() -> void:
	column_capacity = Company.CAPACITY
	super._ready()
	get_window().title = "烬林 · 领军演武"

func _preset(_full: bool) -> void:
	book = Data.catalogue(level_choice)
	army.configure(hero,size_choice,level_choice,rival)
	_select()

func _select() -> void:
	_end_drag()
	_clear_pick()
	phase = "choose"
	help_open = false
	paused = false
	hovered = NONE
	toast_time = 0

func _muster() -> void:
	var old_key := army.signature()
	army.configure(hero,size_choice,level_choice,rival)
	if old_key != army.signature():
		current = {}
		previous = {}
		serial_number = 0
		scroll = 0
	book = Data.catalogue(army.level)
	legion = army.limit == 10
	_camp()

func _camp() -> void:
	_end_drag()
	_clear_pick()
	paused = false
	help_open = false
	toast_time = 0
	phase = "camp"
	selected_recruit = -1
	hovered = NONE
	confirm_clear = false

func _edit() -> void:
	if not army.full():
		_camp()
		_note("还需招募 %d 人" % (army.limit-1-army.recruited()))
		return
	_end_drag()
	phase = "edit"
	focus_id = -1
	paused = false
	settled_us = -1
	history.clear()
	log_scroll = 0
	toast_time = 0
	_clear_pick()
	formation = army.formation()
	(battle as TeamBattle).setup(formation,true,army.level,army.slots,book)
	_update_rows()

func start() -> void:
	if phase not in ["edit","result"] or not army.full(): return
	super.start()

func _record(events: Array) -> void:
	var playing := phase == "fight"
	super._record(events)
	if playing and phase == "result":
		previous = current
		current = Report.collect(battle,army,history)
		serial_number += 1

func _place(dest: Vector2i) -> void:
	if army.move(source,dest):
		sound("move")
		_edit()
	else: _clear_pick()

func _remove(cell: Vector2i) -> void:
	var id := army.at(cell)
	if id == 0:
		_note("英雄必须随队出战")
	elif army.remove(id):
		_camp()
		_note("已撤下士兵，补招后可返回原位")

func offscreen_ally() -> Dictionary:
	if phase != "fight" or drag_id >= 0 or max_scroll() == 0: return {}
	var due := Battle.LIMIT_US+1
	var best := {}
	for u in battle.units:
		if u.team != 0 or u.hp <= 0 or u.row in visible_rows: continue
		var hit: Dictionary = battle.danger(u)
		if not hit.is_empty() and hit.time_us < due:
			best = u
			due = hit.time_us
	return super.offscreen_ally() if best.is_empty() else best

func most_urgent() -> Dictionary:
	var best := {}
	var due := Battle.LIMIT_US+1
	for u in battle.units:
		if u.team != 0 or u.hp <= 0: continue
		var hit: Dictionary = battle.danger(u)
		if not hit.is_empty() and hit.time_us < due:
			best = u
			due = hit.time_us
	return best

func _locate() -> void:
	var target := offscreen_ally()
	if target.is_empty(): target = most_urgent()
	if target.is_empty(): return
	if phase == "fight": paused = true
	else: _clear_pick()
	scroll = clampi(target.row-1,0,max_scroll())
	_update_rows()
	focus_id = target.id
	sound("move")

func _reset_plan() -> void:
	if current.is_empty(): army.restore(starting_setup)
	else: army.restore(current.setup)
	hero = army.roster[0]
	scroll = 0
	_edit()

func _pick_recruit(kind: String) -> void:
	if selected_recruit > 0:
		army.replace(selected_recruit,kind)
		selected_recruit = -1
	elif not army.hire(kind):
		_note("已满员，先点下方士兵再选兵种替换")
		return
	sound("move")

func _camp_key(key: String) -> void:
	if key != "clear":
		confirm_clear = false
		toast_time = 0
	if key.begins_with("hire_"):
		_pick_recruit(key.trim_prefix("hire_"))
	elif key.begins_with("slot_"):
		var id := key.trim_prefix("slot_").to_int()
		if army.roster[id] != "":
			selected_recruit = -1 if id == selected_recruit else id
			sound("move")
	elif key.begins_with("less_"):
		var id := army.roster.rfind(key.trim_prefix("less_"))
		if army.remove(id):
			selected_recruit = -1
			sound("move")
	elif key == "clear":
		if not confirm_clear:
			confirm_clear = true
			_note("再点一次，撤下全体士兵")
			return
		for i in range(1,army.limit): army.remove(i)
		army.arrange()
		selected_recruit = -1
		confirm_clear = false
		toast_time = 0
	elif key == "fill":
		army.fill()
		selected_recruit = -1
		sound("move")
	elif key == "deploy":
		if army.full(): starting_setup = army.snapshot()
		_edit()
	elif key == "choose":
		_select()

func _button(key: String) -> void:
	if key in ["sound","speed","help"]:
		super._button(key)
		return
	if help_open: return
	if phase == "choose":
		if key in Data.HEROES:
			hero = key
			hero_picked = true
		elif key in ["small","legion"]:
			var next := 3 if key == "small" else 10
			if size_choice != next:
				size_choice = next
				if not hero_picked: hero = "ranger" if next == 3 else "mage"
				if not rival_picked: rival = "mage" if next == 3 else "vanguard"
		elif key == "rank":
			level_choice = Data.LEVELS[(Data.LEVELS.find(level_choice)+1)%Data.LEVELS.size()]
		elif key == "enemy":
			rival_picked = true
			rival = Data.HEROES[(Data.HEROES.find(rival)+1)%Data.HEROES.size()]
		elif key == "muster": _muster()
		sound("move")
		return
	if phase == "camp":
		_camp_key(key)
		return
	match key:
		"camp": _camp()
		"choose": _select()
		"reset": _reset_plan()
		"arrange":
			army.arrange()
			_edit()
		_: super._button(key)

func _key(code: Key) -> void:
	if drag_id >= 0 or help_open:
		super._key(code)
		return
	if code == KEY_M:
		_button("sound")
		return
	if code in [KEY_F1,KEY_SLASH]:
		_button("help")
		return
	if phase == "choose":
		match code:
			KEY_SPACE, KEY_ENTER: _button("muster")
			KEY_1, KEY_2, KEY_3: _button(Data.HEROES[code-KEY_1])
			KEY_LEFT, KEY_RIGHT:
				_button(Data.HEROES[posmod(Data.HEROES.find(hero)+(1 if code == KEY_RIGHT else -1),3)])
		return
	if phase == "camp":
		match code:
			KEY_ESCAPE:
				if selected_recruit >= 0: selected_recruit = -1
				else: _select()
			KEY_1, KEY_2, KEY_3: _pick_recruit(Data.TROOPS[code-KEY_1])
			KEY_SPACE, KEY_ENTER: _button("deploy" if army.full() else "fill")
			KEY_DELETE:
				if army.remove(selected_recruit): selected_recruit = -1
		return
	if phase == "edit" and code == KEY_ESCAPE and chosen.is_empty() and destination == NONE:
		_camp()
		return
	if code == KEY_ENTER:
		_button("pause" if phase == "fight" else "go")
		return
	super._key(code)

func _input(e: InputEvent) -> void:
	if e is InputEventKey or phase not in ["choose","camp"]:
		super._input(e)
		return
	if not (e is InputEventMouseMotion or e is InputEventMouseButton): return
	cursor = e.position
	var key: String = hud.button_at(cursor)
	Input.set_default_cursor_shape(Input.CURSOR_ARROW if key.is_empty() else Input.CURSOR_POINTING_HAND)
	if not e is InputEventMouseButton or not e.pressed or e.canceled: return
	if e.button_index == MOUSE_BUTTON_RIGHT:
		if help_open: help_open = false
		elif phase == "camp":
			if key.begins_with("slot_"): army.remove(key.trim_prefix("slot_").to_int())
			selected_recruit = -1
			confirm_clear = false
	elif e.button_index == MOUSE_BUTTON_LEFT and not key.is_empty(): _button(key)
