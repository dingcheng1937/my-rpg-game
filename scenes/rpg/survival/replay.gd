extends RefCounted
## Optional headless playback. Only key and pointer events enter the scene.
## The same main scene, viewport, fixed steps and menus run in the executable.
const TAPE := "survival-replay.txt"
const ROGUE_TAPE := "survival-rogue-replay.txt"
const PERIOD := 0.1
var step := 0
var inputs := 0
var waves := 0
var incoming := false
var sales := 0
var gear := []
var cooldowns := {}
var activations := 0
var last_battle
var history := []
var watching := []
var last_offer := 0


func _spell(kind: String, _pos: Vector2, _to: Vector2, _value: float, actor: Dictionary) -> void:
	if not kind.begins_with("cast_"): return
	print("Replay spell %.2f " % last_battle.clock,actor.name," ",actor.build.skill_rows[actor.action].name)


static func feed(viewport: Viewport, token: String) -> bool:
	var event: InputEvent
	if token.contains(","):
		if token[0] not in ["l","r","d","m","u"]: return false
		var xy := token.substr(1).split(",")
		if xy.size()!=2 or not xy[0].is_valid_int() or not xy[1].is_valid_int(): return false
		var point := Vector2(int(xy[0]),int(xy[1]))
		if token[0]=="m":
			var motion := InputEventMouseMotion.new()
			motion.button_mask = MOUSE_BUTTON_MASK_LEFT
			motion.position = point
			viewport.push_input(motion,true)
			return true
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_RIGHT if token[0]=="r" else MOUSE_BUTTON_LEFT
		click.position = point
		if token[0] in ["d","u"]:
			click.pressed = token[0]=="d"
			click.button_mask = MOUSE_BUTTON_MASK_LEFT if click.pressed else 0
			viewport.push_input(click,true)
			return true
		event = click
	else:
		var key := InputEventKey.new()
		key.ctrl_pressed = token.begins_with("+")
		key.keycode = OS.find_keycode_from_string(token.trim_prefix("+"))
		if not key.keycode: return false
		event = key
	for down in [true,false]:
		event.pressed = down
		viewport.push_input(event,true)
	return true


func _health(b) -> int:
	var total := 0.0
	for h in b.party: total += maxf(0,h.hp)
	return roundi(total)


func _observe(game) -> void:
	var b = game.battle
	if b!=last_battle:
		last_battle = b
		last_offer = 0
		if b.rogue:
			for a in b.actors: a.cue.connect(_spell.bind(a.hero))
		waves = 0
		incoming = false
		gear.clear()
		history.clear()
		watching.clear()
		cooldowns.clear()
		sales = 0
		activations = 0
		print("Replay scene ",game.panel," ",b.clock," gold=",b.loadout.gold," picks=",b.growth.picks,
			" kills=",b.kills," chests=",b.chests.size()," groups=",game.groups.size()," hunts=",b.hunts,
			" seed=",b.seed_used," bag=",b.loadout.bag.size()," roles=",b.roster)
	if b.rogue and game.panel=="draft" and not b.growth.pending.is_empty() and last_offer!=b.growth.pending.front():
		last_offer = b.growth.pending.front()
		print("Replay offer ",last_offer," xp=",b.loadout.xp," cards=",b.growth.choices.map(func(id): return b.growth.rows[id].name))
	for h in b.party:
		var slot: int = h.party_index
		if gear.size()<=slot: gear.append([])
		# Targeted items may have to close the distance before activation.
		for piece in h.build._worn:
			if piece.is_empty(): continue
			if cooldowns.get(piece.uid,0.0)<=0 and piece.cd>0:
				activations += 1
				print("Replay use %.2f " % b.clock,h.name," ",piece.item," team_hp=",_health(b))
			cooldowns[piece.uid] = piece.cd
		if gear[slot]!=h.build.gear:
			gear[slot] = h.build.gear.duplicate()
			print("Replay gear ",h.name," ",gear[slot]," gold=",b.loadout.gold)
	if b.incoming!=Vector2.ZERO and not incoming:
		print("Replay warning %.2f " % b.clock,b.next_captain().name," ",b.incoming)
	incoming = b.incoming!=Vector2.ZERO
	if waves!=b.hunts:
		waves = b.hunts
		for g in b.squads:
			if not g.boss or g.wave!=waves: continue
			var hidden: bool = g.members.all(func(u): return not b.visible_at(u.pos))
			history.append(g.record)
			watching.append(g)
			print("Replay wave %.2f " % g.departure,g.title," hidden=",hidden," level=",g.level," items=",g.record.gear)
	for g in watching.duplicate():
		var lead: Dictionary = g.members[0]
		if lead.hp<=0 or not b.squads.has(g):
			watching.erase(g)
		elif lead.cast!="":
			print("Replay contact ",g.wave," ",lead.name," ",lead.cast," at=",Vector2i(lead.pos)," time=%.2f" % b.clock)
			watching.erase(g)
	if b.phase=="lost" and game.panel=="result":
		var potions := 0
		var interrupts := 0
		for a in b.actors:
			potions += a.hero.potions_used
			interrupts += a.interrupts
		print("Replay wipe %.2f " % b.clock,"alive=",b._living().size()," level=",b.loadout.level,
			" picks=",b.growth.picks," kills=",b.kills," chests=",b.loot.claimed," sales=",sales," rests=",b.rests,
			" potions=",potions," activations=",activations," interrupts=",interrupts," cleared=",b.defeated_hunts)
		for record in history:
			print("Replay captain ",record.hero," spells=",record.spells," cleared=%.2f" % record.cleared_at)


func play(game, rogue_tape := ROGUE_TAPE) -> bool:
	# The input file lives next to the staged executable only during verification.
	var directory := OS.get_executable_path().get_base_dir()
	if OS.has_feature("editor"): directory = ProjectSettings.globalize_path("res://").path_join("tools/rpg")
	var file := FileAccess.open(directory.path_join(rogue_tape if game.battle.rogue else TAPE),FileAccess.READ)
	if not file: return false
	_observe(game)
	while not file.eof_reached():
		var line := file.get_line().strip_edges()
		if line.is_empty() or line.begins_with("#"): continue
		var events := line.split(" ",false)
		if events.size()<2 or not events[0].is_valid_int(): return false
		var until := int(events[0])
		if until<step or until>36000: return false
		while step<until:
			var active: bool = game.battle.phase=="fight"
			game._process(PERIOD)
			step += 1
			if active: _observe(game)
		for i in range(1,events.size()):
			var run = game.battle
			var before: int = run.loadout.gold
			var paused: bool = game.tactical_pause
			if not feed(game.get_viewport(),events[i]): return false
			inputs += 1
			if paused!=game.tactical_pause:
				print("Replay pause ",game.tactical_pause," time=%.2f" % run.clock," step=",step)
			if run.loadout.gold>before: sales += 1
			_observe(game)
	print("Replay complete ",inputs," inputs, ",step," steps, panel=",game.panel," team_hp=",_health(game.battle))
	return inputs>0
