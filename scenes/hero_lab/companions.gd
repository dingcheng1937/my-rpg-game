extends "res://scenes/hero_lab/pixels.gd"

## Short-lived creatures have distinct silhouettes, movement and attack poses.
const TYPES := {
	"近战兵":["soldier","48779a","d3e7ff",48],
	"远程兵":["spirit","5273b8","9ce2ff",44],
	"狗头人长官":["boar","967346","ffe07a",48],
	"森林巨魔牧师":["ward","3d8a68","9affc2",50],
	"半人马猎手":["wolf","9b6245","ffd291",54],
	"半人马可汗":["bear","b35b3a","ffbe5c",68],
	"地狱熊怪":["bear","943832","ff8d54",66],
	"萨特苦难使者":["spirit","7f4699","e39cff",58],
	"枭兽撕裂者":["bird","7c694a","f0db9b",58],
	"远古黑龙":["bird","363345","ff7c4d",74],
	"远古花岗岩傀儡":["golem","6e757d","c6d6e3",72],
	"熊灵":["bear","d9bb92","8be8e1",64],
	"狼":["wolf","6a7798","f9cf68",49],
	"豪猪":["boar","9b6753","dfc082",49],
	"战鹰":["bird","b78459","ffeaa0",47],
	"佣兽":["bird","75618e","b2fbea",50],
	"树人":["tree","905c36","77c442",52],
	"地狱火":["golem","456140","b5fd41",68],
	"大地":["panda","89633d","ffcf5a",57],
	"狂风":["panda","2c70be","7eeaff",55],
	"烈火":["panda","c93c21","ffbd27",54],
	"虚灵体":["spirit","6954c3","a6d3ff",48],
	"熔炉精灵":["spirit","b22f18","ffce53",52],
	"先祖之魂":["spirit","257773","6de8f3",61],
	"僵尸":["zombie","63804c","eaffa4",40],
	"蜘蛛幼虫":["spider","90434b","ff8353",43],
	"小蜘蛛":["spider","604774","caa5ff",33],
	"墓碑":["stone","747680","83ed85",59],
	"残岩":["stone","32796c","a4ffbd",48],
	"冰封魔印":["stone","459cd9","bdffff",47],
	"治疗守卫":["ward","2d937b","9affb6",48],
	"死亡守卫":["ward","6c426a","ff9bc1",50],
	"幽冥守卫":["ward","36635b","d9ff69",50],
	"群蛇守卫":["serpent","bd7126","ffda62",39],
	"瘟疫守卫":["serpent","7c3893","c3ff39",47],
	"灵能陷阱":["mine","7f369d","ff80e8",46],
	"埋布地雷":["mine","a93727","ffdc5e",45],
	"麻痹陷阱":["mine","3b7a90","92f5ff",45],
	"遥控炸弹":["mine","608527","edff45",46],
	"齿轮":["cog","985530","ffd65a",42],
}
static var cache := {}
var label: String
var body: String
var base: Color
var trim: Color
var mid: Color
var swing: int
var rise: int


static func size_for(name:String) -> int:
	return TYPES[name][3] if TYPES.has(name) else 48


static func sprite(name:String,pose:String) -> Texture2D:
	var key := name+"."+pose
	if not cache.has(key): cache[key] = ImageTexture.create_from_image(new().frame(name,pose))
	return cache[key]


func frame(name:String,pose:String) -> Image:
	label = name
	var spec: Array = TYPES.get(label,TYPES["近战兵"])
	body = spec[0]
	base = Color(spec[1])
	trim = Color(spec[2])
	mid = base.lerp(PEARL,0.4)
	swing = 3 if pose=="out" else 0
	rise = -2 if pose=="up" else 0
	pixels = Image.create_empty(SIZE,SIZE,false,Image.FORMAT_RGBA8)
	match body:
		"wolf","bear","boar": beast()
		"spider","bird","spirit": flying()
		"stone","mine","serpent","ward","cog": fixture()
		_: upright()
	outline()
	return pixels


func beast() -> void:
	var big := body=="bear"
	var y := (20 if big else 24)+rise
	var x := 26+swing
	for j in [0,1]:
		for k in [0,1]:
			var foot: int = 9+13*k+5*j
			stroke(foot,26,foot-2+j*3,34+2*j,5,base.darkened(0.25) if not j else base)
			rect(foot-3+j*3,34+2*j,6,2,INK)
	if body=="wolf":
		stroke(12,y,3,y-9,5,base)
		stroke(3,y-9,5,y-4,3,mid)
	elif body=="boar":
		for j in 6:
			var ax := 8+3*j
			stroke(ax,y-2,ax-3,9-j%3,4,INK)
			stroke(ax,y-2,ax-3,9-j%3,2,trim)
	ball(16,y,12,10 if big else 8,base)
	ball(22,y-2,8,10,base)
	if big: stroke(15,10,11,28,3,LEATHER)
	for ear in [-1,1]:
		var px: int = x+ear*6
		if big: ball(px,y-10,4,4,base)
		else: stroke(px,y-4,px-1,y-12,4,mid)
	ball(x,y-5,8,8,base)
	if big: rect(x-5,y-11,10,2,trim)
	for dx in [-4,3]: rect(x+dx,y-6,3,3,INK)
	for dx in [-3,4]: rect(x+dx,y-6,2,1,trim)
	ball(x+3,y,5,4,mid)
	rect(x+3,y-2,4,2,INK)
	if body=="boar":
		for j in [-1,1]: stroke(x+2+j*5,y+3,x+1+j*6,y-2,2,PEARL)
	else:
		rect(x+7,y+1,1,3,PEARL)
		rect(x-1,y+1,1,3,PEARL)


func flying() -> void:
	var x := 20+swing
	if body=="spider":
		for side in [-1,1]:
			for j in 4:
				var bend: int = x+side*(8+2*j)
				var top := 25-4*j+rise
				stroke(x,25,bend,top,3,base)
				stroke(bend,top,bend+3*side,36-j*2,2,mid)
		ball(x,18+rise,9,10,base)
		for j in 2: stroke(x-5,13+j*5+rise,x+4,16+j*5+rise,2,trim)
		ball(x+2,27,7,6,base.darkened(0.4))
		for dx in [-3,1,5]: rect(x+dx,25,2,3,trim)
		for dx in [-1,5]: stroke(x+dx,31,x+dx+1,34,2,PEARL)
		return
	if body=="bird":
		for s in [-1,1]:
			for i in 5:
				var xx: int = 20+s*(17-i*2)
				var yy := 6+i*4-rise*4
				stroke(20,20+i,xx,yy,4,base)
				stroke(xx,yy,xx-s*4,yy+3,2,mid)
		ball(x,20+rise,6,8,base)
		ball(x+3,13+rise,6,5,mid if label=="佣兽" else PEARL)
		rect(x+5,12+rise,3,2,INK)
		stroke(x+8,15+rise,x+12,17+rise,3,trim)
		for side in [-1,1]:
			stroke(x+side*3,25+rise,x+side*5,31+rise,2,BRASS)
			if label=="佣兽": stroke(x+side*4,11+rise,x+side*8,4+rise,3,trim)
	else:
		for i in 6:
			var at := x+roundi(sin(i*2.7)*8)
			stroke(at,19+rise,at-5,31+i%3*3,3,base)
		ball(x,19+rise,10,11,base)
		for s in [-1,1]:
			stroke(x+5*s,14+rise,x+12*s,5+rise,3,trim)
			ball(x+12*s,25-swing,4,4,trim)
			stroke(x+6*s,16+rise,x+3*s,18+rise,2,PEARL)
		ball(x,24+rise,3,4,trim)


func fixture() -> void:
	var x := 20+swing
	ball(20,33,14,4,base.darkened(0.38))
	if body=="mine" or body=="cog":
		var y := 23 if body=="cog" else 29
		if body=="cog":
			for i in 8:
				var d := Vector2.from_angle(i*TAU/8+0.10*rise)
				stroke(20,y,20+roundi(d.x*15),y+roundi(d.y*15),5,base)
			ball(20,y,12,12,base)
		else:
			ball(20,y,14,7,base)
			if label=="麻痹陷阱":
				for dx in [-9,9]: stroke(20+dx,y,20+dx,15,2,trim)
			elif label=="遥控炸弹":
				stroke(20,29,28,13,2,mid)
				ball(28,13,3,3,trim)
			elif label=="灵能陷阱":
				for side in [-1,1]: stroke(20+side*8,y,20+side*14,16,3,trim)
				ball(20,17+rise,3,6,trim)
			else:
				for dx in [-9,0,9]: stroke(20+dx,y,20+dx,21,3,mid)
		ball(20,y,7,5,INK)
		ball(20,y+rise,4,3,trim)
		return
	if body=="stone":
		if label=="冰封魔印":
			for i in 6:
				var d := Vector2.from_angle(i*TAU/6+0.3)
				stroke(x,19+rise,x+roundi(d.x*15),19+rise+roundi(d.y*15),4,base)
				stroke(x,19+rise,x+roundi(d.x*14),19+rise+roundi(d.y*14),2,trim)
			ball(x,19+rise,4,4,PEARL)
			return
		rect(10,15,20,19,base)
		ball(20,15,10,10,base)
		rect(11,17,2,14,mid)
		rect(25,17,4,15,base.darkened(0.32))
		if label=="墓碑":
			rect(18,11,4,16,INK)
			rect(14,15,12,4,INK)
			rect(19,12,2,12,trim)
			rect(15,16,10,2,trim)
			for i in 4: ball(11+i*6,33,4,3,base)
		else:
			stroke(10,11,27,6,3,mid)
			rect(11,17,18,6,INK)
			for dx in [-4,4]: rect(18+dx,18,4,3,trim)
			rect(16,25,9,2,trim)
	elif body=="serpent":
		stroke(15,31,24,23,6,base)
		stroke(24,23,x,14,6,mid)
		ball(20,30,11,4,base)
		ball(x-3,15+rise,8,10,base)
		ball(x+3,13+rise,8,6,trim)
		stroke(x,10+rise,x+4,12+rise,2,INK)
		stroke(x+7,15+rise,x+11,16+rise,2,PEARL)
		if label=="瘟疫守卫":
			for i in 3: stroke(x-9,10+5*i,x-16,7+5*i,2,trim)
	else:
		stroke(20,32,x,10,7,LEATHER)
		for y in [24,30]: rect(15,y,11,2,BRASS)
		for side in [-1,1]: stroke(x,21,x+side*13,11+rise,4,base)
		ball(x,14+rise,9,9,base)
		if label=="治疗守卫":
			rect(x-2,8+rise,4,12,trim)
			rect(x-6,12+rise,12,4,trim)
		elif label=="死亡守卫":
			ball(x,13+rise,6,6,PEARL)
			rect(x-4,16+rise,8,5,PEARL)
			for dx in [-4,2]: rect(x+dx,13+rise,3,3,INK)
		else:
			ball(x,14+rise,6,4,trim)
			rect(x-1,10+rise,3,7,INK)


func upright() -> void:
	var y := 16+rise
	for s in [-1,1]:
		stroke(19+5*s,25,19+7*s,34,6,base)
		rect(16+7*s,34,9,3,INK)
	ball(19,23+rise,9,9,base)
	for side in [-1,1]:
		var x: int = 19+10*side
		var yy: int = 26-swing*side+rise
		stroke(x,19+rise,x+side*2,yy,5,base)
		ball(x+side*2,yy,4,4,mid)
	match body:
		"tree":
			for x in [7,19,30]: ball(x,y-5 if x!=19 else y-10,7,6,trim)
			ball(19,y-4,11,8,trim)
			rect(12,y-1,14,12,base)
			for x in [12,18,24]: rect(x,y-3,2,14,LEATHER)
			for x in [14,22]: rect(x,y+2,4,2,PEARL)
		"soldier":
			ball(19,y-4,9,8,METAL)
			rect(14,y-2,12,5,INK)
			rect(19,y-4,2,7,METAL)
			rect(9,y-4,21,3,trim)
			rect(18,y-13,3,11,BRASS)
			stroke(31,32,31+swing,10,2,LEATHER)
			stroke(31+swing,11,31+swing,4,3,trim)
			ball(11,y+9,7,8,base)
			rect(10,y+4,2,10,trim)
			rect(7,y+6,8,2,trim)
		"panda":
			for x in [13,25]: ball(x,y-10,4,4,INK)
			ball(19,y-5,9,8,PEARL)
			for x in [14,23]:
				ball(x,y-4,3,3,INK)
				rect(x,y-5,2,1,trim)
			rect(18,y-1,3,2,INK)
			stroke(28,y+16,33+swing,7,3,LEATHER)
			ball(33+swing,8,3,5,trim)
			rect(11,23+rise,17,3,trim)
		"golem":
			for x in [9,28]:
				ball(x,y+4,7,7,base)
				ball(x,y-2,4,4,trim)
				stroke(x,y-1,x+2,6+rise,3,trim)
			ball(19,y-5,7,8,base)
			ball(19,y+8,4,6,trim)
			for x in [15,21]: rect(x,y-5,3,2,trim)
		"zombie":
			ball(21,y-3,8,7,base)
			for x in [17,23]: rect(x,y-3,4,3,trim)
			rect(21,y+1,5,3,INK)
			stroke(8,y+6,25+swing,y+8,3,mid)
			stroke(27,y+6,33+swing,y+2,3,mid)
			rect(14,y+10,10,4,LEATHER)
