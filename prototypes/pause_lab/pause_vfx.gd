extends RefCounted
## Dedicated 30-skill VFX renderer for the Pause Lab prototype.
## Strictly clock-driven (freezes cleanly during tactical pause, zero RNG/logic impact).

const R = preload("res://scenes/rpg/survival/rogue_book.gd")
const CircularSlash = preload("res://Sprites/FX/SlashFx/CircularSlash/SpriteSheet.png")
const ThunderSheet = preload("res://Sprites/FX/Elemental/Thunder/SpriteSheet.png")
const WaterSheet = preload("res://Sprites/FX/Elemental/Water/SpriteSheet.png")
const SmokeCircle = preload("res://Sprites/FX/Smoke/SmokeCircular/SpriteSheet.png")

const CRIMSON := Color("ff4d3d")
const BLOOD := Color("d91e2a")
const GOLD := Color("ffd46b")
const AQUA := Color("6ef7ff")
const BOLT_BLUE := Color("7ecbff")
const LIME := Color("a5ff6b")
const LILAC := Color("d59cff")
const WATER := Color("48c9ff")
const ORANGE := Color("ff9447")

var bursts: Array[Dictionary] = []


func clear() -> void:
	bursts.clear()


func advance(clock: float) -> void:
	for i in range(bursts.size() - 1, -1, -1):
		if clock - bursts[i].at >= bursts[i].dur:
			bursts.remove_at(i)


func on_cue(b, kind: String, pos: Vector2, to: Vector2, value: float) -> bool:
	var dur := 0.0
	match kind:
		"helix": dur = 0.44
		"call": dur = 0.55
		"blink": dur = 0.42
		"cull_kill": dur = 0.65
		"cull_hit": dur = 0.36
		"headshot": dur = 0.35
		"bond_pulse": dur = 0.28
		"arc_bolt": dur = 0.26
		"static_field": dur = 0.40
		"static_spark": dur = 0.26
		"seal": dur = 0.48
		"storm_hit": dur = 0.45
		"cask_hit": dur = 0.42
		"vacuum": dur = 0.52
		"gush": dur = 0.42
		"polarity": dur = 0.58
		"wolves": dur = 0.50
		"bloodlust", "trance", "angel": dur = 0.55
		"ward_pulse": dur = 0.65
		_: return false
	if b.visible_at(pos) or b.visible_at(to):
		bursts.append({"kind": kind, "pos": pos, "from": to, "size": value, "at": b.clock, "dur": dur})
	return true


func draw_ground(f) -> void:
	var now: float = f.b.clock
	# Persistent auras & range circles under units
	for u: Dictionary in f._units:
		if u.hp <= 0:
			continue
		var p: Vector2 = u.pos
		if u.id <= 0:
			var buffs: Dictionary = u.get("boons", {})
			if buffs.has(R.CALL):
				f.draw_circle(p, 30.0, Color(CRIMSON, 0.16))
				f.draw_arc(p, 30.0, now * 3.0, now * 3.0 + TAU * 0.75, 24, CRIMSON, 2.2)
			if buffs.has(R.BLOODLUST):
				f.draw_circle(p, 26.0 + sin(now * 8.0) * 2.0, Color(CRIMSON, 0.18))
				f.draw_circle(p, 28.0, Color("ff6542", 0.75), false, 2.0)
			if buffs.has(R.TRANCE):
				for k in 2:
					var ang := now * 7.0 + k * PI
					f.draw_arc(p, 31.0, ang, ang + 1.8, 18, GOLD, 2.6)
					f.draw_arc(p, 25.0, -ang, -ang + 1.5, 16, CRIMSON, 2.0)
			if buffs.has(R.CULL):
				f.draw_arc(p, 27.0, now * 6.0, now * 6.0 + 2.2, 16, GOLD, 2.2)
			if u.get("fervor", 0) > 0:
				var stacks: int = u.fervor
				for s in stacks:
					var a := now * (3.0 + stacks * 1.2) + s * TAU / float(stacks)
					var orb := p + Vector2(cos(a) * 24.0, sin(a) * 12.0 - 16.0)
					f.draw_circle(orb, 3.8, Color(ORANGE, 0.85))
					f.draw_circle(orb, 1.8, Color.WHITE)
			if u.get("kind", "") == "ward":
				var wr: float = 500.0 * R.SCALE
				f.draw_circle(p, wr, Color(LIME, 0.06))
				f.draw_circle(p, wr, Color(LIME, 0.45), false, 1.6)
				var pulse_t := fposmod(now, 1.0)
				f.draw_circle(p, wr * pulse_t, Color(LIME, (1.0 - pulse_t) * 0.35), false, 2.0)
			elif u.get("kind", "") == "infernal":
				var ir: float = 325.0 * R.SCALE
				f.draw_circle(p, ir, Color(LIME, 0.08))
				f.draw_circle(p, ir, Color("9cff4f", 0.55), false, 1.8)
			# Assassinate red crosshair & laser on locked enemy during cast windup
			if u.cast != "" and u.get("action", -1) == R.ASSASSINATE and u.cast_id > 0:
				var target: Dictionary = f.b.enemy(u.cast_id)
				if not target.is_empty() and target.hp > 0:
					var ct := clampf(1.0 - u.cast_left / maxf(0.01, u.cast_time), 0.0, 1.0)
					var tp: Vector2 = target.pos + Vector2(0, -22)
					f.draw_dashed_line(p + Vector2(0, -20), tp, Color(CRIMSON, 0.35 + 0.55 * ct), 1.8, 6.0)
					var cr := lerpf(32.0, 11.0, ct)
					f.draw_circle(tp, cr, Color(CRIMSON, 0.9), false, 2.0)
					for axis in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
						f.draw_line(tp + axis * (cr - 4), tp + axis * (cr + 7), CRIMSON, 2.2)
		else:
			if u.get("gush_until", 0.0) > now:
				f.draw_circle(p, 24.0, Color(WATER, 0.20))
				f.draw_arc(p, 24.0, now * 4.0, now * 4.0 + 4.0, 18, WATER, 2.2)
			if u.get("sealed_until", 0.0) > now:
				f.draw_circle(p, 25.0, Color(LILAC, 0.16))
				for k in 3:
					var a := now * 2.5 + k * TAU / 3.0
					var p1 := p + Vector2.from_angle(a) * 23.0
					var p2 := p + Vector2.from_angle(a + TAU / 3.0) * 23.0
					f.draw_line(p1, p2, Color(LILAC, 0.78), 1.6)
			if u.get("dazed_until", 0.0) > now:
				f.draw_circle(p, 20.0, Color(GOLD, 0.65), false, 1.6)


func draw_over(f) -> void:
	var now: float = f.b.clock
	for fx in bursts:
		var t := clampf((now - fx.at) / fx.dur, 0.0, 1.0)
		var p: Vector2 = fx.pos
		var from_p: Vector2 = fx.from
		var r: float = fx.size if fx.size > 0.0 else 70.0
		match fx.kind:
			"helix":
				# UNMISTAKABLE RAZOR-SHARP AXE COUNTER HELIX:
				# Multi-layer tapered crimson & molten-gold spinning axe blade ribbons + sparks
				var spin := t * TAU * 2.7
				f.draw_circle(p, r, Color(BLOOD, (1.0 - t) * 0.18))
				f.draw_circle(p, r, Color("ff9e70", (1.0 - t) * 0.85), false, 2.2)
				for blade in 2:
					var base_a := spin + blade * PI
					var outer := PackedVector2Array()
					var inner := PackedVector2Array()
					for seg in 17:
						var frac := seg / 16.0
						var a := base_a - frac * 2.45
						var thick := sin(frac * PI) * r * 0.28 * (1.0 - t * 0.3)
						outer.append(p + Vector2.from_angle(a) * (r * 0.98))
						inner.append(p + Vector2.from_angle(a) * (r * 0.98 - thick))
					inner.reverse()
					var ribbon := outer + inner
					f.draw_colored_polygon(ribbon, Color(CRIMSON if blade == 0 else ORANGE, (1.0 - t) * 0.84))
					f.draw_arc(p, r * 0.98, base_a - 2.1, base_a, 18, Color("fff3c8", 1.0 - t), 3.2)
				f.draw_arc(p, r * 0.60, -spin * 1.3, -spin * 1.3 + 2.4, 18, Color(GOLD, (1.0 - t) * 0.85), 2.5)
				for i in 8:
					var dir := Vector2.from_angle(spin * 0.6 + i * TAU / 8.0)
					var s0 := p + dir * (r * 0.55)
					var s1 := p + dir * (r * (0.78 + 0.34 * t))
					f.draw_line(s0, s1, Color(GOLD, 1.0 - t), 2.4)
				if t < 0.85:
					f._text(p + Vector2(0, -48 - 18.0 * t), "反击螺旋!", Color(GOLD, 1.0 - t / 0.85), 14)
			"call":
				var cr := r * (0.20 + 0.85 * t)
				f.draw_circle(p, cr, Color(CRIMSON, (1.0 - t) * 0.22))
				f.draw_circle(p, cr, Color(CRIMSON, 1.0 - t), false, 4.0)
				f.draw_circle(p, cr * 0.72, Color(GOLD, (1.0 - t) * 0.9), false, 2.2)
				if t < 0.75:
					f._text(p + Vector2(0, -52 - 14.0 * t), "怒吼嘲讽!", Color(CRIMSON, 1.0 - t / 0.75), 14)
			"blink":
				f.draw_line(from_p + Vector2(0, -18), p + Vector2(0, -18), Color(AQUA, (1.0 - t) * 0.75), 3.0)
				f.draw_circle(from_p + Vector2(0, -18), 22.0 * (1.0 - t), Color(LILAC, (1.0 - t) * 0.8), false, 2.5)
				f.draw_circle(p + Vector2(0, -18), 8.0 + 34.0 * t, Color(AQUA, 1.0 - t), false, 3.0)
				f.draw_circle(p + Vector2(0, -18), 20.0 * (1.0 - t), Color(LILAC, (1.0 - t) * 0.45))
			"cull_kill":
				# Dramatic vertical crimson guillotine flash + expanding blood shockwave
				var top := p + Vector2(0, -180 * (1.0 - t * 0.3))
				f.draw_line(top, p, Color(BLOOD, (1.0 - t) * 0.9), 20.0 * (1.0 - t * 0.5))
				f.draw_line(top, p, Color("fff4d4", 1.0 - t), 6.0 * (1.0 - t * 0.5))
				f.draw_circle(p, 18.0 + 95.0 * t, Color(BLOOD, (1.0 - t) * 0.35))
				f.draw_circle(p, 18.0 + 95.0 * t, Color(GOLD, 1.0 - t), false, 3.5)
				f._text(p + Vector2(0, -64 - 24.0 * t), "淘汰斩杀! 冷却重置", Color(GOLD, 1.0 - t), 16)
			"cull_hit":
				var a := p + Vector2(-26, -34)
				var b := p + Vector2(26, 6)
				f.draw_line(a, b, Color(CRIMSON, 1.0 - t), 7.0)
				f.draw_line(a, b, Color.WHITE, 2.5)
			"headshot":
				var hp := p + Vector2(0, -34)
				var sz := 6.0 + 14.0 * (1.0 - t)
				f.draw_line(hp - Vector2(sz, 0), hp + Vector2(sz, 0), Color(GOLD, 1.0 - t), 2.8)
				f.draw_line(hp - Vector2(0, sz), hp + Vector2(0, sz), Color(GOLD, 1.0 - t), 2.8)
				f.draw_circle(hp, 4.0 * (1.0 - t), Color.WHITE)
				f._text(hp + Vector2(0, -14 - 12.0 * t), "爆头!", Color(GOLD, 1.0 - t), 12)
			"bond_pulse":
				var cur := from_p.lerp(p, t) + Vector2(0, -14)
				f.draw_line(from_p + Vector2(0, -14), p + Vector2(0, -14), Color(ORANGE, (1.0 - t) * 0.55), 2.2)
				f.draw_circle(cur, 6.0, Color(ORANGE, 1.0 - t * 0.5))
				f.draw_circle(cur, 3.0, Color.WHITE)
			"arc_bolt":
				var start := from_p + Vector2(0, -20)
				var end := p + Vector2(0, -20)
				var pts := PackedVector2Array([start])
				for j in range(1, 9):
					var jitter := Vector2(sin(j * 17.3 + fx.at * 23.0), cos(j * 9.7 + fx.at * 19.0)) * 11.0
					pts.append(start.lerp(end, j / 9.0) + jitter)
				pts.append(end)
				f.draw_polyline(pts, Color(BOLT_BLUE, (1.0 - t) * 0.85), 7.5)
				f.draw_polyline(pts, Color.WHITE, 2.5)
				f.draw_circle(end, 12.0 * (1.0 - t), Color(AQUA, 1.0 - t), false, 2.0)
			"static_field":
				var sr := r * (0.15 + 0.85 * t)
				f.draw_circle(p, sr, Color(AQUA, (1.0 - t) * 0.55), false, 2.8)
				f.draw_circle(p, sr * 0.82, Color(BOLT_BLUE, (1.0 - t) * 0.35), false, 1.5)
			"static_spark":
				var sp := p + Vector2(0, -22)
				f.draw_circle(sp, 6.0 + 14.0 * t, Color(AQUA, 1.0 - t), false, 2.5)
				for i in 4:
					var d := Vector2.from_angle(i * PI * 0.5 + 0.4)
					f.draw_line(sp + d * 4.0, sp + d * (14.0 + 6.0 * t), Color.WHITE, 1.8)
			"seal":
				f.draw_circle(p, 28.0 * (1.2 - 0.3 * t), Color(LILAC, (1.0 - t) * 0.35))
				f.draw_circle(p, 32.0 * (1.0 - 0.2 * t), Color(LILAC, 1.0 - t), false, 3.0)
			"storm_hit":
				var tf := clampi(int(t * 7.0), 0, 6)
				var fw := ThunderSheet.get_width() / 7.0
				var fh := float(ThunderSheet.get_height())
				f.draw_circle(p, r * (0.4 + 0.6 * t), Color(BOLT_BLUE, (1.0 - t) * 0.30))
				f.draw_circle(p, r, Color(AQUA, 1.0 - t), false, 3.0)
				f.draw_texture_rect_region(
					ThunderSheet,
					Rect2(p - Vector2(r * 0.8, r * 1.1), Vector2(r * 1.6, r * 1.6)),
					Rect2(tf * fw, 0, fw, fh),
					Color(1, 1, 1, 1.0 - t * 0.6)
				)
			"cask_hit":
				f.draw_circle(p + Vector2(0, -18), 10.0 + 28.0 * t, Color(LIME, (1.0 - t) * 0.45))
				f.draw_circle(p + Vector2(0, -18), 14.0 + 30.0 * t, Color(LILAC, 1.0 - t), false, 2.5)
			"vacuum":
				var vr := r * (1.0 - 0.72 * t)
				f.draw_circle(p, vr, Color(LILAC, (1.0 - t) * 0.22))
				for i in 4:
					var a := t * TAU * 2.0 + i * PI * 0.5
					f.draw_arc(p, vr, a, a + 1.1, 14, Color(LILAC, 1.0 - t * 0.5), 3.0)
					var outer := p + Vector2.from_angle(a) * r
					f.draw_line(outer.lerp(p, t), outer.lerp(p, minf(1.0, t + 0.25)), Color(AQUA, 1.0 - t), 2.0)
			"gush":
				var wave_p := from_p.lerp(p, minf(1.0, t * 1.6))
				var dir := from_p.direction_to(p)
				var perp := dir.orthogonal()
				f.draw_line(from_p, wave_p, Color(WATER, (1.0 - t) * 0.65), 14.0 * (1.0 - t * 0.4))
				f.draw_line(wave_p - perp * 22.0, wave_p + perp * 22.0, Color.WHITE, 3.0 * (1.0 - t))
				var wf := clampi(int(t * 7.0), 0, 6)
				var fw := WaterSheet.get_width() / 7.0
				var fh := float(WaterSheet.get_height())
				f.draw_texture_rect_region(
					WaterSheet,
					Rect2(p - Vector2(36, 48), Vector2(72, 72)),
					Rect2(wf * fw, 0, fw, fh),
					Color(1, 1, 1, 1.0 - t * 0.6)
				)
			"polarity":
				var collapse := t < 0.35
				var pr := r * (1.0 - t / 0.35 * 0.75) if collapse else r * (0.25 + (t - 0.35) / 0.65 * 0.85)
				var col := AQUA if collapse else LILAC
				f.draw_circle(p, pr, Color(col, (1.0 - t) * 0.28))
				f.draw_circle(p, pr, Color.WHITE if collapse else Color(col, 1.0 - t), false, 4.0)
				for i in 12:
					var d := Vector2.from_angle(i * TAU / 12.0 + t * 2.0)
					f.draw_line(p + d * (pr * 0.4), p + d * pr, Color(AQUA, 1.0 - t), 2.0)
			"wolves":
				var sf := clampi(int(t * 6.0), 0, 5)
				var fw := SmokeCircle.get_width() / 6.0
				var fh := float(SmokeCircle.get_height())
				f.draw_texture_rect_region(
					SmokeCircle,
					Rect2(p - Vector2(44, 44), Vector2(88, 88)),
					Rect2(sf * fw, 0, fw, fh),
					Color(0.85, 1.0, 0.9, 1.0 - t)
				)
			"bloodlust", "trance", "angel":
				var tint := CRIMSON if fx.kind == "bloodlust" else GOLD
				f.draw_line(p, p + Vector2(0, -110 * (1.0 - t * 0.4)), Color(tint, (1.0 - t) * 0.85), 10.0 * (1.0 - t))
				f.draw_circle(p, 14.0 + 38.0 * t, Color(tint, 1.0 - t), false, 3.0)
			"ward_pulse":
				f.draw_circle(p, r * t, Color(LIME, (1.0 - t) * 0.55), false, 2.5)
