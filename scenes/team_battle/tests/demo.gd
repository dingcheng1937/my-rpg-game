extends SceneTree
const Arena = preload("res://scenes/team_battle/main.tscn")
class Overlay extends "res://scenes/auto_battle/paint.gd":
	var point := Vector2(610,505)
	var label := "领军演武"
	var line := "带同一支军团打两场，试一次临场换位。"
	var held := false
	var ring := 0
	func _process(_dt):
		if ring > 0: ring -= 1
		queue_redraw()
	func _draw():
		draw_rect(Rect2(0,720,1280,80),Color("09141c"))
		draw_rect(Rect2(0,720,1280,2),BRASS)
		frame(Rect2(28,737,171,46),Color("173532"),Color("407b70"),9)
		text(label,Vector2(114,760),21,TEAM[0],true,true)
		text(line,Vector2(225,760),22,PAPER,true)
		if held or ring>0:
			var r := 15.0 if held else 12.0+(12-ring)*1.5
			draw_circle(point,r,Color(GOLD,0.17))
			draw_arc(point,r,0,TAU,36,GOLD,2,true)
		var polygon := PackedVector2Array([point,point+Vector2(2,22),point+Vector2(7,17),
			point+Vector2(13,26),point+Vector2(17,24),point+Vector2(12,15),point+Vector2(20,15),point])
		draw_polyline(polygon,INK,4,true)
		draw_colored_polygon(polygon,GOLD if held else Color.WHITE)

var game
var overlay := Overlay.new()
var frames := 0

func _initialize() -> void:
	root.content_scale_size=Vector2i(1280,800)
	call_deferred("_play")

func _hold(n: int) -> void:
	for i in n:
		await process_frame
		frames+=1

func _point(p: Vector2) -> void:
	overlay.point=p
	var motion := InputEventMouseMotion.new()
	motion.position=p
	root.push_input(motion,true)

func _move(p: Vector2, n: int) -> void:
	var start := overlay.point
	for i in n:
		_point(start.lerp(p,smoothstep(0.0,1.0,(i+1.0)/n)))
		await _hold(1)

func _press(down: bool,button := MOUSE_BUTTON_LEFT) -> void:
	var click := InputEventMouseButton.new()
	click.position=overlay.point
	click.button_index=button
	click.pressed=down
	if down: overlay.ring=12
	if button==MOUSE_BUTTON_LEFT: overlay.held=down
	root.push_input(click,true)

func _click() -> void:
	_press(true)
	await _hold(3)
	_press(false)

func _key(k: Key) -> void:
	var event := InputEventKey.new()
	event.pressed=true
	event.keycode=k
	root.push_input(event,true)

func _story(heading: String,detail: String) -> void:
	print("Frame ",frames," ",heading," ",detail)
	overlay.label=heading
	overlay.line=detail

func _skip_to(t: float) -> void:
	game.muted=true
	game.advance(t-game.battle.elapsed())
	game.muted=false

func _expect(ok: bool,reason: String) -> void:
	if not ok:
		printerr("FAIL: ",reason, " ",game.phase," ",game.battle.now_us)
		quit(2)


func _play() -> void:
	game=Arena.instantiate()
	root.add_child(game)
	root.add_child(overlay)
	var h = game.hud
	_point(Vector2(660,521))
	_story("选择军团","点「军团 10 对 10」，选择烬林术士，对阵铁誓卫士。")
	await _hold(25)
	await _move(h.PICK.legion.get_center(),28)
	await _click()
	await _hold(25)
	await _move(h.PICK.muster.get_center(),27)
	await _click()
	_story("查看敌阵","敌方卫士守在第 3 行。双方英雄用开局装备，士兵都为 1 级。")
	await _move(Vector2(944,350),23)
	await _hold(56)
	_story("招募 9 人","用推荐阵容补满。5 名盾卫在前，狙击手和治疗者在后。")
	await _move(h.CAMP.fill.get_center(),22)
	await _click()
	_expect(game.army.full(),"quota")
	await _hold(44)
	await _move(h.CAMP.deploy.get_center(),21)
	await _click()
	_story("确认站位","悬停看首击。向下滚动可查看第 4 行，最后有人的一行始终固定。")
	await _move(Vector2(457,251),24)
	await _hold(30)
	_press(true,MOUSE_BUTTON_WHEEL_DOWN)
	await _hold(28)
	_press(true,MOUSE_BUTTON_WHEEL_UP)
	await _hold(16)
	await _move(h.PLAN.go.get_center(),22)
	await _click()
	_story("首局  ·  自动","默认半速，无人指挥。红色倒计时标出未来 3 秒会阵亡的友军。")
	await _move(Vector2(685,333),18)
	await _hold(117)
	_story("第一局战果","跳过中段。术士已经阵亡，两名治疗者坚持到了最后。")
	_skip_to(23.2)
	await _hold(97)
	_expect(game.phase=="result" and game.current.alive[0]==2,"first result")
	await _move(h.END.go.get_center(),36)
	await _hold(26)
	await _click()
	_story("原样再战","阵容不动。再次开战后按 → 单步，到 4.10 秒停下。")
	await _move(h.FIGHT.step.get_center(),21)
	for i in 10:
		if game.battle.now_us>=4100000: break
		_key(KEY_RIGHT)
		await _hold(11)
	_expect(game.paused and game.battle.now_us==4100000,"step to 4.10")
	await _move(Vector2(461,259),20)
	_story("危急  ·  盾卫2","第 2 行盾卫只剩 11.36 生命，约 0.18 秒后将被击倒。")
	await _hold(86)
	_press(true)
	_story("战术换位","把盾卫2 拖到固定的第 5 行后排，先别松手。")
	await _move(Vector2(224,471),50)
	_expect(game.drop_id==8 and game.swap_preview.after.front().hp==24.0,"forecast")
	await _hold(36)
	_story("先看预览","左下角显示，换位后治疗者2 能承受 62 点伤害，剩下 24 点生命。")
	await _hold(103)
	_press(false)
	_expect(game.battle.swaps==1 and game.paused,"swap")
	await _move(h.FIGHT.step.get_center(),21)
	await _click()
	_expect(game.battle.units[8].hp==24.0 and game.battle.units[3].hp>0,"rescue")
	_story("两人都活着","单步验证成功。换位由全队共用，6 战斗秒后可再次使用。")
	await _move(Vector2(461,260),23)
	await _hold(57)
	await _move(h.FIGHT.pause.get_center(),22)
	await _click()
	await _hold(47)
	_story("第二局战果","跳过中段。盾卫2 反击收尾，术士这次也活了下来。")
	_skip_to(15.25)
	await _move(Vector2(683,407),18)
	await _hold(92)
	_expect(game.phase=="result" and game.current.alive[0]==5 and game.previous.alive[0]==2,"comparison")
	_story("只换位一次","我方存活从 2 人增至 5 人，剩余生命从 146.64 增至 320.25。")
	await _move(Vector2(637,282),24)
	await _hold(114)
	print("DEMO PASS frames=",frames)
	quit()
