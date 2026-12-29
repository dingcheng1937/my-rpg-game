extends RefCounted
## Plays the left hero using standard commands, both in tests and in the match recording.
const Battle = preload("res://scenes/frontline/battle.gd")
const DT := 1.0 / 60.0

var plan: Array
var spent := 0
var recovery := false
const AIM_WINDOW := Battle.SEAL_DELAY + 0.45
var warning_time := 0.0
var warning_pos := Vector2.ZERO


func _init(b: Battle) -> void:
	plan = Battle.Rival.MAGE_SKILLS if b.hero_id == "ninja_mage" else [0,1,0,2,0,3,0,1,1,1,3,2,2,2,3]
	b.cue.connect(_observe)


func _observe(kind: String, pos: Vector2, _end: Vector2, _size: float) -> void:
	if kind == "enemy_seal_aim":
		warning_time = AIM_WINDOW
		warning_pos = pos


func step(b: Battle, frame: int) -> void:
	var mage := b.hero_id == "ninja_mage"
	var h := b.hero
	var foe := b.rival
	if warning_time>0:
		if is_equal_approx(warning_time,AIM_WINDOW-0.2) and b.center(h).distance_to(warning_pos)<68:
			var escape: Vector2 = b.center(h)-warning_pos
			if escape.length()<5: escape = Vector2.UP if h.pos.y>280 else Vector2.DOWN
			b.issue(h.pos+escape.normalized()*86)
		warning_time -= DT
	if frame%12==0:
		if spent<plan.size() and b.can_learn(h,plan[spent]) and b.learn(plan[spent]): spent += 1
		if b.at_base():
			for i in 6:
				var item := b.Shop.lane_purchase(b.hero_id,b.inventory,b.coins)
				if item < 0 or not b.buy(item): break
		if h.hp<h.max_hp*(0.35 if mage else 0.33) or (mage and h.mp<90 and h.pos.x<705): recovery = true
		if h.hp>h.max_hp*0.90 and h.mp>h.max_mp*0.75: recovery = false
		if recovery and h.hp>0 and h.cast_slot<0:
			if not b.at_base() and b.recall_left<=0:
				if not b.visible_to(1,h): b.recall()
				else: b.issue(Vector2(105,465))
		elif h.hp>0 and h.stun<=0 and h.cast_slot<0 and warning_time<=0:
			var dist: float = h.pos.distance_to(foe.pos)
			var fighting: bool = b.visible_to(0,foe) and foe.hp>0 and dist<maxf(235,b.reach(3) if mage else 0)
			var victim: Dictionary = foe if fighting else b._ids.get(b.attack_target,{})
			var fort: Dictionary = b.towers[1] if b.towers[1].hp>0 else b.cores[1]
			var cover := b.units.any(
				func(v): return v.team==0 and v.hp>0 and v.kind in Battle.LANE_UNITS and v.pos.distance_to(fort.pos)<fort.range)
			var gap: float = h.pos.distance_to(fort.pos)
			if fort.hp <= h.dmg * (0.5 if h.slow > 0 else 1.0) and gap < fort.range + 100 and h.hp > fort.dmg:
				b.issue(b.center(fort))
			elif mage and not cover and gap < fort.range + 12:
				if b.can_cast(h,0) and not victim.is_empty() and victim.team == 1 and not victim.building:
					b.cast(0,b.center(victim))
				else:
					b.issue(Vector2(fort.pos.x - fort.range - 82,500))
			elif gap < fort.range and not cover and h.hp < h.max_hp * 0.6:
				b.issue(Vector2(fort.pos.x - fort.range - 52,496))
			elif cover and gap < h.range+30 and (not mage or not fighting or not b.can_cast(h,0)):
				b.issue(b.center(fort))
			elif h.windup<0:
				if not victim.is_empty() and victim.team==1 and not victim.building:
					var point := b.center(victim)
					if mage and fighting and foe.moving: point += foe.dir * 24.0
					if mage:
						if fighting and b.can_cast(h,3) and dist<=b.reach(3) and foe.hp<=b.power(3)*(1.0 if h.scepter else 0.75):
							b.cast(3,b.center(foe))
						elif b.can_cast(h,0): b.cast(0,point)
						elif fighting and b.can_cast(h,1) and dist<b.reach(1): b.cast(1,point)
					else:
						if fighting and dist<127 and h.souls>=6 and b.can_cast(h,3): b.cast(3,h.pos)
						else:
							for i in [1,0,2]:
								if b.can_cast(h,i) and (b.center(h)+h.dir*b.reach(i)).distance_to(point)<75:
									b.cast(i,point)
									break
				if h.cast_slot<0:
					if fighting and foe.pos.x<785 and h.hp>160: b.issue(b.center(foe))
					elif b._order != "advance": b.issue(Vector2(1220,470),true)
