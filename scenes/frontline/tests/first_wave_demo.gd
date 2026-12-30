extends "res://scenes/frontline/tests/ui_test.gd"
## Capture with --fixed-fps 30 --write-movie <file>.avi. Only the regular
## viewport commands are used. Combat, the rival and all rewards are live.
const First := preload("res://scenes/frontline/first_wave.tscn")
const FPS := 30
var _cursor := Vector2(640,500)
var _casts := {}
var _seen_soul := false
var _seen_line := false
var _seen_stun := false
var _stomp := false
var _chapter := "01   影魔    /    三段影压与收魂"
var _input_line := ""
var _remaining := 0


func _run() -> void:
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280,720)
	game = First.instantiate()
	root.add_child(game)
	game.set_process(false)
	game.muted = true
	game.hud.draw.connect(_legend)
	_key(KEY_3)
	for frame in range(-45,335):
		match frame:
			0: _key(KEY_SPACE)
			3: _point(541,415,true)
			126: _key(KEY_W)
			147: _key(KEY_Q)
			168: _key(KEY_E)
			218: _key(KEY_R)
			288: _point(468,437,true)
		await _tick(frame)
	_snapshot("影魔")
	_check(game.sim.hero.last_hits==4 and game.sim.hero.souls==4 and game.sim.records[0].xp==227,"Four souls and full experience")
	_chapter = "02   火女    /    连招与补刀"
	_key(KEY_F10)
	for frame in 370:
		match frame:
			3: _point(510,413,true)
			115: _key(KEY_W)
			121: _point(660,393)
			138: _key(KEY_Q)
			143: _point(768,402)
			185: _key(KEY_R)
			189: _enemy()
			225: _enemy(true)
			266: _point(574,281,true)
			306: _wild()
		await _tick(frame)
	_snapshot("火女")
	_check(game.sim.duel_kills>0 and game.sim.hero.last_hits>0 and game.sim.records[0].camps>0,"Hero kill and camp bounty")
	_chapter = "03   半人马    /    双方争野"
	_key(KEY_F9)
	game.sim.cue.connect(_cue)
	for frame in 345:
		match frame:
			4: _point(587,240,true)
			157: _key(KEY_Q)
			163: _point(656,173)
			194: _wild()
			232: _key(KEY_W)
			236: _point(639,209)
			290: _point(481,385,true)
		await _tick(frame)
	_snapshot("营地")
	_check(_stomp and game.sim.records[0].xp==20 and game.sim.records[1].camps==1,"Stomp and contested outrunner")
	_key(KEY_K)
	for frame in 175:
		if frame == 85: _point(463,126)
		await _tick(-1)
	_check(game.panel_index==1 and game.comparisons.all(func(row): return row[3]),"In-game measurements")
	_check(_seen_soul and _seen_line and _seen_stun and _casts.size()==7,"All active spells, tracking souls and stun")
	print("Demo coverage: souls=",_seen_soul," lines=",_seen_line," stun=",_seen_stun," stomp=",_stomp," casts=",_casts)
	game.queue_free()
	for i in 3: await process_frame
	quit(1 if errors else 0)


func _cue(kind: String, _pos: Vector2, _to: Vector2, _value: float) -> void:
	if kind=="stomp": _stomp=true


func _legend() -> void:
	if game.overlay!="" or game.sim.phase!="fight": return
	var hud = game.hud
	hud._panel(Rect2(24,78,292,41),hud.INK,hud.BRASS,6)
	hud._text(_chapter,41,98,17,hud.IVORY,false,true)
	if _remaining>0:
		hud._panel(Rect2(24,124,189,32),hud.INK,hud.EDGE,5)
		hud._text(_input_line,41,140,15,hud.MINT,false,true)


func _key(code: Key, ctrl := false) -> void:
	super(code,ctrl)
	var slot: int = game.SKILL_KEYS.find(code)
	_input_line = OS.get_keycode_string(code)
	if slot >= 0: _input_line += "    "+game.sim.skill(slot).name
	if code==KEY_F10: _input_line += "    换人开局"
	if code==KEY_F9: _input_line += "    同预设重开"
	_remaining = 34


func _point(x: float, y: float, right := false) -> void:
	_cursor = Vector2(x,y)
	if right:
		_input_line = "右键    移动" if game.sim.pick(_cursor).is_empty() else "右键    攻击"
	elif game.aiming>=0:
		_input_line += "  ·  左键"
	_remaining = 34
	_click(_cursor,right)


func _enemy(right := false) -> void:
	var b = game.sim
	if b.visible_to(0,b.rival) and b.rival.hp>0:
		var p: Vector2 = b.center(b.rival)
		_point(p.x,p.y,right)


func _wild() -> void:
	for u in game.sim.units:
		if u.kind=="outrunner" and u.hp>0 and u.seen:
			var p: Vector2 = game.sim.center(u)
			_point(p.x,p.y,true)
			return


func _tick(frame: int) -> void:
	if game.overlay=="pause": _key(KEY_ESCAPE)
	_remaining -= 1
	game._process(1.0/FPS)
	game.cursor = _cursor
	game._refresh(0.0)
	var b = game.sim
	if not game.fx.souls.is_empty(): _seen_soul=true
	if not game.fx.requiem.is_empty(): _seen_line=true
	if b.rival.stun>0: _seen_stun=true
	for i in 4:
		if b.cooldowns[i]>0: _casts[b.skill(i).name] = true
	if frame>=0 and frame%30==0 and "--trace" in OS.get_cmdline_user_args():
		print(frame," player ",b.hero.pos.round()," hp ",int(b.hero.hp)," foe ",b.rival.pos.round()," hp ",int(b.rival.hp)," cs ",b.hero.last_hits," souls ",b.hero.souls," ",b.rival_state," cd ",b.cooldowns.map(func(v):return ceili(v)))
	await process_frame


func _snapshot(label: String) -> void:
	var b=game.sim
	print("Demo ",label," at ",b.ticks," hp=",int(b.hero.hp)," kills=",b.duel_kills," last hits=",b.hero.last_hits," wild=",b.records[0].camps," xp=",b.records[0].xp," souls=",b.hero.souls)
