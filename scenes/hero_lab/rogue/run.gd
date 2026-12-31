extends RefCounted

## Headless 8-stage DOTA 6.83d Roguelike Trial controller.
## Shares Field, Book, Kits, Gear, and Enemies with HeroLab so every hero,
## skill, item, and enemy encounter uses the exact same 6.83d rules.
const Book := preload("res://scenes/hero_lab/book.gd")
const Field := preload("res://scenes/hero_lab/field.gd")
const Gear := preload("res://scenes/hero_lab/gear.gd")
const GearData := preload("res://scenes/hero_lab/gear_data.gd")
const Enemies := preload("res://scenes/hero_lab/enemies.gd")
const EncounterData := preload("res://scenes/hero_lab/encounter_data.gd")
const Boons := preload("res://scenes/hero_lab/rogue/boons.gd")

## 26 high-frequency 6.83d heroes covering all 7 core mechanism families.
const FEATURED_HEROES := [
	"Nfir", "H004", "Hmbr", "UC18", "H0DO",
	"N00B", "H00S", "N0M0", "H00T", "H06S",
	"Otch", "Uktl", "Hjai", "Ofar", "U00K",
	"Ewar", "E01Y", "Nbbc", "Edem", "Nbrn",
	"H00U", "H00I", "N0MK", "Opgh", "E02X", "H00H",
]

## Compressed 6.83d hero level XP thresholds (reaches Lv 18-23 by Stage 8).
const XP_TABLE := [
	0, 180, 420, 740, 1140, 1620, 2180, 2820, 3540, 4340,
	5220, 6180, 7220, 8340, 9540, 10820, 12180, 13620, 15140, 16740,
	18420, 20180, 22020, 23940, 25940,
]

var field := Field.new()
var rng := RandomNumberGenerator.new()
var seed_value := 683
var phase := "draft" # draft | combat | reward | victory | defeat
var hero_code := "Nfir"
var draft_choices := []
var stage := 0
var gold := 625
var xp := 420
var level := 3
var bottle := 2
var manual_learn := false
var boons := []
var aegis_ready := false
var boon_mods := {"hp": 0.0, "mp": 0.0, "mana": 0.0, "ias": 0.0, "speed": 0.0, "armor": 0.0, "dmg": 0.0}
var hp_ratio := 1.0
var mp_ratio := 1.0
var reward_offers := [] # Array of {kind: "boon"|"item", id: String, free: bool}
var reward_claimed := false
var total_time := 0.0
var total_kills := 0
var total_gold := 625
var total_casts := 0
var total_item_uses := 0
var stage_log := []
var last_notice := ""


func _init() -> void:
	prepare_draft(683)


func prepare_draft(new_seed := 683) -> void:
	seed_value = new_seed
	rng.seed = seed_value
	phase = "draft"
	stage = 0
	gold = 625
	xp = 420
	level = 3
	bottle = 2
	manual_learn = false
	if field.encounter_mode:
		field.hero_items.clear()
		field.scepter = false
		field.select(hero_code, level, false)
	boons.clear()
	aegis_ready = false
	boon_mods = {"hp": 0.0, "mp": 0.0, "mana": 0.0, "ias": 0.0, "speed": 0.0, "armor": 0.0, "dmg": 0.0}
	hp_ratio = 1.0
	mp_ratio = 1.0
	reward_offers.clear()
	reward_claimed = false
	total_time = 0.0
	total_kills = 0
	total_gold = 625
	total_casts = 0
	total_item_uses = 0
	stage_log.clear()
	last_notice = "选择一位 6.83d 英雄开启 8 关试炼（种子 %d）" % seed_value
	# Pick 3 distinct featured heroes across attributes
	var pool := FEATURED_HEROES.duplicate()
	draft_choices.clear()
	while draft_choices.size() < 3 and not pool.is_empty():
		var idx := rng.randi() % pool.size()
		draft_choices.append(pool[idx])
		pool.remove_at(idx)


func start_run(code: String, new_seed := -1) -> bool:
	if not Book.HEROES.has(code): return false
	if new_seed >= 0 or phase != "draft":
		prepare_draft(new_seed if new_seed >= 0 else seed_value)
	hero_code = code
	level = 3
	xp = XP_TABLE[2]
	gold = 625
	total_gold = 625
	stage = 0
	hp_ratio = 1.0
	mp_ratio = 1.0
	field.hero_items.clear()
	field.scepter = false
	field.select(hero_code, level, manual_learn)
	begin_stage(0)
	return true


func begin_stage(stage_idx: int) -> void:
	stage = stage_idx
	phase = "combat"
	bottle = 2
	reward_offers.clear()
	reward_claimed = false
	field.level = level
	if not manual_learn:
		field.ranks = Book.ranks(hero_code, level, false)
	Enemies.spawn_encounter(field, stage, rng, hp_ratio, mp_ratio)
	_apply_boon_buffs()
	if hero_code == "Nfir" and field.ranks[1] > 0:
		# Carry a reasonable baseline of souls proportional to stage progress
		field.Kits.set_souls(field, mini(12 + stage * 4, [15, 22, 29, 36][field.ranks[1] - 1]))
	last_notice = "%s · %s" % [EncounterData.STAGES[stage].name, EncounterData.STAGES[stage].hint]


func _apply_boon_buffs() -> void:
	var h: Dictionary = field.hero
	if boon_mods.hp > 0.0:
		h.max_hp += boon_mods.hp
		h.hp = minf(h.max_hp, h.hp + boon_mods.hp * hp_ratio)
	if boon_mods.mp > 0.0:
		h.max_mp += boon_mods.mp
		h.mp = minf(h.max_mp, h.mp + boon_mods.mp * mp_ratio)
	var mods := {}
	for k in ["mana", "ias", "speed", "armor", "dmg"]:
		if float(boon_mods[k]) != 0.0: mods[k] = boon_mods[k]
	if not mods.is_empty():
		field.buff(h, "试炼祝福", 99999.0, mods, 0)


func step(frames: int) -> void:
	if phase != "combat" or field.paused: return
	var casts_before: float = float(field.state.get("last", {}).get("time", -1.0))
	field.advance(frames)
	var casts_after: float = float(field.state.get("last", {}).get("time", -1.0))
	if casts_after > casts_before + 0.0001:
		total_casts += 1
	_check_combat_outcome()


func _check_combat_outcome() -> void:
	if phase != "combat": return
	var h: Dictionary = field.hero
	if not field.alive(h):
		if aegis_ready:
			aegis_ready = false
			boons.erase("aegis")
			h.hp = h.max_hp * 0.65
			h.mp = h.max_mp * 0.65
			field.purge(h, true, true)
			field.buff(h, "魔免", 2.0, {}, 0)
			field.fx("ring", h.pos, h.pos, 260, Color("ffd671"), 0.6)
			for foe in Enemies.living_enemies(field):
				var push_dir: Vector2 = (Vector2(foe.pos) - Vector2(h.pos)).normalized()
				if push_dir.length() < 0.01: push_dir = Vector2.RIGHT
				foe.pos = Vector2(foe.pos) + push_dir * 180.0
			field.note("不朽之守护触发 · 英雄原地复活！", Color("ffd671"))
			return
		total_time += field.clock
		var enc: Dictionary = field.state.get("encounter", {})
		total_kills += int(enc.get("kills", 0))
		stage_log.append({
			"stage": stage + 1, "name": EncounterData.STAGES[stage].name,
			"result": "阵亡", "time": field.clock, "kills": int(enc.get("kills", 0)),
			"hp_pct": 0, "received": field.received,
		})
		phase = "defeat"
		last_notice = "在第 %d 关阵亡 · 可重开或切回训练场复盘" % (stage + 1)
		return

	if Enemies.living_enemies(field).is_empty():
		_finish_stage()


func _finish_stage() -> void:
	var st: Dictionary = EncounterData.STAGES[stage]
	var enc: Dictionary = field.state.get("encounter", {})
	var mult := 1.35 if "bounty" in boons else 1.0
	var gained_gold: int = roundi((int(enc.get("gold", 0)) + int(st.clear_gold)) * mult)
	var gained_xp: int = int(enc.get("xp", 0)) + int(st.clear_xp)
	gold += gained_gold
	total_gold += gained_gold
	total_kills += int(enc.get("kills", 0))
	total_time += field.clock
	_add_xp(gained_xp)
	var end_hp_pct := roundi(100.0 * float(field.hero.hp) / maxf(1.0, float(field.hero.max_hp)))
	stage_log.append({
		"stage": stage + 1, "name": st.name, "result": "通关",
		"time": field.clock, "kills": int(enc.get("kills", 0)),
		"hp_pct": end_hp_pct, "gold": gained_gold, "xp": gained_xp,
		"received": field.received,
	})
	# Recovery between stages
	if "fountain" in boons:
		hp_ratio = 1.0
		mp_ratio = 1.0
	else:
		hp_ratio = clampf(float(field.hero.hp) / maxf(1.0, float(field.hero.max_hp)) + 0.55, 0.55, 1.0)
		mp_ratio = clampf(float(field.hero.mp) / maxf(1.0, float(field.hero.max_mp)) + 0.65, 0.65, 1.0)

	if stage + 1 >= EncounterData.STAGES.size():
		phase = "victory"
		last_notice = "通关全部 8 关 6.83d 试炼！用时 %.1f 秒，Lv.%d" % [total_time, level]
		return

	phase = "reward"
	_roll_rewards()
	last_notice = "%s 通关！+%d 金、+%d 经验（当前 Lv.%d）" % [st.name, gained_gold, gained_xp, level]


func _add_xp(amount: int) -> void:
	xp += amount
	var new_lv := level
	while new_lv < 25 and xp >= XP_TABLE[new_lv]:
		new_lv += 1
	if new_lv != level:
		level = new_lv
		field.level = level
		if not manual_learn:
			field.ranks = Book.ranks(hero_code, level, false)
		Gear.recalc(field, field.hero, true)


func _roll_rewards() -> void:
	reward_offers.clear()
	var boon_ids := Boons.pick_choices(boons, rng, 2)
	for bid in boon_ids:
		reward_offers.append({"kind": "boon", "id": bid, "title": Boons.POOL[bid].name, "desc": Boons.POOL[bid].desc})
	# Third offer: a free tier-appropriate 6.83d item (or bonus gold if inventory full)
	var target_tier := 1 if stage < 2 else (2 if stage < 4 else (3 if stage < 6 else 4))
	var item_pool := []
	for id in GearData.ORDER:
		if int(GearData.ITEMS[id].tier) == target_tier and id not in field.hero_items:
			item_pool.append(id)
	if not item_pool.is_empty():
		var chosen: String = item_pool[rng.randi() % item_pool.size()]
		var def: Dictionary = GearData.ITEMS[chosen]
		reward_offers.append({"kind": "item", "id": chosen, "title": "战利品 · " + def.name, "desc": def.desc})
	else:
		var extra_boon := Boons.pick_choices(boons + boon_ids, rng, 1)
		if not extra_boon.is_empty():
			var bid: String = extra_boon[0]
			reward_offers.append({"kind": "boon", "id": bid, "title": Boons.POOL[bid].name, "desc": Boons.POOL[bid].desc})


func claim_reward(index: int) -> bool:
	if phase != "reward" or reward_claimed or index < 0 or index >= reward_offers.size():
		return false
	var offer: Dictionary = reward_offers[index]
	if offer.kind == "item":
		if field.hero_items.size() >= Gear.MAX_SLOTS:
			# Full inventory -> convert free drop to 65% gold value
			var refund := roundi(float(GearData.ITEMS[offer.id].price) * 0.65)
			gold += refund
			total_gold += refund
			last_notice = "装备栏已满，%s 已折算为 +%d 金" % [GearData.ITEMS[offer.id].name, refund]
		else:
			field.equip_item(offer.id)
			last_notice = "已装备战利品：%s" % GearData.ITEMS[offer.id].name
	else:
		var bid: String = offer.id
		if bid not in boons: boons.append(bid)
		match bid:
			"aegis": aegis_ready = true
			"wisdom": _add_xp(600)
			"midas":
				gold += 750
				total_gold += 750
			"vitality": boon_mods.hp += 250.0
			"clarity":
				boon_mods.mp += 220.0
				boon_mods.mana += 3.0
			"alacrity":
				boon_mods.ias += 25.0
				boon_mods.speed += 25.0
			"iron_skin": boon_mods.armor += 5.0
			"focus": boon_mods.dmg += 22.0
		last_notice = "已获得祝福：%s" % Boons.POOL[bid].name
	reward_claimed = true
	return true


func buy_item(item_id: String) -> bool:
	if phase != "reward" or not GearData.ITEMS.has(item_id): return false
	var quote := GearData.upgrade_cost(item_id, field.hero_items)
	var cost: int = int(quote.cost)
	var consumed: Array = quote.consumed
	if gold < cost:
		last_notice = "金币不足：需要 %d 金（当前 %d 金）" % [cost, gold]
		return false
	if consumed.is_empty() and field.hero_items.size() >= Gear.MAX_SLOTS:
		last_notice = "装备栏已满（6/6），请先出售一件装备或合成升级"
		return false
	gold -= cost
	for part in consumed:
		var idx := field.hero_items.find(part)
		if idx >= 0: field.unequip_item(idx)
	field.equip_item(item_id)
	last_notice = "已购入 %s（-%d 金）" % [GearData.ITEMS[item_id].name, cost]
	return true


func sell_item(slot_idx: int) -> bool:
	if phase != "reward" or slot_idx < 0 or slot_idx >= field.hero_items.size(): return false
	var id: String = field.hero_items[slot_idx]
	var refund: int = roundi(float(GearData.ITEMS[id].price) * 0.5)
	field.unequip_item(slot_idx)
	gold += refund
	last_notice = "已出售 %s（+%d 金）" % [GearData.ITEMS[id].name, refund]
	return true


func next_stage() -> bool:
	if phase != "reward": return false
	begin_stage(stage + 1)
	return true


func drink_bottle() -> bool:
	if phase != "combat" or bottle <= 0 or not field.alive(field.hero):
		return false
	bottle -= 1
	var h: Dictionary = field.hero
	field.heal(h, h.max_hp * 0.38, false)
	field.heal(h, h.max_mp * 0.45, true)
	field.fx("ring", h.pos, h.pos, 95, Color("72e5aa"), 0.4)
	field.note("魔瓶回复 · 剩余 %d 口" % bottle, Color("72e5aa"))
	return true


func use_item(slot_idx: int, point := Vector2.INF, selected := {}) -> bool:
	if phase != "combat": return false
	var ok: bool = field.use_item(slot_idx, point, selected)
	if ok: total_item_uses += 1
	return ok


func export_lab_snapshot() -> Dictionary:
	var target_id: String = field.target_code if Book.HEROES.has(field.target_code) else "H000"
	return {
		"code": hero_code,
		"level": level,
		"manual": manual_learn,
		"ranks": field.ranks.duplicate(),
		"bonus": field.bonus,
		"scepter": field.scepter,
		"items": field.hero_items.duplicate(),
		"target_code": target_id,
		"stage_name": EncounterData.STAGES[clampi(stage, 0, EncounterData.STAGES.size() - 1)].name,
	}
