extends SceneTree

const Book := preload("res://scenes/hero_lab/book.gd")
var failures := 0


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", message)


func _init() -> void:
	var all := Book.search()
	check(all.size() == 112 and Book.HEROES.size() == 112, "roster count")
	check(Book.search("", "天灾", "智力").size() == 20, "tavern filter")
	for query in ["sf", "Nevermore", " 影魔 ", "A0EY", "影压"]:
		check(Book.search(query).front() == "Nfir", query)
	for query in ["火女", "Lina", "A01P", "炽魂"]:
		check(Book.search(query).front() == "H004", query)
	check(Book.search("ninja_mage").is_empty() and Book.search("wind_hunter").is_empty(), "frozen roster")
	var seen := {}
	for id in all:
		var row: Dictionary = Book.HEROES[id]
		check(not seen.has(id) and Book.search(id).has(id), id + " unique")
		seen[id] = true
		check(row.skills.size() == 4 and row.team in ["近卫", "天灾"], id + " kit")
		var previous := [0, 0, 0, 0]
		for level in range(1, 26):
			var points := Book.ranks(id, level)
			var panel := Book.stats(id, level, points)
			check(panel.hp > 0 and panel.mp > 0 and panel.low <= panel.high and panel.reach > 0, id + " stats")
			var spent := 0
			for i in 4:
				var skill: Dictionary = row.skills[i]
				spent += points[i]
				var top: int = skill.mp.size()
				check(skill.reach.size() == top and skill.cd.size() == top, skill.id)
				if points[i] > previous[i]:
					check(level >= Book.need(skill, previous[i]), skill.id + " early")
				if level == 25: check(points[i] == top, skill.id + " incomplete")
			check(spent <= level, id + " budget")
			previous = points
	check(Book.ranks("Nfir", 6) == [3, 1, 1, 1], "level six")
	check(Book.ranks("H00I", 3)[3] == 1 and Book.ranks("H00I", 17)[3] == 3, "Meepo")
	check(Book.ranks("H00U", 25, true) == [0, 0, 0, 0], "manual")
	var fixture := [
		["Nfir", 1, false, 435, 234, 35, 41], ["Nfir", 16, false, 1005, 624, 78, 84],
		["H004", 6, false, 625, 559, 56, 74], ["H004", 6, true, 1015, 839, 66, 84],
		["H00U", 25, false, 1537, 1248, 109, 115], ["O00P", 1, false, 511, 221, 37, 46],
	]
	for f in fixture:
		var s := Book.stats(f[0], f[1], Book.ranks(f[0], f[1]), f[2])
		check([s.hp, s.mp, s.low, s.high] == f.slice(3), str(f, " observed ", s))
	check(Book.HEROES.H004.skills[0].mp == [100, 115, 130, 145], "inherited first cost")
	check(Book.HEROES.H004.skills[3].mp == [280, 420, 680], "normal Laguna")
	check(Book.HEROES.H00U.skills[3].cd == [22, 17, 12, 5], "Invoke")
	print("book: 112 kits / 448 slots / 2800 level panels, failures=", failures)
	quit(1 if failures else 0)
