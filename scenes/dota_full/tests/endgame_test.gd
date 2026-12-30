extends SceneTree
## Long-match stability / endgame verification.
## Godot --headless --path . --script res://scenes/dota_full/tests/endgame_test.gd

const Sim = preload("res://scenes/dota_full/sim.gd")


func _initialize() -> void:
	await process_frame
	var s := Sim.new()
	s.setup("Nfir", ["H004", "Opgh", "Hjai", "U00F"], ["N016", "E01B", "Ulic", "Opgh", "H004"], 683)
	var dt := 1.0 / 30.0
	var max_steps := 30 * 2400
	for i in range(max_steps):
		s.step(dt)
		if s.winner != "":
			break
		if i % (30 * 120) == 0:
			print("  t=%5.0f wave=%2d kills=%d:%d tower=%d:%d rax=%d:%d units=%d events=%d" % [
				s.clock, s.wave_number, s.score[0].kills, s.score[1].kills,
				s.score[0].towers, s.score[1].towers,
				_count_rax(s, 0), _count_rax(s, 1), s.units.size(), s.events.size()])
	print("RESULT winner='%s' clock=%.1f wave=%d kills=%d:%d tower=%d:%d" % [
		s.winner, s.clock, s.wave_number, s.score[0].kills, s.score[1].kills,
		s.score[0].towers, s.score[1].towers])
	quit(0)


func _count_rax(s, team: int) -> int:
	var n := 0
	for u in s.units:
		if u.kind == "rax" and int(u.team) == team and not bool(u.alive):
			n += 1
	return n
