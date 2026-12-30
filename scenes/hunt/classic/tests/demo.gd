extends "res://scenes/hunt/classic/tests/controls.gd"
## 30 fps offline viewport recording. The actor, enemy AI, rewards and timing
## use the shipped scene. Every command below passes through Main._input.
const FPS := 30
var mark := Vector2(487,410)
var number := 1
var headline := "火女   /   清理首营"
var detail := "空格出发，右上方有一队盾卫"
var frames := 0
var click_time := -100
var right_click := false
var history := {}
var legend


class Legend extends "res://scenes/arena_trial/hud.gd":
	func _draw() -> void:
		pass


func _run() -> void:
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280,720)
	_setup()
	game.set_process_input(false)
	legend = Legend.new()
	game.add_child(legend)
	legend.z_index=100
	legend.draw.connect(_caption)
	await _hold(2)
	_point(Vector2(322,206))
	await _hold(57)
	_key(KEY_SPACE)
	_key(KEY_SPACE,false)
	game.battle.cue.connect(_observe)
	await _lina()
	if not errors: await _shadow()
	if not errors: await _centaurs()
	if not errors: await _teams()
	print("Hunt recording: %d frames, %d checks, %d failures" % [frames,checks,errors])
	game.queue_free()
	for i in 3: await process_frame
	quit(1 if errors else 0)


func _observe(kind: String, pos: Vector2, _to: Vector2, _value: float) -> void:
	if kind in ["raze","red_raze","seal_hit","earth","soul","lightning"]:
		history[kind] = pos


func _point(p: Vector2, right := false) -> void:
	mark=p
	game.cursor=p
	click_time=frames
	right_click=right
	_click(p,right)


func _caption() -> void:
	var ui = legend
	if game.gear.visible: return
	var p := Vector2(18,78)
	if game.battle.phase=="ready": p.x=455
	elif not game.screen.is_empty(): p=Vector2(451,3)
	elif game.field.map_rect.position.x<640: p.x=886
	var box := Rect2(p,Vector2(376,68))
	ui._panel(box,Color("0b1d22"),ui.TRIM)
	ui.draw_rect(Rect2(p+Vector2(11,12),Vector2(43,44)),ui.INNER)
	ui._label("%02d"%number,p.x+32,p.y+33,20,ui.GOLD,true,true)
	ui._label(headline,p.x+68,p.y+20,17,ui.PAPER,false,true,293)
	ui._label(detail,p.x+68,p.y+46,14,ui.TEAL,false,false,293)
	if mark==Vector2.ZERO: return
	var t := (frames-click_time)/14.0
	if t<1:
		var color: Color = ui.GOLD if right_click else ui.TEAL
		ui.draw_circle(mark,5+23*t,Color(color,1-t),false,3)
	var pointer := PackedVector2Array([mark,mark+Vector2(3,18),mark+Vector2(7,13),mark+Vector2(12,21),mark+Vector2(15,19),mark+Vector2(10,11),mark+Vector2(17,10)])
	ui.draw_colored_polygon(pointer,ui.PAPER)
	pointer.append(mark)
	ui.draw_polyline(pointer,ui.INK,2)


func _hold(count: int) -> void:
	for i in count:
		if game.screen=="pause": _key(KEY_ESCAPE)
		game._process(1.0/FPS)
		game.cursor=mark
		game.field.aim_point=mark-game.field.position
		game.field.hover_id=-1
		game.hud.queue_redraw()
		legend.queue_redraw()
		frames+=1
		await process_frame


func _chapter(n: int, title: String, subtitle: String) -> void:
	number=n
	headline=title
	detail=subtitle
	print("Frame %d %s   t=%.2f   %s  %s  kills=%d" % [frames,title,game.battle.clock,game.screen,game.battle.hero.pos.round(),game.battle.kills])


func _pick_card(id: int) -> void:
	var option: int = game.loadout.choices.find(id)
	_check(game.screen=="draft" and option>=0 and game.loadout.xp==230,"honest shield camp draft")
	if option<0: return
	mark=Vector2(335+328*option,370)
	await _hold(46)
	_key(KEY_1+option)
	await _hold(14)


func _lina() -> void:
	var b = game.battle
	mark=b.squads[0].members[0].pos+game.field.position
	detail="Q   龙破斩，走进射程后出手"
	_key(KEY_Q)
	await _hold(18)
	_point(mark)
	await _hold(48)
	mark=Vector2(962,317)
	for i in 190:
		if game.screen=="draft": break
		await _hold(1)
	_chapter(2,"火女   /   学习影压","二级三选一，选带有影魔标记的卡")
	_check(b.kills==3,"Lina defeated the guards")
	await _pick_card(A.RAZE)
	if errors: return
	detail="→ 选择中影压，W 装配"
	_key(KEY_RIGHT)
	mark=Vector2(658,255)
	await _hold(44)
	_key(KEY_W)
	_check(game.loadout.slots[1]==A.MIDDLE,"equipped the middle blast")
	detail="点击宝箱走近，挑一件掉落装备"
	await _hold(10)
	_point(b.chests[0].pos+game.field.position+Vector2.UP*12)
	for i in 130:
		if game.gear.visible: break
		await _hold(1)
	_check(game.gear.visible,"loot panel")
	if errors: return
	await _hold(44)
	_key(KEY_1)
	_chapter(3,"火女   /   转身影压","右键走向树边，按住空格预览")
	var tree: Vector2=b.SPAWN+Vector2(-103,-125)
	_point(tree+game.field.position,true)
	await _hold(24)
	_key(KEY_SPACE)
	for i in 154:
		if b.hero.pos.distance_to(tree)<4: break
		await _hold(1)
	_key(KEY_S)
	mark=game.VIEW.get_center()+Vector2(212,45)
	await _hold(25)
	detail="鼠标在右，W 沿英雄朝向在左侧爆发"
	var p: Vector2=b.hero.pos+b.hero.dir*A.Skills.RANGES[1]
	_key(KEY_W)
	await _hold(21)
	_key(KEY_SPACE,false)
	_check(p.x<b.hero.pos.x and p.distance_to(history.get("raze",Vector2.ZERO))<0.01,"Lina raze opposite cursor")
	await _hold(32)


func _shadow() -> void:
	_key(KEY_F10)
	var b = game.battle
	b.cue.connect(_observe)
	_chapter(4,"影魔   /   同局换人","F10 换人，右键追击盾卫队长")
	var captain: Dictionary=b.squads[0].members[0]
	_key(KEY_SPACE)
	await _hold(23)
	_point(captain.pos+game.field.position,true)
	for i in 80:
		if b.hero.pos.distance_to(captain.pos)<=211: break
		await _hold(1)
	detail="E 远影压，W 中影压，三段独立冷却"
	_key(KEY_E)
	await _hold(21)
	_key(KEY_SPACE,false)
	_key(KEY_W)
	await _hold(23)
	for i in 135:
		if game.screen=="draft": break
		await _hold(1)
	_check(b.kills==3,"Shadow defeated guards")
	detail="二级学光击阵，替换 W 的中影压"
	await _pick_card(Book.SEAL)
	if errors: return
	mark=Vector2(553,380)
	await _hold(35)
	_key(KEY_W)
	_check(game.loadout.slots.slice(0,4)==[A.RAZE,Book.SEAL,A.FAR,-1],"W changed")
	mark=Vector2(592,459)
	detail="近、远影压仍然可用，中影压留在技能库"
	await _hold(31)
	# Skip uneventful walking time in the edit. Keep every simulation tick.
	_advance(306)
	_key(KEY_K)
	await _hold(15)
	_chapter(5,"影魔   /   脱战换位","K 选中影压，R 补回，原冷却继续")
	_point(Vector2(338,201))
	await _hold(32)
	_key(KEY_R)
	await _hold(24)
	_key(KEY_K)
	_check(game.loadout.slots[3]==A.MIDDLE and b.hero.cd[3]>0,"R keeps the cooldown")
	await _hold(31)


func _centaurs() -> void:
	var b=game.battle
	_chapter(6,"半人马   /   引出可汗","右下营地，近身会触发战争践踏")
	_point(b.camp_home+game.field.position,true)
	for i in 198:
		if b.camp.members[0].stomp_left>0: break
		await _hold(1)
	_check(b.camp.members[0].stomp_left>0,"Khan reacts")
	detail="抬手 0.50 秒，圈内眩晕 2 秒"
	await _hold(49)
	_check(b.stomps==1 and b.hero.stun>0,"stomps")


func _teams() -> void:
	_key(KEY_F7)
	var b=game.battle
	b.cue.connect(_observe)
	_chapter(7,"03:00   /   影魔率队追击","F7 练习，留意红圈和敌方抬手")
	mark=Vector2(823,407)
	await _hold(62)
	var enemy: Dictionary=b.squads.back().members[0]
	for i in 180:
		if enemy.cast!="": break
		await _hold(1)
	_check(enemy.cast.ends_with("影压"),"shadow telegraph")
	await _hold(8)
	_key(KEY_1)
	detail="按 1 开黑皇杖，挡下这一发影压"
	await _hold(21)
	_check(b.hero.immune>0 and history.has("red_raze") and not b.damage_taken.has("远影压"),"controlled immunity")
	_key(KEY_W)
	_point(enemy.pos+game.field.position)
	await _hold(46)
	_key(KEY_F8)
	history.clear()
	b=game.battle
	b.cue.connect(_observe)
	_chapter(8,"06:00   /   火女率队追击","F8 练习，看见光击阵就向侧面走")
	mark=Vector2(491,385)
	await _hold(62)
	enemy=b.squads.back().members[0]
	for i in 180:
		if enemy.cast=="光击阵": break
		await _hold(1)
	_check(enemy.cast=="光击阵","enemy LSA")
	var center: Vector2 = enemy.aim
	await _hold(4)
	_point(b.hero.pos+game.field.position+Vector2(-126,14),true)
	await _hold(26)
	_check(b.hero.stun==0 and not b.damage_taken.has("光击阵") and history.has("seal_hit") and history.seal_hit==center,"evaded LSA")
	print("Seal radius ",b.radius(1)," exit distance ",b.hero.pos.distance_to(center))
	detail="走出落点，再用 W 光击阵还手"
	_key(KEY_W)
	_point(enemy.pos+game.field.position)
	await _hold(47)
	print("last hero HP ",b.hero.hp," enemy cast ",enemy.record.spells," enemy stun ",enemy.stun)
	_check(b.hero.hp>0 and b.hero.cd[1]>0 and enemy.stun>0,"counter spell released")
	_chapter(9,"荒野追猎   /   6.83d","F9 同局重试      F10 换人重开")
	mark=Vector2.ZERO
	_key(KEY_1)
	await _hold(65)
	_check(game.screen=="" and b.hero.hp>0,"finish during combat")
