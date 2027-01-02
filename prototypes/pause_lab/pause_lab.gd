extends "res://scenes/rpg/survival/main.gd"
## Isolated Demo Scene 2: Full Tactical Pause Interactive Sandbox.
## Reuses the real Survival engine with 3 Lv.16 max-skill/max-item heroes and
## dense interactive objects, plus live toggles for all Pause design choices.

const PauseBattle = preload("res://prototypes/pause_lab/pause_battle.gd")
const PauseField = preload("res://prototypes/pause_lab/pause_field.gd")
const PauseHud = preload("res://prototypes/pause_lab/pause_hud.gd")
const PauseOrders = preload("res://prototypes/pause_lab/pause_orders.gd")
const REPAUSE_COOLDOWN := 1.0

var repause_cd_enabled := true # true = 3A (1.0s combat cooldown); false = 3B (unlimited)
var repause_cd_left := 0.0


func _configure_views() -> void:
	modes = ["survival"]
	field = PauseField.new()
	hud = PauseHud.new()


func _ready() -> void:
	record_path = "" # Never touch player save records from demo sandbox
	super()
	get_window().title = "战术暂停机制全功能 DEMO (三人满技能满物品 · 隔离场景)"


func _new_battle(_mode: String, _size: int):
	return PauseBattle.new(683)


func _opening_hint(_mode: String) -> String:
	return "按空格/P 暂停布令 · F1~F3 满技能满物品 · 右侧演练敌群/可汗眩晕/斩杀靶 · 左侧宝箱/散件/篝火 · 顶部随时切规则!"


func start_run(_mode: String, _size: int) -> void:
	super("survival", 3)
	# Install enhanced PauseOrders
	var orders := PauseOrders.new()
	orders.accepted.connect(_acknowledge)
	_queue = orders
	battle.command_queue = _queue
	repause_cd_left = 0.0
	# Skip departure menu and jump straight into the live interactive sandbox!
	panel = ""
	_choose([0, 1, 2])
	_focus()
	_following = false
	_notify(_opening_hint("survival"))
	_render(0.0)


func _process(dt: float) -> void:
	var before_clock: float = battle.clock if battle != null else 0.0
	super(dt)
	if battle != null and not tactical_pause and panel.is_empty() and not gear.visible:
		var delta_sim: float = maxf(0.0, battle.clock - before_clock)
		if delta_sim > 0.0 and repause_cd_left > 0.0:
			repause_cd_left = maxf(0.0, repause_cd_left - delta_sim)


func _prime(slot: int) -> void:
	# Allow aiming a skill during tactical pause even while the hero is stunned
	# so the user can pre-queue post-stun escapes / counter-casts!
	if tactical_pause and battle != null and battle.hero.stun > 0.0:
		var saved: float = battle.hero.stun
		battle.hero.stun = 0.0
		super(slot)
		battle.hero.stun = saved
		return
	super(slot)


func _action(action: Array) -> void:
	if action.is_empty():
		return
	match action[0]:
		"lab_potion_mode":
			var ord := _queue as PauseOrders
			ord.instant_potion_on_pause = not ord.instant_potion_on_pause
			ord._potions.clear()
			_notify("药剂模式已切为：%s" % ("2B 暂停内立刻回血" if ord.instant_potion_on_pause else "2A 预回复预览 · 解停首帧生效"))
			hud.queue_redraw()
			return
		"lab_repause_mode":
			repause_cd_enabled = not repause_cd_enabled
			repause_cd_left = 0.0
			_notify("再暂停规则已切为：%s" % ("3A 交战解停后 1.0 秒冷却" if repause_cd_enabled else "3B 随时无冷却自由再暂停"))
			hud.queue_redraw()
			return
		"lab_collision":
			battle.disable_unit_collision = not battle.disable_unit_collision
			_notify("单位间碰撞推挤：%s" % ("已关闭（自由穿行）" if battle.disable_unit_collision else "已开启（原版推挤）"))
			hud.queue_redraw()
			return
		"lab_stun_f1":
			battle.debug_stun_axe()
			_render(0.0)
			return
		"lab_half_hp":
			battle.debug_half_hp()
			_render(0.0)
			return
		"lab_helix":
			battle.trigger_demo_helix()
			_render(0.0)
			return
		"lab_reset":
			start_run("survival", 3)
			return
		"tactical_pause":
			if not tactical_pause and repause_cd_enabled and battle.in_combat and repause_cd_left > 0.0:
				_notify("[3A 交战再停冷却] 还需 %.1f 秒可再次暂停（脱战或切 3B 不限）" % repause_cd_left)
				return
			var was_paused := tactical_pause
			super(action)
			if was_paused and not tactical_pause and repause_cd_enabled and battle.in_combat:
				repause_cd_left = REPAUSE_COOLDOWN
			return
	super(action)
