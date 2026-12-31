extends SceneTree

const Field := preload("res://scenes/hero_lab/field.gd")
const Commands := preload("res://scenes/hero_lab/tests/commands.gd")
var failures := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ",label)


func _init() -> void:
	call_deferred("run")


func run() -> void:
	var f := Field.new()
	var selection := OS.get_cmdline_user_args()
	var kits := 0
	var attempts := 0
	for id in f.Book.HEROES:
		if not selection.is_empty() and id not in selection: continue
		check(f.Kits.ROUTES.has(id) or id in ["Nfir","H004"],id+" registered")
		kits += 1
		for staff in [false,true]:
			f.scepter = staff
			f.pack = true
			f.target_code = "H004" if id=="E02X" else "H000"
			f.select(id,25,false)
			for i in 4:
				f.reset(200 if not staff else 450)
				var s: Dictionary = f.casts[i]
				var step: String = id+" "+s.id
				check(s.rank>0 and not s.tip.is_empty(),step+" skill metadata")
				if s.passive: continue
				f.hero.hp *= 0.75
				f.hero.mp = maxf(s.cost,f.hero.max_mp)
				f.dummy.hp = 20000
				f.dummy.max_hp = 20000
				f.dummy.mp *= 0.7
				var point := Commands.prepare(f,f,s)
				f.state.erase("last")
				var ok := f.cast(i,point)
				check(ok,step+" refused "+f.message)
				attempts += 1
				f.advance(150)
				check(f.state.get("last",{}).get("name","")==s.label,step+" no release "+f.message)
				if f.state.get("channel_until",0.0) <= f.clock: f.attack()
				f.advance(100)
				if f.alive(f.hero) and f.alive(f.dummy): f.strike(f.dummy,f.hero)
				f.advance(140)
				check(is_finite(f.total) and f.total>=0 and f.hero.mp >= -0.01,step+" finite")
				for u in f.units:
					check(u.pos.is_finite() and is_finite(u.hp) and is_finite(u.mp),step+" unit state")
			f.reset()
			check(f.hits==0 and f.clock==0 and f.action.is_empty(),id+" reset")
	if selection.is_empty(): check(attempts==739,"all active primary slots")
	print("Trained ",kits," heroes, ",attempts," basic command trials")
	check(kits==(112 if selection.is_empty() else selection.size()),"route coverage")
	print("roster: failures=",failures)
	quit(int(failures>0))
