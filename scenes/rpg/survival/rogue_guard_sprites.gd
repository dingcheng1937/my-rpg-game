extends "res://scenes/hero_lab/pixels.gd"
## Reuse the project's 40 px canvas. Distinguish neutral casters from
## friendly wards, flying ancients from wildkin and the two aura carriers
## from one another at the smallest combat zoom.
const SIZES := {"troll_priest":62,"wildkin":66,"black_dragon":80,"kobold_leader":56,"satyr_tormenter":66}
static var _frames := {}
var step := 0
var swing := 0


static func sprite(code: String, pose: String) -> Texture2D:
	var key := code+"."+pose
	if not _frames.has(key):
		var maker = new()
		_frames[key] = ImageTexture.create_from_image(maker.frame(code,pose))
	return _frames[key]


func frame(code: String, pose: String) -> Image:
	pixels = Image.create_empty(SIZE,SIZE,false,Image.FORMAT_RGBA8)
	step = 2 if pose=="up" else 0
	swing = 3 if pose=="out" else 0
	match code:
		"black_dragon": _dragon()
		"wildkin": _owl()
		"troll_priest": _priest()
		"kobold_leader": _leader()
		"satyr_tormenter": _satyr()
	outline()
	return pixels


func _dragon() -> void:
	var hide := Color("38314d")
	var horn := Color("dfb491")
	var fire := Color("ff7739")
	# Two folded, ribbed wings, with the far one behind the neck.
	for side in [1,-1]:
		var elbow: int = 17+side*8
		var top := 5+step*3
		for i in 12:
			var dx: int = 17+side*(5+i)
			var y := top+absi(i-3)*2
			stroke(dx,y,dx,19+(i%5)+step,2,Color("842d42") if side==1 else Color("af3f3f"))
		stroke(17,21,elbow,top,4,hide)
		stroke(elbow,top,17+side*16,top+12,3,hide)
		stroke(elbow,top,elbow+side*5,top+13,1,horn)
		stroke(elbow,top,elbow-side,top-3,2,horn)
	stroke(14,25,5,29,4,hide)
	stroke(5,29,2,25,2,Color("995869"))
	ball(16,22+step,8,7,hide)
	for i in 4: stroke(17+i*2,21+i,14+i*2,23+i,2,Color("9b604a"))
	for i in [11,21]:
		stroke(i,26+step,i+3,31+step,3,hide)
		stroke(i+2,31+step,i+5,32+step,2,horn)
	var x := 25+swing
	var y := 13+step
	stroke(19,23+step,x,y,7,hide)
	for i in 3: stroke(x-i*2,y+i*3,x-5-i*2,y-4+i*3,2,horn)
	ball(x+1,y,6,5,hide)
	stroke(x+3,y+1,x+8,y+4,5,hide)
	stroke(x+2,y+2,x+8,y+5,2,INK)
	stroke(x+2,y+4,x+7,y+6+swing,2,fire)
	stroke(x+4,y+3,x+4,y+5,1,PEARL)
	rect(x+2,y-2,3,2,fire)
	dot(x+4,y-2,PEARL)
	if swing: ball(36,y+8,2,2,BRASS)


func _owl() -> void:
	var coat := Color("ad5537")
	var cream := Color("eac98b")
	var tip := Color("633a42")
	for side in [-1,1]:
		var foot: int = 20+side*(6+step)
		stroke(foot,29-step,foot,36-step,4,tip)
		for claw in 3: stroke(foot-2+claw*2,35-step,foot+claw*2,37-step,2,cream)
	ball(20,23-step,11,11,coat)
	ball(20,23-step,8,9,cream)
	for i in 3:
		stroke(17,21+i*3-step,20,22+i*3-step,1,tip)
		stroke(20,22+i*3-step,23,21+i*3-step,1,tip)
	for side in [-1,1]:
		for i in 4:
			var x: int = 20+side*(14-i)
			var y := 25+i*2-step-swing*3
			stroke(20+side*9,15-step,x,y,5,coat)
			stroke(x,y,x+side,y+3,3,tip)
			dot(x,y-1,cream)
	var cx := 21+swing
	var cy := 13-step
	ball(cx,cy,10,8,tip)
	for side in [-1,1]:
		var x: int = cx+side*4
		stroke(x,cy-3,x+side*6,cy-10,3,coat)
		ball(x,cy,4,5,cream)
		ball(x+1,cy,2,3,INK)
		rect(x+1,cy-1,2,2,BRASS)
		stroke(x-side*3,cy-2,x+side*4,cy-6,2,PEARL)
	stroke(cx,cy+2,cx+1,cy+6,3,BRASS)


func _priest() -> void:
	var skin := Color("58a88b")
	var robe := Color("404479")
	var mint := Color("90ffb5")
	var x := 18+swing
	var y := 13-step
	for side in [-1,1]:
		stroke(17+side*5,29,18+side*(7+step),36,4,skin)
		stroke(17+side*4,20-step,17+side*11,26-step,4,skin)
	ball(17,24-step,8,10,robe)
	stroke(11,29-step,23,29-step,2,BRASS)
	stroke(12,18-step,20,24-step,2,PEARL)
	stroke(20,24-step,24,19-step,2,BRASS)
	for i in 5: stroke(x+i-3,y-6,x+i*2-7,y-11+i%2,3,Color("da7954"))
	for side in [-1,1]: stroke(x+side*5,y,x+side*11,y-5,3,skin)
	ball(x,y,7,6,skin)
	rect(x-3,y-1,10,2,INK)
	for eye in [-2,4]:
		rect(x+eye,y-1,2,2,mint)
		stroke(x+eye+1,y+5,x+eye+2,y+1,2,PEARL)
	stroke(x+1,y,x+3,y+2,2,skin)
	var staff := 31+swing
	stroke(28,36,staff,9-step,3,LEATHER)
	stroke(27,29,staff-1,9-step,1,BRASS)
	for side in [-1,1]: stroke(staff,13-step,staff+side*4,8-step,2,BRASS)
	ball(staff,7-step,3,4,Color("30785c"))
	rect(staff-2,6-step,5,2,mint)
	rect(staff,4-step,1,6,PEARL)
	ball(29,23-step,3,3,skin)


func _leader() -> void:
	var fur := Color("a85e36")
	var tunic := Color("7a3443")
	var x := 21+swing
	var y := 18-step
	stroke(9,32,10,6,2,LEATHER)
	for i in 10: rect(9-i,7+i/3,1,11-i,Color("e8a137"))
	stroke(9,7,3,9,2,PEARL)
	for side in [-1,1]:
		stroke(18+side*4,29,20+side*(6+step),36,5,fur)
		ball(18+side*(6+step),36,4,2,LEATHER)
	ball(18,26-step,9,8,tunic)
	stroke(11,30-step,25,30-step,3,LEATHER)
	rect(18,28-step,5,4,BRASS)
	for side in [-1,1]:
		stroke(x+side*4,y-3,x+side*9,y-10,5,fur)
		stroke(x+side*5,y-3,x+side*8,y-8,2,Color("e1916b"))
	ball(x,y,8,7,fur)
	rect(x-5,y-6,11,2,BRASS)
	rect(x-2,y-8,4,4,PEARL)
	rect(x-2,y-2,8,2,INK)
	dot(x-1,y-1,BRASS)
	dot(x+4,y-1,BRASS)
	ball(x+5,y+3,6,4,Color("e9af72"))
	rect(x+8,y+1,4,3,INK)
	stroke(25,26-step,31+swing,24-swing,4,fur)
	stroke(29,29,33+swing,18-swing,3,LEATHER)
	ball(33+swing,18-swing,3,4,BRASS)
	rect(31+swing,17-swing,4,2,PEARL)


func _satyr() -> void:
	var skin := Color("865b9e")
	var mane := Color("452753")
	var bone := Color("eacbae")
	for side in [-1,1]:
		var hip: int = 19+side*6
		stroke(hip,25,hip-2,31,5,skin)
		stroke(hip-2,31,hip+side*step,35,4,mane)
		rect(hip-2+side*step,34,6,4,INK)
		stroke(hip,18-step,hip+side*6,25-step-swing,5,skin)
		ball(hip+side*6+swing,25-step-swing,4,4,Color("c785ef"))
	ball(19,21-step,9,8,skin)
	stroke(12,26-step,25,26-step,3,mane)
	rect(18,25-step,4,3,BRASS)
	var x := 20+swing
	var y := 13-step
	ball(x,y,8,7,mane)
	for side in [-1,1]:
		var ear: int = x+side*6
		stroke(ear,y-2,ear+side*7,y-6,4,bone)
		stroke(ear+side*7,y-6,ear+side*4,y-10,2,bone)
		stroke(ear,y,ear+side*4,y+1,3,skin)
		stroke(x+side*2,y,x+side*5,y-2,2,Color("ff9860"))
	stroke(x,y+2,x+1,y+9,4,mane)
	stroke(x-2,y+4,x+4,y+3,1,PEARL)
