extends RefCounted

## Kit-specific rules are isolated from targeting and the combat clock.
const Data := preload("res://scenes/frontline/hero_data.gd")
const Abilities := preload("res://scenes/frontline/abilities.gd")
const OPEN := preload("res://scenes/frontline/lane_data.gd").OPENING
const RAZES := ["A0EY", "A0FH", "A0F0"]
const FIRE := Color("ff8c55")
const DARK := Color("cb85ff")
const GOLD := Color("ffd570")
const ROUTES := {
	"UC42": preload("res://scenes/hero_lab/kits/legion.gd"),
	"E01C": preload("res://scenes/hero_lab/kits/legion.gd"),
	"H00R": preload("res://scenes/hero_lab/kits/legion.gd"),
	"Uktl": preload("res://scenes/hero_lab/kits/legion.gd"),
	"U008": preload("res://scenes/hero_lab/kits/legion.gd"),
	"U006": preload("res://scenes/hero_lab/kits/legion.gd"),
	"Emoo": preload("res://scenes/hero_lab/kits/wild.gd"),
	"N01O": preload("res://scenes/hero_lab/kits/wild.gd"),
	"Emns": preload("res://scenes/hero_lab/kits/wild.gd"),
	"H00A": preload("res://scenes/hero_lab/kits/wild.gd"),
	"Npbm": preload("res://scenes/hero_lab/kits/wild.gd"),
	"H00D": preload("res://scenes/hero_lab/kits/wild.gd"),
	"O01F": preload("res://scenes/hero_lab/kits/link.gd"),
	"E02X": preload("res://scenes/hero_lab/kits/link.gd"),
	"H00S": preload("res://scenes/hero_lab/kits/spirit.gd"),
	"E01Y": preload("res://scenes/hero_lab/kits/spirit.gd"),
	"N00B": preload("res://scenes/hero_lab/kits/spirit.gd"),
	"N0M0": preload("res://scenes/hero_lab/kits/spirit.gd"),
	"N0MU": preload("res://scenes/hero_lab/kits/spirit.gd"),
	"N01A": preload("res://scenes/hero_lab/kits/spirit.gd"),
	"U00P": preload("res://scenes/hero_lab/kits/spirit.gd"),
	"H00H": preload("res://scenes/hero_lab/kits/spirit.gd"),
	"Hblm": preload("res://scenes/hero_lab/kits/engine.gd"),
	"Ntin": preload("res://scenes/hero_lab/kits/engine.gd"),
	"H00K": preload("res://scenes/hero_lab/kits/engine.gd"),
	"N01I": preload("res://scenes/hero_lab/kits/engine.gd"),
	"E02I": preload("res://scenes/hero_lab/kits/engine.gd"),
	"E02F": preload("res://scenes/hero_lab/kits/engine.gd"),
	"E032": preload("res://scenes/hero_lab/kits/engine.gd"),
	"O016": preload("res://scenes/hero_lab/kits/engine.gd"),
	"O00P": preload("res://scenes/hero_lab/kits/mirror.gd"),
	"HC49": preload("res://scenes/hero_lab/kits/mirror.gd"),
	"Ogrh": preload("res://scenes/hero_lab/kits/mirror.gd"),
	"H00V": preload("res://scenes/hero_lab/kits/mirror.gd"),
	"Eevi": preload("res://scenes/hero_lab/kits/mirror.gd"),
	"U00A": preload("res://scenes/hero_lab/kits/mirror.gd"),
	"N0MK": preload("res://scenes/hero_lab/kits/mirror.gd"),
	"E02H": preload("res://scenes/hero_lab/kits/mirror.gd"),
	"HC92": preload("res://scenes/hero_lab/kits/hunter.gd"),
	"U000": preload("res://scenes/hero_lab/kits/hunter.gd"),
	"EC45": preload("res://scenes/hero_lab/kits/hunter.gd"),
	"Ubal": preload("res://scenes/hero_lab/kits/hunter.gd"),
	"Hvsh": preload("res://scenes/hero_lab/kits/hunter.gd"),
	"H071": preload("res://scenes/hero_lab/kits/hunter.gd"),
	"U00C": preload("res://scenes/hero_lab/kits/hunter.gd"),
	"E01B": preload("res://scenes/hero_lab/kits/hunter.gd"),
	"E002": preload("res://scenes/hero_lab/kits/hunter.gd"),
	"E00P": preload("res://scenes/hero_lab/kits/hazard.gd"),
	"E02J": preload("res://scenes/hero_lab/kits/hazard.gd"),
	"N00R": preload("res://scenes/hero_lab/kits/hazard.gd"),
	"Ekee": preload("res://scenes/hero_lab/kits/hazard.gd"),
	"UC76": preload("res://scenes/hero_lab/kits/hazard.gd"),
	"EC57": preload("res://scenes/hero_lab/kits/hazard.gd"),
	"N0HP": preload("res://scenes/hero_lab/kits/hazard.gd"),
	"UC60": preload("res://scenes/hero_lab/kits/hazard.gd"),
	"H00N": preload("res://scenes/hero_lab/kits/hazard.gd"),
	"Hamg": preload("res://scenes/hero_lab/kits/mystic.gd"),
	"Harf": preload("res://scenes/hero_lab/kits/mystic.gd"),
	"Udea": preload("res://scenes/hero_lab/kits/mystic.gd"),
	"N01W": preload("res://scenes/hero_lab/kits/mystic.gd"),
	"E01A": preload("res://scenes/hero_lab/kits/mystic.gd"),
	"Oshd": preload("res://scenes/hero_lab/kits/mystic.gd"),
	"U00E": preload("res://scenes/hero_lab/kits/mystic.gd"),
	"N0MD": preload("res://scenes/hero_lab/kits/mystic.gd"),
	"N0M7": preload("res://scenes/hero_lab/kits/mystic.gd"),
	"N016": preload("res://scenes/hero_lab/kits/brawler.gd"),
	"Naka": preload("res://scenes/hero_lab/kits/brawler.gd"),
	"Hlgr": preload("res://scenes/hero_lab/kits/brawler.gd"),
	"H00Q": preload("res://scenes/hero_lab/kits/brawler.gd"),
	"H008": preload("res://scenes/hero_lab/kits/brawler.gd"),
	"E02K": preload("res://scenes/hero_lab/kits/brawler.gd"),
	"Udre": preload("res://scenes/hero_lab/kits/brawler.gd"),
	"NC00": preload("res://scenes/hero_lab/kits/brawler.gd"),
	"O00J": preload("res://scenes/hero_lab/kits/brawler.gd"),
	"H00T": preload("res://scenes/hero_lab/kits/brawler.gd"),
	"Otch": preload("res://scenes/hero_lab/kits/quake.gd"),
	"Ucrl": preload("res://scenes/hero_lab/kits/quake.gd"),
	"Ofar": preload("res://scenes/hero_lab/kits/quake.gd"),
	"U00K": preload("res://scenes/hero_lab/kits/quake.gd"),
	"UC11": preload("res://scenes/hero_lab/kits/quake.gd"),
	"H06S": preload("res://scenes/hero_lab/kits/quake.gd"),
	"O015": preload("res://scenes/hero_lab/kits/quake.gd"),
	"UC91": preload("res://scenes/hero_lab/kits/quake.gd"),
	"E005": preload("res://scenes/hero_lab/kits/archer.gd"),
	"Usyl": preload("res://scenes/hero_lab/kits/archer.gd"),
	"Nbrn": preload("res://scenes/hero_lab/kits/archer.gd"),
	"N0EG": preload("res://scenes/hero_lab/kits/archer.gd"),
	"N01V": preload("res://scenes/hero_lab/kits/archer.gd"),
	"E004": preload("res://scenes/hero_lab/kits/archer.gd"),
	"E02N": preload("res://scenes/hero_lab/kits/archer.gd"),
	"EC77": preload("res://scenes/hero_lab/kits/archer.gd"),
	"Hvwd": preload("res://scenes/hero_lab/kits/tempest.gd"),
	"Hmbr": preload("res://scenes/hero_lab/kits/tempest.gd"),
	"Orkn": preload("res://scenes/hero_lab/kits/tempest.gd"),
	"UC18": preload("res://scenes/hero_lab/kits/tempest.gd"),
	"Ulic": preload("res://scenes/hero_lab/kits/tempest.gd"),
	"UC01": preload("res://scenes/hero_lab/kits/tempest.gd"),
	"H0DO": preload("res://scenes/hero_lab/kits/tempest.gd"),
	"Hmkg": preload("res://scenes/hero_lab/kits/tempest.gd"),
	"Edem": preload("res://scenes/hero_lab/kits/duelist.gd"),
	"Huth": preload("res://scenes/hero_lab/kits/duelist.gd"),
	"Ewar": preload("res://scenes/hero_lab/kits/duelist.gd"),
	"Hjai": preload("res://scenes/hero_lab/kits/duelist.gd"),
	"Opgh": preload("res://scenes/hero_lab/kits/vanguard.gd"),
	"U00F": preload("res://scenes/hero_lab/kits/vanguard.gd"),
	"H000": preload("res://scenes/hero_lab/kits/vanguard.gd"),
	"H001": preload("res://scenes/hero_lab/kits/vanguard.gd"),
	"Nbbc": preload("res://scenes/hero_lab/kits/blade.gd"),
	"H00I": preload("res://scenes/hero_lab/kits/blade.gd"),
	"H00U": preload("res://scenes/hero_lab/kits/invoke.gd"),
}


static func start(f) -> void:
	if f.code in ["E032","Hamg","Emns"] or f.target_code in ["E032","Hamg","Emns"]:
		f.state.trees = f.owner_field.get_ref().state.trees if f.owner_field else [
			Vector2(-225,110),Vector2(255,-195),f.dummy.pos+Vector2(195,140)]
		f.state.eyes = []
	f.state.souls = 0
	f.state.flights = []
	f.state.orbs = []
	f.state.invoked = []
	f.behavior = ROUTES[f.code].new() if ROUTES.has(f.code) else null
	if f.behavior: f.behavior.start(f)


static func commands(f) -> void:
	var s: Array = f.casts
	if f.behavior:
		f.behavior.commands(f, s)
		return
	match f.code:
		"Nfir":
			for i in 3:
				s[i] = s[0].duplicate()
				s[i].id = RAZES[i]
				s[i].key = ["Z","X","C"][i]
				s[i].label = ["影压 · 近", "影压 · 中", "影压 · 远"][i]
				s[i].target = "facing"
				s[i].reach = 0
				s[i].offset = [200, 450, 700][i]
				s[i].tip = "面向前方 %d，半径 275。命中造成 %d 魔法伤害。三段分别冷却。" % [
					s[i].offset, Data.GALE.power[maxi(0, s[i].rank - 1)]]
			s[3].target = "self"
			s[3].point = Data.HUNTER[3].windup
			s[3].tip = "吟唱 1.67 秒，每两魂释放一道冲击波。附近敌人移速降低 25%，攻击力减半 5 秒。"
		"H004":
			s[0].target = "ground"
			s[1].target = "ground"
			s[0].tip = "沿指定方向发出收窄的火浪，速度 1200，造成 %d 魔法伤害。" % Data.MAGE[0].power[maxi(0, s[0].rank - 1)]
			s[1].tip = "出手 0.50 秒后击中半径 225 内的敌人，眩晕 %.1f 秒。" % Data.SEAL_STUN[maxi(0, s[1].rank - 1)]
			s[2].tip = "施法后增加攻速和移速，持续 10 秒，最多 3 层。"
			s[3].tip = "出手 0.25 秒后命中。装备神杖后立即造成纯粹伤害，穿透魔免。"
			if f.scepter:
				s[3].cost = Data.SCEPTER_COST[maxi(0, s[3].rank - 1)]
				s[3].reach = 900


static func allow(f, o: Dictionary) -> bool:
	if f.behavior: return f.behavior.allow(f, o)
	if o.id == "A01P" and f.has(o.victim, "魔免") and not f.scepter:
		return f.fail("目标魔免 · 装备神杖可穿透")
	return true


static func armor(f, u: Dictionary) -> float:
	if f.code == "Nfir" and f.ranks[2] > 0 and u.team == 1 and f.alive(f.hero) and f.hero.pos.distance_to(u.pos) <= 900:
		if f.has(u, "魔王降临"): return 0.0
		return -float(Data.AURA_REDUCTION[f.ranks[2]-1])
	return 0.0


static func tick(f) -> void:
	if f.code != "Nfir": return
	if f.alive(f.hero) and f.ranks[2] > 0:
		for v in f.around(f.hero.pos, 900):
			f.buff(v, "魔王降临", OPEN.aura_hero if v.player else OPEN.aura_unit, {"armor":-Data.AURA_REDUCTION[f.ranks[2]-1]})
	for flight in f.state.flights.duplicate():
		if f.clock + f.EPS < flight.next: continue
		flight.next += OPEN.soul_tick
		var stride: float = OPEN.soul_speed * OPEN.soul_tick
		flight.pos = flight.pos.move_toward(f.hero.pos, stride)
		if flight.pos.distance_to(f.hero.pos) <= stride + 0.0001:
			f.state.flights.erase(flight)
			set_souls(f, f.state.souls + flight.count)


static func projectile(f, u: Dictionary) -> float:
	if u == f.hero:
		match f.code:
			"Nfir": return 1200.0
			"H004": return 1000.0
	return 1000.0


static func set_souls(f, value: int) -> void:
	var n: int = f.ranks[1]
	if n <= 0 or f.code != "Nfir": return
	f.state.souls = clampi(value, 0, Data.CHARGE_LIMIT[n-1])
	f.buff(f.hero, "支配死灵", 99999, {"dmg":f.state.souls * Data.CHARGE_DAMAGE})
	f.note("支配死灵   %d 魂   攻击 +%d" % [f.state.souls, f.state.souls * 2], DARK)


static func requiem(f, dead := false) -> void:
	var n: int = f.ranks[3]
	if n == 0: return
	var count := Abilities.opening_blades(f.state.souls, dead)
	var at: Vector2 = f.hero.pos
	f.fx("ring", at, at, 700, DARK, 0.75)
	if not dead:
		for v in f.around(at, 700):
			if not f.has(v, "魔免"): f.buff(v, "魂之挽歌", 5.0, {"move":-0.25, "attack":-0.5})
	for i in count:
		var dir := Vector2.from_angle(deg_to_rad(floorf(360.0 / count) * (i+1)))
		f.line({"origin":at, "dir":dir}, 900, Data.NOVA_INNER[n-1], Data.HUNTER[3].power[n-1], 700,
			"魂之挽歌", 0, 0.0, DARK, Data.NOVA_OUTER[n-1])
	if count == 0: f.note("暂无灵魂波 · 先收集灵魂", DARK)


static func cast(f, o: Dictionary) -> void:
	if f.behavior:
		f.behavior.cast(f, o)
		return
	var n: int = o.rank
	var v: Dictionary = o.victim
	var title: String = o.name
	var p: Vector2 = o.point
	if f.code == "H004" and f.ranks[2] > 0:
		var tier: int = f.ranks[2] - 1
		var stacks := mini(3, int(f.stat(f.hero, "stacks")) + 1)
		f.buff(f.hero, "炽魂", 10.0, {"stacks":stacks, "ias":stacks * Data.MAGE[2].power[tier],
			"move":stacks * Data.BURN_SPEED[tier]})
	match o.id:
		"A0EY", "A0FH", "A0F0":
			f.area(o.origin + o.dir * o.skill.offset, 275, Data.GALE.power[n-1], title, 0, 0, DARK)
		"A29J": requiem(f)
		"A01F":
			f.line(o, 800, 275, Data.MAGE[0].power[n-1], 1200, title, 0, 0, FIRE, 200)
		"A027":
			f.fx("warn", p, p, 225, FIRE, 0.5)
			f.after(0.5, func(g): g.area(p, 225, Data.MAGE[1].power[n-1], title, 0, Data.SEAL_STUN[n-1], FIRE))
		"A01P":
			var upgraded: bool = f.scepter
			f.fx("bolt", o.origin, v.pos, 55, f.SPELL, 0.42)
			f.after(0.0 if upgraded else 0.25, func(g):
				g.hit(v, Data.MAGE[3].power[n-1], title, 2 if upgraded else 0)
			)


static func attack(f, source: Dictionary, v: Dictionary, amount: float) -> float:
	return f.behavior.attack(f, source, v, amount) if f.behavior else amount


static func landed(f, source: Dictionary, v: Dictionary, dealt: float) -> void:
	if f.behavior: f.behavior.landed(f, source, v, dealt)


static func before_hit(f, v: Dictionary, value: float, source: Dictionary, kind: int) -> float:
	return f.behavior.incoming(f, v, value, source, kind) if f.behavior else value


static func on_hit(f, v: Dictionary, actual: float, source: Dictionary, kind: int, label: String) -> void:
	if f.behavior: f.behavior.hit(f, v, actual, source, kind, label)


static func death(f, v: Dictionary, source: Dictionary) -> void:
	if f.behavior: f.behavior.death(f, v, source)
	if f.code == "Nfir":
		if v == f.hero:
			requiem(f, true)
			f.state.souls = ceili(f.state.souls * 0.5)
			f.state.flights.clear()
		elif source == f.hero and f.ranks[1] > 0 and f.alive(f.hero):
			var count := 12 if v.player else 1
			f.state.flights.append({"pos":v.pos, "count":count, "next":f.clock + OPEN.soul_tick})


static func pulse(f) -> void:
	if f.behavior: f.behavior.pulse(f)
