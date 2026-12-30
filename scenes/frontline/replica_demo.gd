extends Node2D
## Visual auto-battle demo: Crystal Maiden vs Axe (Dota 1 6.83d).
## Open res://scenes/frontline/replica_demo.tscn and press F6. R restarts, Space pauses.
const Battle = preload("res://scenes/frontline/replica_battle.gd")

const BG := Color("0b141c")
const ARENA_BG := Color("13222d")
const LINE := Color("274152")
const TEXT := Color("d8e7ee")
const DIM := Color("8ba3b0")
const CM_COLOR := Color("69d2ff")
const AXE_COLOR := Color("ff7050")
const HP_COLOR := Color("e94f4f")
const MP_COLOR := Color("4f8fe9")
const EFFECT_COLORS := {
	"nova": Color("79d8ff"), "frost": Color("b8f0ff"), "field": Color("9ad9ff"),
	"call": Color("ffb45c"), "hunger": Color("d45cff"), "cull": Color("ff3b3b"),
	"helix": Color("ffae52"), "hit": Color("ffe6c0"), "death": Color("aaaaaa"),
}

var sim := Battle.new()
var paused := false
var start_level := 7
var _acc := 0.0


func _ready() -> void:
	sim.setup(start_level)


func _process(delta: float) -> void:
	if Input.is_key_pressed(KEY_R):
		sim.setup(start_level)
		paused = false
	if Input.is_key_pressed(KEY_SPACE):
		paused = not paused
	if not paused:
		_acc += minf(delta, 0.05)
		while _acc >= 1.0 / 60.0:
			sim.step(1.0 / 60.0)
			_acc -= 1.0 / 60.0
		sim.expire_effects(delta)
	queue_redraw()


func _draw() -> void:
	var vp := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vp), BG)
	draw_set_transform((vp - Vector2(960, 620)) * 0.5, 0.0, Vector2.ONE)
	draw_rect(sim.ARENA, ARENA_BG)
	draw_rect(sim.ARENA, LINE, false, 2.0)
	for x in range(80, 920, 80):
		draw_line(Vector2(x, 40), Vector2(x, 460), Color(0.16, 0.25, 0.31, 0.5), 1.0)
	for y in range(100, 460, 80):
		draw_line(Vector2(40, y), Vector2(920, y), Color(0.16, 0.25, 0.31, 0.5), 1.0)

	for fx in sim.effects:
		var col: Color = EFFECT_COLORS.get(fx.kind, Color.WHITE)
		var radius := 18.0
		match fx.kind:
			"nova", "frost", "field", "call", "helix": radius = 26.0 + 18.0 * clampf(fx.life, 0.0, 1.0)
			"death": radius = 30.0
		draw_circle(fx.pos, radius, Color(col.r, col.g, col.b, clampf(fx.life * 0.55, 0.05, 0.45)))
		draw_arc(fx.pos, radius, 0.0, TAU, 24, Color(col.r, col.g, col.b, 0.8), 2.0)

	for f in sim.fighters:
		var col := CM_COLOR if f.code == "Hjai" else AXE_COLOR
		var bar_y := -36.0 if int(f.team) == 0 else 22.0
		draw_circle(f.pos, 19.0, Color(col.r, col.g, col.b, 0.18))
		draw_circle(f.pos, 13.0, col)
		draw_arc(f.pos, 16.0, 0.0, TAU, 24, Color.WHITE if f.stun <= 0.0 else Color.YELLOW, 1.5)
		_bar(f.pos + Vector2(-34, bar_y), 68, 7, f.hp / f.max_hp, HP_COLOR)
		_bar(f.pos + Vector2(-34, bar_y + 10.0), 68, 5, f.mp / f.max_mp, MP_COLOR)
		var label_y := bar_y - 16.0 if int(f.team) == 0 else bar_y + 18.0
		_draw_string(f.name + "  Lv.%d" % f.level, f.pos + Vector2(-36, label_y), 13, TEXT)
		var status := ""
		if f.stun > 0.0: status += "眩晕 "
		if f.taunt > 0.0: status += "嘲讽 "
		if f.field_left > 0.0: status += "极寒领域 "
		if f.hunger > 0.0: status += "饥渴 "
		if status != "": _draw_string(status, f.pos + Vector2(-36, label_y + 15.0), 11, Color("ffd06b"))

	_draw_string("DOTA1 自动战斗演示 · 水晶室女 vs 斧王", Vector2(40, 12), 18, TEXT)
	_draw_string("空格 暂停/继续 · R 重开 · 模拟 %.1f 秒" % sim.time, Vector2(620, 15), 12, DIM)
	if sim.winner != "":
		_draw_string(sim.winner + " 获胜！", Vector2(390, 200), 30, Color("ffd166"))

	var lines: Array = sim.events.slice(maxi(0, sim.events.size() - 9))
	var y := 486.0
	_draw_string("战斗记录", Vector2(40, y), 14, Color("9ec5d8"))
	y += 24.0
	for ev in lines:
		_draw_string("%5.1fs  %s" % [ev.t, ev.text], Vector2(40, y), 12, DIM)
		y += 15.0


func _bar(pos: Vector2, width: float, height: float, ratio: float, color: Color) -> void:
	draw_rect(Rect2(pos, Vector2(width, height)), Color(0.05, 0.08, 0.11))
	draw_rect(Rect2(pos, Vector2(width * clampf(ratio, 0.0, 1.0), height)), color)


func _draw_string(text: String, pos: Vector2, size: int, color: Color) -> void:
	draw_string(ThemeDB.fallback_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
