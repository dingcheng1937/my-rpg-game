extends RefCounted
## Production 30-skill VFX renderer for Axe Squad 6.83d.
## Clock-driven snapshot renderer: freezes cleanly during pause, zero RNG/logic impact.

const R = preload("res://scenes/rpg/survival/rogue_book.gd")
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
		_: return false
	if b.visible_at(pos) or b.visible_at(to):
		bursts.append({"kind": kind, "pos": pos, "from": to, "size": value, "at": b.clock, "dur": dur})
	return true


func draw_ground(f) -> void:
	var now: float = f.b.clock
	var inv_z: float = 1.0 / maxf(1.0, f.scale.x)
	for u: Dictionary in f._units:
		if u.hp <= 0:
			continue
		var p: Vector2 = u.pos
		if u.id <= 0:
			var buffs: Dictionary = u.get("boons", {})
			if buffs.has(R.CALL):
				f.draw_circle(p, 26.0 * inv_z, Color(CRIMSON, 0.16))
				f.draw_arc(p, 26.0 * inv_z, now * 3.0, now * 3.0 + TAU * 0.75, 24, CRIMSON, 2.0 * inv_z)
			if buffs.has(R.BLOODLUST):
				f.draw_circle(p, (24.0 + sin(now * 8.0) * 2.0) * inv_z, Color(CRIMSON, 0.18))
				f.draw_circle(p, 25.0 * inv_z, Color("ff6542", 0.75), false, 1.8 * inv_z)
			if buffs.has(R.TRANCE):
				for k in 2:
					var ang := now * 7.0 + k * PI
					f.draw_arc(p, 28.0 * inv_z, ang, ang + 1.8, 18, GOLD, 2.4 * inv_z)
					f.draw_arc(p, 22.0 * inv_z, -ang, -ang + 1.5, 16, CRIMSON, 1.8 * inv_z)
			if buffs.has(R.CULL):
				f.draw_arc(p, 25.0 * inv_z, now * 6.0, now * 6.0 + 2.2, 16, GOLD, 2.0 * inv_z)
			if u.get("fervor", 0) > 0:
				var stacks: int = u.fervor
				for s in stacks:
					var a := now * (3.0 + stacks * 1.2) + s * TAU / float(stacks)
					var orb := p + Vector2(cos(a) * 20.0, sin(a) * 10.0 - 14.0) * inv_z
					f.draw_circle(orb, 3.4 * inv_z, Color(ORANGE, 0.85))
					f.draw_circle(orb, 1.6 * inv_z, Color.WHITE)
			if u.get("kind", "") == "ward":
				var wr: float = R.rows()[R.WARD].radius
				f.draw_circle(p, wr, Color(LIME, 0.06))
				f.draw_circle(p, wr, Color(LIME, 0.48), false, 1.5 * inv_z)
				var pulse_t := fposmod(now, 1.0)
				f.draw_circle(p, wr * pulse_t, Color(LIME, (1.0 - pulse_t) * 0.35), false, 1.8 * inv_z)
			elif u.get("kind", "") == "infernal":
				var ir: float = 325.0 * R.SCALE
				f.draw_circle(p, ir, Color(LIME, 0.08))
				f.draw_circle(p, ir, Color("9cff4f", 0.55), false, 1.6 * inv_z)
			if u.cast != "" and u.get("action", -1) == R.ASSASSINATE and u.cast_id > 0:
				var target: Dictionary = f.b.enemy(u.cast_id)
				if not target.is_empty() and target.hp > 0:
					var ct := clampf(1.0 - u.cast_left / maxf(0.01, u.cast_time), 0.0, 1.0)
					var tp: Vector2 = target.pos + Vector2(0, -18.0 * inv_z)
					f.draw_dashed_line(p + Vector2(0, -16.0 * inv_z), tp, Color(CRIMSON, 0.35 + 0.55 * ct), 1.6 * inv_z, 5.0 * inv_z)
					var cr := lerpf(28.0, 10.0, ct) * inv_z
					f.draw_circle(tp, cr, Color(CRIMSON, 0.9), false, 1.8 * inv_z)
					for axis in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
						f.draw_line(tp + axis * (cr - 3.0 * inv_z), tp + axis * (cr + 6.0 * inv_z), CRIMSON, 2.0 * inv_z)
		else:
			if u.get("gush_until", 0.0) > now:
				f.draw_circle(p, 21.0 * inv_z, Color(WATER, 0.20))
				f.draw_arc(p, 21.0 * inv_z, now * 4.0, now * 4.0 + 4.0, 18, WATER, 2.0 * inv_z)
			if u.get("sealed_until", 0.0) > now:
				f.draw_circle(p, 22.0 * inv_z, Color(LILAC, 0.16))
				for k in 3:
					var a := now * 2.5 + k * TAU / 3.0
					var p1 := p + Vector2.from_angle(a) * (20.0 * inv_z)
					var p2 := p + Vector2.from_angle(a + TAU / 3.0) * (20.0 * inv_z)
					f.draw_line(p1, p2, Color(LILAC, 0.78), 1.4 * inv_z)
			if u.get("dazed_until", 0.0) > now:
				f.draw_circle(p, 18.0 * inv_z, Color(GOLD, 0.65), false, 1.4 * inv_z)


func draw_over(f) -> void:
	var now: float = f.b.clock
	var inv_z: float = 1.0 / maxf(1.0, f.scale.x)
	for fx in bursts:
		var t := clampf((now - fx.at) / fx.dur, 0.0, 1.0)
		var p: Vector2 = fx.pos
		var from_p: Vector2 = fx.from
		var r: float = fx.size if fx.size > 0.0 else 70.0
		match fx.kind:
			"helix":
				var spin := t * TAU * 2.7
				f.draw_circle(p, r, Color(BLOOD, (1.0 - t) * 0.18))
				f.draw_circle(p, r, Color("ff9e70", (1.0 - t) * 0.85), false, 2.0 * inv_z)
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
					f.draw_arc(p, r * 0.98, base_a - 2.1, base_a, 18, Color("fff3c8", 1.0 - t), 2.8 * inv_z)
				f.draw_arc(p, r * 0.60, -spin * 1.3, -spin * 1.3 + 2.4, 18, Color(GOLD, (1.0 - t) * 0.85), 2.2 * inv_z)
				for i in 8:
					var dir := Vector2.from_angle(spin * 0.6 + i * TAU / 8.0)
					f.draw_line(p + dir * (r * 0.55), p + dir * (r * (0.78 + 0.34 * t)), Color(GOLD, 1.0 - t), 2.0 * inv_z)
				if t < 0.85:
					f._text(p + Vector2(0, (-42 - 16.0 * t) * inv_z), "反击螺旋!", Color(GOLD, 1.0 - t / 0.85), 14)
			"call":
				var cr := r * (0.20 + 0.85 * t)
				f.draw_circle(p, cr, Color(CRIMSON, (1.0 - t) * 0.22))
				f.draw_circle(p, cr, Color(CRIMSON, 1.0 - t), false, 3.6 * inv_z)
				f.draw_circle(p, cr * 0.72, Color(GOLD, (1.0 - t) * 0.9), false, 2.0 * inv_z)
				if t < 0.75:
					f._text(p + Vector2(0, (-46 - 12.0 * t) * inv_z), "怒吼嘲讽!", Color(CRIMSON, 1.0 - t / 0.75), 14)
			"blink":
				var up := Vector2(0, -16.0 * inv_z)
				f.draw_line(from_p + up, p + up, Color(AQUA, (1.0 - t) * 0.75), 2.6 * inv_z)
				f.draw_circle(from_p + up, 18.0 * inv_z * (1.0 - t), Color(LILAC, (1.0 - t) * 0.8), false, 2.2 * inv_z)
				f.draw_circle(p + up, (6.0 + 28.0 * t) * inv_z, Color(AQUA, 1.0 - t), false, 2.6 * inv_z)
				f.draw_circle(p + up, 16.0 * inv_z * (1.0 - t), Color(LILAC, (1.0 - t) * 0.45))
			"cull_kill":
				var top := p + Vector2(0, -140.0 * inv_z * (1.0 - t * 0.3))
				f.draw_line(top, p, Color(BLOOD, (1.0 - t) * 0.9), 18.0 * inv_z * (1.0 - t * 0.5))
				f.draw_line(top, p, Color("fff4d4", 1.0 - t), 5.0 * inv_z * (1.0 - t * 0.5))
				f.draw_circle(p, (14.0 + 82.0 * t) * inv_z, Color(BLOOD, (1.0 - t) * 0.35))
				f.draw_circle(p, (14.0 + 82.0 * t) * inv_z, Color(GOLD, 1.0 - t), false, 3.0 * inv_z)
				f._text(p + Vector2(0, (-54 - 20.0 * t) * inv_z), "淘汰斩杀! 冷却重置", Color(GOLD, 1.0 - t), 15)
			"cull_hit":
				var a := p + Vector2(-22, -28) * inv_z
				var b_p := p + Vector2(22, 5) * inv_z
				f.draw_line(a, b_p, Color(CRIMSON, 1.0 - t), 6.0 * inv_z)
				f.draw_line(a, b_p, Color.WHITE, 2.0 * inv_z)
			"headshot":
				var hp := p + Vector2(0, -28.0 * inv_z)
				var sz := (5.0 + 12.0 * (1.0 - t)) * inv_z
				f.draw_line(hp - Vector2(sz, 0), hp + Vector2(sz, 0), Color(GOLD, 1.0 - t), 2.4 * inv_z)
				f.draw_line(hp - Vector2(0, sz), hp + Vector2(0, sz), Color(GOLD, 1.0 - t), 2.4 * inv_z)
				f.draw_circle(hp, 3.2 * inv_z * (1.0 - t), Color.WHITE)
				f._text(hp + Vector2(0, (-12 - 10.0 * t) * inv_z), "爆头!", Color(GOLD, 1.0 - t), 12)
			"bond_pulse":
				var up := Vector2(0, -12.0 * inv_z)
				var cur := from_p.lerp(p, t) + up
				f.draw_line(from_p + up, p + up, Color(ORANGE, (1.0 - t) * 0.55), 2.0 * inv_z)
				f.draw_circle(cur, 5.2 * inv_z, Color(ORANGE, 1.0 - t * 0.5))
				f.draw_circle(cur, 2.4 * inv_z, Color.WHITE)
			"arc_bolt":
				var up := Vector2(0, -16.0 * inv_z)
				var start := from_p + up
				var end := p + up
				var pts := PackedVector2Array([start])
				for j in range(1, 9):
					var jitter := Vector2(sin(j * 17.3 + fx.at * 23.0), cos(j * 9.7 + fx.at * 19.0)) * (9.0 * inv_z)
					pts.append(start.lerp(end, j / 9.0) + jitter)
				pts.append(end)
				f.draw_polyline(pts, Color(BOLT_BLUE, (1.0 - t) * 0.85), 6.5 * inv_z)
				f.draw_polyline(pts, Color.WHITE, 2.2 * inv_z)
				f.draw_circle(end, 10.0 * inv_z * (1.0 - t), Color(AQUA, 1.0 - t), false, 1.8 * inv_z)
			"static_field":
				var sr := r * (0.15 + 0.85 * t)
				f.draw_circle(p, sr, Color(AQUA, (1.0 - t) * 0.50), false, 2.4 * inv_z)
				f.draw_circle(p, sr * 0.82, Color(BOLT_BLUE, (1.0 - t) * 0.30), false, 1.4 * inv_z)
			"static_spark":
				var sp := p + Vector2(0, -18.0 * inv_z)
				f.draw_circle(sp, (5.0 + 12.0 * t) * inv_z, Color(AQUA, 1.0 - t), false, 2.2 * inv_z)
				for i in 4:
					var d := Vector2.from_angle(i * PI * 0.5 + 0.4)
					f.draw_line(sp + d * (3.5 * inv_z), sp + d * ((12.0 + 5.0 * t) * inv_z), Color.WHITE, 1.6 * inv_z)
			"seal":
				f.draw_circle(p, 24.0 * inv_z * (1.2 - 0.3 * t), Color(LILAC, (1.0 - t) * 0.35))
				f.draw_circle(p, 28.0 * inv_z * (1.0 - 0.2 * t), Color(LILAC, 1.0 - t), false, 2.6 * inv_z)
			"storm_hit":
				var tf := clampi(int(t * 7.0), 0, 6)
				var fw := ThunderSheet.get_width() / 7.0
				var fh := float(ThunderSheet.get_height())
				f.draw_circle(p, r * (0.4 + 0.6 * t), Color(BOLT_BLUE, (1.0 - t) * 0.30))
				f.draw_circle(p, r, Color(AQUA, 1.0 - t), false, 2.6 * inv_z)
				f.draw_texture_rect_region(
					ThunderSheet,
					Rect2(p - Vector2(r * 0.8, r * 1.1), Vector2(r * 1.6, r * 1.6)),
					Rect2(tf * fw, 0, fw, fh),
					Color(1, 1, 1, 1.0 - t * 0.6)
				)
			"cask_hit":
				var up := Vector2(0, -14.0 * inv_z)
				f.draw_circle(p + up, (8.0 + 24.0 * t) * inv_z, Color(LIME, (1.0 - t) * 0.45))
				f.draw_circle(p + up, (12.0 + 26.0 * t) * inv_z, Color(LILAC, 1.0 - t), false, 2.2 * inv_z)
			"vacuum":
				var vr := r * (1.0 - 0.72 * t)
				f.draw_circle(p, vr, Color(LILAC, (1.0 - t) * 0.22))
				for i in 4:
					var a := t * TAU * 2.0 + i * PI * 0.5
					f.draw_arc(p, vr, a, a + 1.1, 14, Color(LILAC, 1.0 - t * 0.5), 2.6 * inv_z)
					var outer := p + Vector2.from_angle(a) * r
					f.draw_line(outer.lerp(p, t), outer.lerp(p, minf(1.0, t + 0.25)), Color(AQUA, 1.0 - t), 1.8 * inv_z)
			"gush":
				var wave_p := from_p.lerp(p, minf(1.0, t * 1.6))
				var dir := from_p.direction_to(p)
				var perp := dir.orthogonal()
				f.draw_line(from_p, wave_p, Color(WATER, (1.0 - t) * 0.65), 12.0 * inv_z * (1.0 - t * 0.4))
				f.draw_line(wave_p - perp * (18.0 * inv_z), wave_p + perp * (18.0 * inv_z), Color.WHITE, 2.6 * inv_z * (1.0 - t))
				var wf := clampi(int(t * 7.0), 0, 6)
				var fw := WaterSheet.get_width() / 7.0
				var fh := float(WaterSheet.get_height())
				var s := 60.0 * inv_z
				f.draw_texture_rect_region(
					WaterSheet,
					Rect2(p - Vector2(s * 0.5, s * 0.7), Vector2(s, s)),
					Rect2(wf * fw, 0, fw, fh),
					Color(1, 1, 1, 1.0 - t * 0.6)
				)
			"polarity":
				var collapse := t < 0.35
				var pr := r * (1.0 - t / 0.35 * 0.75) if collapse else r * (0.25 + (t - 0.35) / 0.65 * 0.85)
				var col := AQUA if collapse else LILAC
				f.draw_circle(p, pr, Color(col, (1.0 - t) * 0.28))
				f.draw_circle(p, pr, Color.WHITE if collapse else Color(col, 1.0 - t), false, 3.4 * inv_z)
				for i in 12:
					var d := Vector2.from_angle(i * TAU / 12.0 + t * 2.0)
					f.draw_line(p + d * (pr * 0.4), p + d * pr, Color(AQUA, 1.0 - t), 1.8 * inv_z)
			"wolves":
				var sf := clampi(int(t * 6.0), 0, 5)
				var fw := SmokeCircle.get_width() / 6.0
				var fh := float(SmokeCircle.get_height())
				var s := 72.0 * inv_z
				f.draw_texture_rect_region(
					SmokeCircle,
					Rect2(p - Vector2(s * 0.5, s * 0.5), Vector2(s, s)),
					Rect2(sf * fw, 0, fw, fh),
					Color(0.85, 1.0, 0.9, 1.0 - t)
				)
			"bloodlust", "trance", "angel":
				var tint := CRIMSON if fx.kind == "bloodlust" else GOLD
				f.draw_line(p, p + Vector2(0, -90.0 * inv_z * (1.0 - t * 0.4)), Color(tint, (1.0 - t) * 0.85), 8.0 * inv_z * (1.0 - t))
				f.draw_circle(p, (12.0 + 32.0 * t) * inv_z, Color(tint, 1.0 - t), false, 2.6 * inv_z)
