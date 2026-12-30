extends SceneTree
const Sim = preload("res://scenes/dota_full/sim.gd")
func _initialize() -> void:
	await process_frame
	var s = Sim.new()
	s.setup("Nfir", ["H004", "Opgh", "Hjai", "U00F"], ["N016", "E01B", "Ulic", "Opgh", "H004"], 683)
	for t in [15.0, 20.0, 25.0, 30.0, 60.0, 120.0]:
		while s.clock < t and s.winner == "":
			s.step(1.0 / 30.0)
		var creeps = 0
		var neutrals = 0
		var heroes_alive = 0
		var hero_pos = ""
		for u in s.units:
			if u.kind == "creep": creeps += 1
			if u.kind == "neutral": neutrals += 1
		for h in s.heroes:
			if h.alive: heroes_alive += 1
			if h.player: hero_pos = "%s hp=%.0f mp=%.0f pos=%s order=%s goal=%s lv=%d" % [h.name, h.hp, h.mp, h.pos, h.order, h.move_goal, h.level]
		var total_dmg = 0.0
		for h in s.heroes: total_dmg += h.damage_dealt
		print("t=%.0f wave=%d creeps=%d neutral=%d heroes=%d dmg=%.0f kills=%d events=%d" % [s.clock, s.wave_number, creeps, neutrals, heroes_alive, total_dmg, s.score[0].kills + s.score[1].kills, s.events.size()])
		print("  player: ", hero_pos)
		var top0 = ""
		var top1 = ""
		for u in s.units:
			if u.kind == "creep" and u.lane == "top":
				if int(u.team) == 0 and top0 == "": top0 = "%.0f,%.0f hp=%.0f" % [u.pos.x, u.pos.y, u.hp]
				if int(u.team) == 1 and top1 == "": top1 = "%.0f,%.0f hp=%.0f" % [u.pos.x, u.pos.y, u.hp]
		print("    top creep team0=", top0, "  team1=", top1)
		for h in s.heroes.slice(1, 4):
			print("    AI %s lv=%d hp=%.0f pos=%s order=%s rank=%s casts=%d sp=%d" % [h.name, h.level, h.hp, h.pos, h.order, str(h.ranks), h.casts, h.skill_points])
		for ev in s.events.slice(maxi(0, s.events.size() - 6)):
			print("    %.1f %s" % [ev.t, ev.text])
	quit(0)
