extends "res://scenes/auto_battle/hud.gd"
## The two preparation screens share the battlefield's pixel portraits and palette.
const Data = preload("res://scenes/team_battle/roster.gd")
const ACCENTS := [Color("66ddc5"),Color("f3ce78"),Color("ef947f")]
const ROLES := ["远程   /   物理穿透","近战   /   前排承伤","远程   /   魔法群攻"]
const PICK := {"small":Rect2(839,91,154,44),"legion":Rect2(1001,91,171,44),
	"enemy":Rect2(87,613,252,62), "rank":Rect2(355,613,203,62),"muster":Rect2(913,608,264,72)}
const CAMP := {"choose":Rect2(55,635,143,53),"fill":Rect2(717,634,169,54),
	"clear":Rect2(219,635,117,53),"deploy":Rect2(948,626,276,70)}

func card_at(_point: Vector2) -> String:
	return ""

func hero_rect(i: int) -> Rect2:
	return Rect2(85+374*i,164,356,400)

func troop_rect(i: int) -> Rect2:
	return Rect2(55,164+i*94,691,83)

func minus_rect(i: int) -> Rect2:
	return Rect2(579,185+i*94,40,40)

func recruit_rect(id: int) -> Rect2:
	var dx := 78 if game.army.limit>3 else 126
	return Rect2(57+(id-1)*dx,502,71 if game.army.limit>3 else 115,83)

func menu_hit(p: Vector2) -> String:
	if game.phase == "choose":
		for key in PICK:
			if PICK[key].has_point(p): return key
		for i in 3:
			if hero_rect(i).has_point(p): return Data.HEROES[i]
	if game.phase == "camp":
		for key in CAMP:
			if CAMP[key].has_point(p): return key
		for i in 3:
			if minus_rect(i).has_point(p): return "less_"+Data.TROOPS[i]
			if troop_rect(i).has_point(p): return "hire_"+Data.TROOPS[i]
		for id in range(1,game.army.limit):
			if recruit_rect(id).has_point(p) and game.army.roster[id] != "": return "slot_"+str(id)
	return ""

func _picked_hero(i: int) -> void:
	var k: String = Data.HEROES[i]
	var unit: Dictionary = game.book[k]
	var active: bool = game.hero == k
	var rect := hero_rect(i)
	var hover: bool = rect.has_point(game.cursor) and not game.help_open
	var tone: Color = ACCENTS[i]
	var edge := GOLD if active else (tone if hover else Color("58717a"))
	var base := rect.position
	var cx := rect.get_center().x
	var center := base+Vector2(178,122)
	var bloom := 0.5 + 0.5*sin(game.clock*2.5)
	cut(rect.grow(5),Color("06121bbd"),14)
	if active: frame(rect.grow(3),INK,GOLD,13)
	frame(rect,Color("101f2bf6"),edge,11)
	var upper := Rect2(base+Vector2(7,7),Vector2(342,210))
	cut(upper,tone.darkened(0.81 if active or hover else 0.86),8)
	for j in 8:
		draw_circle(center,50+j*10,Color(tone,0.032 if active or hover else 0.017))
	for r in [78,87,96]:
		draw_arc(center,r,0,TAU,64,Color(tone,0.23),1,true)
	for j in 12:
		var angle: float = TAU*j/12.0 + game.clock*0.045
		var p := center+Vector2.from_angle(angle)*87
		if j%3 == 0: gem(p,4,Color(tone,0.8))
		else: gem(p,2,Color(tone,0.5))
	for j in 14:
		var t := fposmod(0.07*game.clock+j*0.37,1.0)
		var x := sin(j*1.8)*137.0
		var pixel := Vector2(cx+x,base.y+193-149*t)
		draw_rect(Rect2(pixel,Vector2.ONE*3),Color(tone,(0.6 if active else 0.28)*sin(t*PI)))
	draw_rect(Rect2(cx-83,base.y+186,166,4),Color("06141cad"))
	game.actors.draw_actor(self,k,Vector2(cx,base.y+187),0,10.5 if active else 9.8,game.clock+i)
	frame(Rect2(base+Vector2(18,17),Vector2(37,28)),INK,edge)
	text("0%d" % (i+1),base+Vector2(37,31),15,tone,true,true)
	if active:
		frame(Rect2(base+Vector2(256,17),Vector2(80,28)),Color("f3c576"),GOLD,6)
		text("已选中",base+Vector2(296,31),15,INK,true,true)
		for d in [-1,1]: gem(Vector2(cx+151*d,base.y+112),4+bloom*2,GOLD)
	# The plaque separates the portrait from the skill and raw combat values.
	draw_line(base+Vector2(9,217),base+Vector2(347,217),edge,2)
	frame(Rect2(cx-88,base.y+196,176,43),Color("142532"),edge,9)
	text(unit.name,Vector2(cx,base.y+217),23,GOLD if active else PAPER,true,true)
	text(ROLES[i],Vector2(cx,base.y+262),16,tone,true,true)
	text("生命 %s    攻击 %s    护甲 %.1f" % [Data.number(unit.max_hp),Data.number(unit.dmg),unit.armor],
		Vector2(cx,base.y+295),16,PAPER,false,true)
	rule(base+Vector2(22,317),base+Vector2(334,317),RIM)
	var icon := Rect2(base+Vector2(22,334),Vector2(46,46))
	frame(icon.grow(2),INK,tone.darkened(0.42))
	draw_texture_rect(unit.icon,icon.grow(-2),false)
	text("%s   %s   ·   %s 秒" % [unit.skill,Data.number(unit.power),Data.number(unit.cooldown)],base+Vector2(82,345),17,GOLD,true)
	text(unit.desc,base+Vector2(82,372),15,MUTED)

func _selector(rect: Rect2,title: String, value: String) -> void:
	_small(rect,"")
	text(title,rect.position+Vector2(17,17),14,MUTED)
	text(value,rect.position+Vector2(17,41),18,PAPER,true)
	var p := rect.end-Vector2(26,30)
	draw_line(p-Vector2(5,6),p+Vector2(1,0),GOLD,2,true)
	draw_line(p+Vector2(1,0),p-Vector2(5,-6),GOLD,2,true)

func _choose_page() -> void:
	draw_rect(Rect2(0,61,1280,659),Color("05121c91"))
	text("选择领军英雄",Vector2(85,107),30,PAPER,true,false,true)
	text("用同一套追猎属性，挑战电脑指挥的队伍",Vector2(305,111),17,Color("d9e6df"),false,false,true)
	_small(PICK.small,"小队   3 对 3",17,game.size_choice==3)
	_small(PICK.legion,"军团   10 对 10",17,game.size_choice==10)
	for i in 3: _picked_hero(i)
	draw_rect(Rect2(0,584,1280,136),BG)
	draw_rect(Rect2(0,584,1280,2),BRASS)
	_selector(PICK.enemy,"敌方英雄 · 点击更换",game.book[game.rival].name)
	_selector(PICK.rank,"双方士兵 · 点击切换","等级  %d" % game.level_choice)
	text("英雄均为 1 级，穿戴开局装备",Vector2(591,629),16,PAPER,true)
	text("1 / 2 / 3 选英雄    空格继续",Vector2(591,658),15,MUTED)
	_primary(PICK.muster,"查看敌阵与招募")

func _troop_option(i: int) -> void:
	var kind: String = Data.TROOPS[i]
	var u: Dictionary = game.book[kind]
	var r := troop_rect(i)
	var base := r.position
	var active: bool = r.has_point(game.cursor)
	var replace: bool = game.selected_recruit > 0
	var enabled: bool = replace or not game.army.full()
	frame(r,Color("234043") if active else Color("112330fa"),GOLD if active else RIM,8)
	var portrait := Rect2(base+Vector2(9,9),Vector2(65,65))
	frame(portrait,Color("1d3740"),Color("406361"),6)
	game.actors.draw_face(self,kind,portrait.grow(-3))
	text(u.name,base+Vector2(89,25),20,PAPER,true)
	text("生命 %d   攻击 %s" % [u.max_hp,Data.number(u.dmg)],base+Vector2(89,55),15,MUTED)
	var icon := Rect2(base+Vector2(254,22),Vector2(38,38))
	draw_texture_rect(u.icon,icon,false)
	text("%s  %s" % [u.skill,Data.number(u.power)],base+Vector2(307,26),17,GOLD,true)
	text(u.desc,base+Vector2(307,55),14,MUTED)
	var count: int = game.army.roster.count(kind)
	_small(minus_rect(i),"−",24,count>0)
	text(str(count),base+Vector2(585,41),20,PAPER,true,true)
	var b := Rect2(base+Vector2(605,18),Vector2(73,47))
	frame(b,Color("1f4a44") if enabled else Color("22353f"),TEAM[0] if enabled else RIM,6)
	text("替换" if replace else ("招募 +" if enabled else "满员"),b.get_center(),16,TEAM[0] if enabled else MUTED,true,true)

func _enemy_grid() -> void:
	var army = game.army
	var f: Array = army.formation()
	var rear: Array = f[3]
	var front: Array = f[2]
	frame(Rect2(773,89,451,504),Color("10212df8"),Color("9e6156"),12)
	text("敌军布阵",Vector2(796,119),22,TEAM[1],true)
	text("对照再战时保持锁定",Vector2(1037,121),15,MUTED)
	rule(Vector2(795,146),Vector2(1202,146),Color("724d49"))
	text("前  排",Vector2(913,172),15,TEAM[1],true,true)
	text("后  排",Vector2(1105,172),15,TEAM[1],true,true)
	var n := maxi(rear.size(),front.size())
	for row in n:
		var y := 222+row*62
		if n == 2: y = 252 + 115*row
		text(str(row+1),Vector2(803,y),15,MUTED,true,true)
		for idx in 2:
			var col := front if idx==0 else rear
			var r := Rect2(823+idx*192,y-27,181,54)
			if row >= col.size():
				frame(r,Color("12202b"),RIM)
				text("—",r.get_center(),16,RIM,false,true)
				continue
			var kind: String = col[row]
			var u: Dictionary = game.book[kind]
			frame(r,Color("352d2b") if u.hero else Color("1c2f3c"),BRASS if u.hero else RIM)
			game.actors.draw_face(self,kind,Rect2(r.position+Vector2(6,4),Vector2(46,46)))
			text(u.name,r.position+Vector2(60,17),16,GOLD if u.hero else PAPER,true)
			text("%s   %s" % [u.skill,Data.number(u.power)],r.position+Vector2(60,38),14,MUTED)
	rule(Vector2(795,512),Vector2(1202,512),RIM)
	var advice := {"mage":"炎潮横扫同行，别把两名脆弱士兵排在一起。","vanguard":"近战卫士生命高，让远程部队集中攻击他。","ranger":"穿林箭会贯穿同一行，注意后排的生命值。"}
	text(advice[army.rival],Vector2(999,540),16,PAPER,false,true)
	text("同级士兵   ·   英雄阵亡后，部队继续战斗",Vector2(999,568),14,MUTED,false,true)

func _camp_page() -> void:
	draw_rect(Rect2(0,61,1280,659),Color("06121ccd"))
	var army = game.army
	game.actors.draw_face(self,game.hero,Rect2(55,82,65,65))
	text(game.book[game.hero].name+"  ·  招募部队",Vector2(136,104),25,GOLD,true)
	text("普通士兵 %d 级   /   可重复招募   /   无需金币" % army.level,Vector2(136,137),16,PAPER)
	text("已招募  %d / %d" % [army.recruited(),army.limit-1],Vector2(665,118),20,TEAM[0],true,true)
	for i in 3: _troop_option(i)
	text("随行部队",Vector2(56,475),18,PAPER,true)
	var msg := "点击下方士兵进行替换，右键撤下" if army.recruited()>0 else "点击兵种招募，或使用推荐阵容"
	if game.selected_recruit>0: msg = "正在替换第 %d 位士兵，点击上方兵种" % game.selected_recruit
	text(msg,Vector2(171,475),15,TEAM[0] if game.selected_recruit>0 else MUTED)
	for id in range(1,army.limit):
		var r := recruit_rect(id)
		var kind: String = army.roster[id]
		var hot: bool = game.selected_recruit==id or r.has_point(game.cursor)
		frame(r,Color("1b3440") if hot else Color("132431dd"),GOLD if hot else RIM,6)
		if kind.is_empty():
			text("%02d" % id,r.get_center(),19,Color("65808a"),true,true)
		else:
			game.actors.draw_face(self,kind,Rect2(r.get_center()-Vector2(26,36),Vector2(52,52)))
			text(game.book[kind].name,r.get_center()+Vector2(0,25),14,GOLD if hot else PAPER,true,true)
	_enemy_grid()
	draw_rect(Rect2(0,608,1280,112),BG)
	draw_rect(Rect2(0,608,1280,2),BRASS)
	_small(CAMP.choose,"返回选将")
	_small(CAMP.clear,"确认撤下" if game.confirm_clear else "清空")
	_small(CAMP.fill,"推荐补满" if not army.full() else "自动布阵",18,true)
	var hint := "空格进入布阵" if army.full() else "还需 %d 人    空格推荐补满" % (army.limit-1-army.recruited())
	text(game.toast if game.toast_time>0 else hint,Vector2(527,662),16,GOLD if game.toast_time>0 else MUTED,false,true)
	if army.full(): _primary(CAMP.deploy,"进入布阵")
	else:
		frame(CAMP.deploy,Color("1f3140"),RIM,8)
		text("满员后进入布阵",CAMP.deploy.get_center(),19,MUTED,true,true)
