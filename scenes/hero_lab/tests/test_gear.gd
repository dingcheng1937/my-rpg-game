extends SceneTree

const Field := preload("res://scenes/hero_lab/field.gd")
const Gear := preload("res://scenes/hero_lab/gear.gd")
const GearData := preload("res://scenes/hero_lab/gear_data.gd")
var failures := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", label)


func _init() -> void:
	call_deferred("run")


func run() -> void:
	# 1. All 33 catalog items equip, recalculate finite stats, and upgrade pricing works.
	var f := Field.new("H004", 16)
	check(GearData.ORDER.size() == GearData.ITEMS.size() and GearData.ORDER.size() >= 30, "catalog complete")
	for id in GearData.ORDER:
		f.hero_items.clear()
		f.scepter = false
		f.reset()
		check(f.equip_item(id), "equip " + id)
		check(is_finite(f.hero.max_hp) and f.hero.max_hp > 0 and is_finite(f.armor(f.hero)), "finite stats " + id)
	var up := GearData.upgrade_cost("phase", ["boots"])
	check(up.cost == 900 and up.consumed == ["boots"], "phase upgrade discount")
	var up2 := GearData.upgrade_cost("pipe", ["hood"])
	check(up2.cost == 1400 and up2.consumed == ["hood"], "pipe upgrade discount")

	# 2. Blink Dagger (overshoot 960 + 3s hero damage mute)
	f.hero_items = ["blink"]
	f.reset(450)
	check(f.use_item(0, Vector2(2000, 0)), "blink cast")
	check(is_equal_approx(f.hero.pos.x, 960.0), "blink overshoot clamps to 960")
	f.reset(450)
	f.hit(f.hero, 50.0, "test", 0, f.dummy)
	check(not f.use_item(0, Vector2(400, 0)), "blink muted for 3s after hero damage")
	f.advance(185)
	check(f.use_item(0, Vector2(400, 0)) and is_equal_approx(f.hero.pos.x, 400.0), "blink ready after 3s")

	# 3. BKB weak dispel + diminishing duration
	f.hero_items = ["bkb"]
	f.reset()
	f.buff(f.hero, "减速", 5.0, {"move": -0.3})
	check(f.use_item(0) and f.has(f.hero, "魔免") and not f.has(f.hero, "减速"), "bkb purges slow and grants bkb")
	check(is_equal_approx(f.hero.buffs["魔免"].duration, 10.0), "bkb first use 10s")
	f.hero.items[0].cd_until = 0.0
	f.hero.buffs.erase("魔免")
	check(f.use_item(0) and is_equal_approx(f.hero.buffs["魔免"].duration, 9.0), "bkb second use 9s")

	# 4. Eul's Scepter cyclone + 50 landing damage (37.5 after 25% resist)
	f.hero_items = ["eul"]
	f.reset(450)
	check(f.use_item(0) and f.has(f.dummy, "吹起"), "eul lifts target")
	f.advance(160)
	check(not f.has(f.dummy, "吹起") and is_equal_approx(f.total, 37.5), "eul landing damage")

	# 5. Ethereal Blade + Dagon multiplicative magic amp
	f.hero_items = ["ethereal", "dagon"]
	f.reset(450)
	check(f.use_item(0), "ethereal blade")
	f.advance(30)
	check(f.has(f.dummy, "虚无") and f.total > 0.0, "ethereal applies ghost + burst")
	var before_dagon: float = f.total
	check(f.use_item(1), "dagon 1")
	check(is_equal_approx(f.total - before_dagon, 400.0 * 0.75 * 1.40), "dagon amplified by ethereal (+40%)")

	# 6. Linken's Sphere blocks unit-target Laguna Blade
	f.hero_items = ["scepter"]
	f.reset(450)
	Gear.equip(f, "linken", f.dummy, false)
	check(f.cast(3), "cast laguna into linken")
	f.advance(35)
	check(f.total == 0.0 and Gear.remaining(f, f.dummy.items[0]) > 15.0, "linken blocks laguna and goes on 17s cd")

	# 7. Refresher resets skill + other item cooldowns
	f.hero_items = ["dagon", "refresher"]
	f.reset(450)
	check(f.use_item(0) and Gear.remaining(f, f.hero.items[0]) > 30.0, "dagon on cd")
	check(f.cast(0), "dragon slave")
	f.advance(35)
	check(f.remaining("A01F") > 5.0, "skill on cd")
	f.hero.mp = f.hero.max_mp
	check(f.use_item(1), "refresher")
	check(f.remaining("A01F") == 0.0 and Gear.remaining(f, f.hero.items[0]) == 0.0 and Gear.remaining(f, f.hero.items[1]) > 190.0,
		"refresher resets spells and other items but not itself")

	# 8. Orchid silence + 30% end burst
	f.hero_items = ["orchid", "dagon"]
	f.reset(450)
	check(f.use_item(0) and f.silenced(f.dummy), "orchid silences")
	check(f.use_item(1), "dagon during orchid")
	var mid_total: float = f.total
	f.advance(310)
	check(is_equal_approx(f.total - mid_total, mid_total * 0.30 * 0.75), "orchid 30% end burst")

	# 9. Blade Mail reflects damage without infinite recursion
	f.hero_items = ["blademail"]
	f.reset(450)
	check(f.use_item(0) and f.has(f.hero, "尖刺外壳"), "blade mail active")
	f.hit(f.hero, 200.0, "test", 0, f.dummy)
	check(f.received == 150.0 and is_equal_approx(f.total, 150.0 * 0.75), "blade mail reflects once")

	# 10. Pipe absorbs magic damage + Hood stacks resist multiplicatively
	f.hero_items = ["pipe"]
	f.reset(450)
	check(is_equal_approx(f.resistance(f.hero), 1.0 - 0.75 * 0.70), "pipe 30% multiplicative resist")
	check(f.use_item(0) and f.has(f.hero, "魔法护盾"), "pipe shield")
	f.hit(f.hero, 400.0, "test", 0, f.dummy)
	check(f.received == 0.0, "pipe absorbs magic burst")

	# 11. Treads cycling & Wand charges on enemy cast
	f.hero_items = ["treads", "wand"]
	f.target_code = "H004"
	f.reset(450)
	var str0: int = f.hero.base.str
	check(f.use_item(0) and f.hero.base.str == str0 - 8, "treads cycle str->agi")
	f.hero.items[1].charges = 0
	f.cast_target(0)
	f.advance(40)
	check(f.hero.items[1].charges == 1, "wand gains charge from enemy spell")

	# 12. Desolator armor reduction & Diffusal mana burn
	f.select("Nbbc", 16, false)
	f.hero_items = ["deso", "diffusal"]
	f.reset(128)
	var dummy_mp0: float = f.dummy.mp
	check(f.attack(), "melee attack with deso+diffusal")
	f.advance(30)
	check(f.has(f.dummy, "腐蚀减甲") and f.dummy.mp < dummy_mp0, "deso armor debuff + diffusal burn")

	print("gear: 33 items, actives, passives, linken, bkb, refresher, orchid, pipe, blademail, failures=", failures)
	quit(1 if failures else 0)
