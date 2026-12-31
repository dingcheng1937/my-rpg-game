extends RefCounted

## Original low-resolution costumes for the training field. The map IDs drive
## silhouette, headpiece, equipment and palette. No client archive is needed.
const Wardrobe := {
	"Hvwd":"wing mane blade 533088 5df5fe 76a1d1",
	"Hmbr":"robe sage zap 475bb7 79daff e3a17e",
	"Emoo":"deer braid spear 429448 ffe890 efac73",
	"O00P":"mist crest wave 188aab 91ffef 3ebddb",
	"Hjai":"robe hood wand 438dcc cebeff f5bc92",
	"H001":"plate helm great 2859ab f7c457 a3c6d6",
	"HC49":"coil mane fork 216e87 eee089 63cbbc",
	"Otch":"brute ox log 834533 ffb343 a96638",
	"HC92":"hoof horns knife 484296 9bcaff 7a65d2",
	"N01O":"robe bear staff 667141 ffc476 b17d46",
	"Nbbc":"cloth mask katana b53c28 ffc558 c87c4e",
	"N01A":"plate crest glaive 55409c f6ce58 5a438d",
	"Hamg":"brute tree branch 75442a 92dc58 825937",
	"O015":"brute ox maul a6562a 61e2f3 b97549",
	"Hblm":"horse sage wand efcd77 edfafb edb98f",
	"Huth":"brute bear claw 54538d 9fd4e2 664633",
	"Hmkg":"ogre tusk club 2767b5 f54832 4c94c9",
	"Ntin":"machine pilot rocket ac6334 efbb49 6fbd60",
	"Emns":"robe antler branch 245f53 9dda69 62b4ad",
	"Ogrh":"cloth mane spear 3384a5 ffdb70 6fb2cb",
	"Ucrl":"rock stone rock 8d9180 c2e880 a8a892",
	"H00K":"cart pilot bomb a95531 f5ce52 68ae52",
	"H00A":"horse helm staff c8974c e5fdff cc9563",
	"E005":"cat helm glaive 433d91 a5e7ff ac97cc",
	"Usyl":"cloth dwarf gun 43684e ffd35a e49976",
	"N016":"cloth mohawk axes 267f91 ff7040 659eb3",
	"Orkn":"robe shaman wand a44925 ffd761 b58953",
	"O01F":"wisp wisp spark 3786bf b1faff ffffff",
	"Npbm":"brute panda staff 745339 f8d16b e2d8b3",
	"Naka":"cloth scarf twin b84030 f4cc55 dc974e",
	"Hlgr":"plate helm sword 9c2b31 f9c054 b5bec4",
	"Edem":"cloth blind twin 4b318d bbe6ff bc8e71",
	"Nbrn":"cloth hood bow 292d64 75e2f2 8b90c7",
	"Harf":"plate sage maul 978366 ffe481 e2a77a",
	"H00D":"brute mane axes 813932 cfb07c bf8758",
	"E00P":"hydra beast frost 444e98 5decfd 879ce6",
	"N01I":"ogre pilot flask 76643c bddd43 e4b64f",
	"N01V":"cat braid bow 6a5aba cef8ff b096ca",
	"H00S":"robe china zap 225ebb 7bf8fc 58b1cc",
	"H00Q":"cloth tusk spear 813637 ef673b 5c9692",
	"E01Y":"cloth scarf glaive 792c93 ff8bed a393d0",
	"N00B":"fairy imp spark 6762cf f287db 78cde4",
	"H00T":"machine pilot mace 9b4a25 ffbe41 cc7043",
	"H06S":"plate sailor sword 255997 fbd580 b7815a",
	"N0EG":"cloth braid bow 38954d f9dd55 f8ba84",
	"E02N":"copter dwarf gun 9e6b28 eece51 eeb678",
	"E02J":"lizard shaman zap 33608e e74b3f 619cc7",
	"E02I":"brute tusk fist 42759c c42c2d efebb8",
	"E02F":"phoenix fire fire d35023 fff68b f68c2f",
	"H008":"brute boar club 616934 f1ca58 b1843c",
	"E02X":"robe hood wand 45436e 88ff43 21183c",
	"N0M0":"cloth china twin af3425 ffbd3b ce542d",
	"E02K":"plate plume great a02928 ffda5c b78c5e",
	"H0DO":"wing helm wand 3792b8 ffdf7b c4deed",
	"E032":"machine pilot saw b95025 ffbc4a 6ab660",
	"N0MU":"rock china log 477c5d efe271 68bd98",
	"N0MD":"mist crown spark 326284 fbb547 6bcccf",
	"Ewar":"cloth helm glaive 344475 86feeb 91a4bc",
	"H00V":"coil snake bow 468e59 fde782 94b980",
	"Udre":"bat fiend claw 323a89 5bafff 6670c9",
	"NC00":"plate crown great 4a3b51 93ed87 c8c29b",
	"UC42":"bat horns fire 812637 fd7c2e ba3035",
	"U000":"bug beetle claw 64357e d89f43 9b694c",
	"UC91":"coil crest fork 4254aa 8cdef8 8471c6",
	"UC01":"bat mane knife 78358d ff6552 8f88cb",
	"E004":"cloth skull bow 483a3d f98d32 d8bd89",
	"EC45":"brute void mace 64409c 8beb65 9274be",
	"EC77":"drake beast acid 42633f b7fd52 628548",
	"E002":"mist helm zap 22357b 58e3ff 6093b7",
	"U00C":"brute ghoul claw 722f29 d47432 cbb589",
	"H00H":"robe skull wand 334e37 9aff43 c0d67d",
	"Ofar":"brute beast anchor 326957 65d2be 5ca68d",
	"Oshd":"mist fiend claw 55246b dc8cfc 843e9b",
	"U00E":"robe skull scythe 175842 88ef73 9bba8a",
	"U00F":"brute ghoul hook 884532 f58754 c5a173",
	"O00J":"brute ox mace 304d76 73dafa 638faa",
	"Ubal":"bug beetle sting 254b9a ef4e52 5acdd3",
	"U00K":"bug beast sting 945524 ffbf49 d89139",
	"Opgh":"brute mane axe 872833 ffab47 c84537",
	"Hvsh":"cloth mask claw 7b1a28 ff5340 bf4841",
	"Udea":"horse helm sword 243d66 58d9db 71a7bb",
	"E01B":"mist helm twin 43265c d192ff 5d5786",
	"E01A":"robe shaman staff 6a3681 f1da72 8792c5",
	"U00P":"wing fiend staff 235454 75eab4 4f9680",
	"E01C":"robe hood fire 7f292d fdb04e 914a38",
	"H00I":"short scarf shovel 926342 5cded9 dfbb8d",
	"N01W":"robe mohawk staff 893bad f65da7 857cbf",
	"N00R":"hoof horns cleaver 5b432d 9dd246 72804c",
	"H00R":"brute skull fist 465944 88cb52 85966c",
	"H00N":"robe pointed claw 613588 db75ea 9574ba",
	"H00U":"robe crown spark 7342a2 ffd264 edbd9e",
	"Uktl":"mist void spark 302363 8a89ee 1e2646",
	"O016":"bat pilot fire 97352a ff9737 749542",
	"N0HP":"mist crest frost 2564ac 89f4ff 80caee",
	"H071":"short beast knife 376282 65dfca 63a1b4",
	"Eevi":"bat blind twin 372964 73efec 6973a2",
	"Ekee":"deer antler zap 45579a b484f9 7799d6",
	"E02H":"mist horns acid 78233a e66399 a8444e",
	"Ulic":"robe skull frost 373087 6fd3fd d1d9bc",
	"UC76":"mist mane spark 653e8b 7de6b0 89d9be",
	"UC18":"robe horns claw 7f3428 f9b04a 9c523f",
	"EC57":"coil snake sting 576422 b7de32 c6b938",
	"UC11":"hoof ox spear 475477 e38c42 7d7986",
	"UC60":"drake beast frost 395356 9ae8cd b9d7c0",
	"U00A":"horse horns mace 452836 ef5c2f 6f3a37",
	"N0M7":"drake crest frost 347ca6 9df6ed 77bcd4",
	"N0MK":"robe void zap 273951 71baff 3c7aa7",
	"U008":"brute wolf claw 603448 d45347 898996",
	"U006":"spider beast sting 493449 c83c44 805d64",
}
const INK := Color("151326")
const EDGE := Color("2e2341")
const PEARL := Color("fff3ce")
const METAL := Color("a4b8d4")
const LEATHER := Color("935135")
const BRASS := Color("efb951")
const SIZE := 40
static var cache := {}
var pixels: Image
var body: String
var face: String
var weapon: String
var coat: Color
var gem: Color
var skin: Color
var swing := 0
var step := 0
var lift := 0


static func sprite(id: String, pose := "") -> Texture2D:
	var key := id+"."+pose
	if cache.has(key): return cache[key]
	if not Wardrobe.has(id): return null
	var maker = new()
	var frame: Image = maker.frame(id,pose)
	cache[key] = ImageTexture.create_from_image(frame)
	return cache[key]


func frame(id: String, pose: String) -> Image:
	var parts: PackedStringArray = Wardrobe[id].split(" ")
	body = parts[0]
	face = parts[1]
	weapon = parts[2]
	coat = Color(parts[3])
	gem = Color(parts[4])
	skin = Color(parts[5])
	pixels = Image.create_empty(SIZE,SIZE,false,Image.FORMAT_RGBA8)
	swing = 3 if pose=="out" else (-2 if pose=="cast" else 0)
	step = 2 if pose=="right" else (-2 if pose=="left" else 0)
	lift = -3 if pose=="cast" else (1 if pose=="out" else -absi(step)/2)
	match body:
		"wisp": orb(20,20+lift,8)
		"drake","hydra","phoenix","fairy": flying()
		"bug","spider": insect()
		_:
			back()
			base()
			var shift := 5 if body=="short" else 0
			if body=="ogre":
				head(12,13+lift,face,5)
				head(23,12+lift,"pilot" if id=="N01I" else "tusk",6)
			elif body in ["copter","cart"]:
				head(15,14+lift,face,5)
				if body=="cart": head(25,16+lift,"imp",5)
			else: head(20+swing,13+lift+shift,face,7)
			arms()
			equipment()
			if id=="H00U" and pose=="portrait":
				for x in [7,18,29]:
					var c: Color = [Color("6be6ff"),Color("e894ff"),Color("ff814d")][(x-7)/11]
					ball(x,5 if x==18 else 9,2,2,c)
					dot(x,4 if x==18 else 8,PEARL)
			if id=="H008":
				for i in 5: stroke(10,17+i*3,3+i%2,10+i*4,2,BRASS)
			if id=="H00K":
				ball(6,13,4,5,INK)
				stroke(6,8,8,6,1,gem)
				dot(9,5,PEARL)
			if id=="H00I":
				stroke(9,14+lift,12,20+lift,3,skin)
				stroke(27,14+lift,25,19+lift,3,skin)
				rect(15,11+lift,12,3,BRASS)
				for x in [17,24]:
					ball(x,12+lift,3,3,LEATHER)
					ball(x,12+lift,2,2,gem)
			if id=="Opgh":
				for i in 6:
					stroke(31,10+i,36,7+2*i,2,METAL)
					stroke(30,10+i,26,7+2*i,2,METAL)
				rect(30,8,2,10,LEATHER)
				rect(26,9,1,8,PEARL)
			if id=="Otch":
				stroke(8,10,21,30,6,LEATHER)
				stroke(5,12,13,6,7,LEATHER)
				stroke(6,11,13,6,2,BRASS)
				stroke(13,23,18,20,2,BRASS)
			if id=="U00F":
				stroke(11,19,21,27,1,LEATHER)
				for i in 3: stroke(12+i*3,21+2*i,14+i*3,19+2*i,1,INK)
	if id=="U00K":
		stroke(9,12,9,4,3,skin)
		stroke(10,4,20,4,4,coat)
		stroke(20,4,24,8,2,gem)
	if pose=="cast":
		for i in 6: stroke(28+(i*7)%10,8+i*4,28+(i*7)%10,6+i*4,1,gem)
	outline()
	return pixels


func dot(x:int,y:int,c:Color) -> void:
	if x>=0 and x<SIZE and y>=0 and y<SIZE: pixels.set_pixel(x,y,c)


func rect(x:int,y:int,w:int,h:int,c:Color) -> void:
	for j in h:
		for i in w: dot(x+i,y+j,c)


func stroke(x:int,y:int,a:int,b:int,w:int,c:Color) -> void:
	var steps := maxi(1,maxi(absi(a-x),absi(b-y)))
	for i in range(steps+1):
		var t := float(i)/steps
		rect(roundi(lerpf(x,a,t))-w/2,roundi(lerpf(y,b,t))-w/2,w,w,c)


func ball(x:int,y:int,w:int,h:int,c:Color) -> void:
	var dark := c.lerp(INK,0.48)
	var light := c.lerp(PEARL,0.37)
	for j in range(-h,h+1):
		for i in range(-w,w+1):
			var d := pow(i/(w+0.35),2.0)+pow(j/(h+0.35),2.0)
			if d>1: continue
			var shade := float(i)/w+1.25*j/h
			var tint := dark if shade>0.52 else (light if shade< -0.84 else c)
			dot(x+i,y+j,INK if d>0.85 and w>2 and h>2 else tint)


func outline() -> void:
	var fill := []
	for y in SIZE:
		for x in SIZE:
			if pixels.get_pixel(x,y).a>0: continue
			for delta in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
				var p: Vector2i = Vector2i(x,y)+delta
				if p.x>=0 and p.x<SIZE and p.y>=0 and p.y<SIZE and pixels.get_pixelv(p).a>0:
					fill.append(Vector2i(x,y))
					break
	for p in fill: pixels.set_pixelv(p,INK)


func orb(x:int,y:int,r:int) -> void:
	for i in 7:
		var dir := Vector2.from_angle(i*TAU/7.0+lift*0.18)
		var end := Vector2(x,y)+dir*(r+6)
		stroke(x,y,roundi(end.x),roundi(end.y),1,coat)
		ball(roundi(end.x),roundi(end.y),2,2,gem)
	ball(x,y,r+2,r+2,coat)
	ball(x,y,r,r,gem)
	ball(x-1,y-1,r-3,r-3,PEARL)


func back() -> void:
	if body in ["wing","bat"]:
		wings(18,21+lift,body=="wing")
	elif body in ["plate","cloth","robe","horse"]:
		for i in 9:
			stroke(13+i,18,3+i,31-i%3,2,coat.lerp(INK,0.48 if i%3 else 0.24))
	elif body=="mist":
		for i in 6:
			stroke(16,25,6+i*3,33+i%3+lift,3,coat)
			dot(6+i*3,37-lift%2,gem)
	elif body=="copter":
		stroke(15,3,15,13,2,METAL)
		for i in 31: rect(2+i,3+(i*3/31 if step>=0 else 3-i*3/31),1,2,BRASS if i%14 else INK)
		ball(15,4,3,2,coat)


func wings(x:int,y:int,plumes:bool) -> void:
	for d in [-1,1]:
		var tip: int = x+d*16
		for i in 7:
			var top := y-15+i*4+lift
			stroke(x+d*3,y+i,tip-d*(i%2),top,3,coat.lerp(INK,0.32))
			stroke(x+d*4,y+i,tip-d*(i%2),top,1,PEARL if plumes else coat.lightened(0.2))
		stroke(x+d*4,y,tip,y-15+lift,2,gem)
		stroke(tip,y-15+lift,tip+d*2,y-8+lift,1,gem)


func base() -> void:
	var wide := body in ["rock","brute","ogre","machine","hoof"]
	if body in ["machine","copter","cart"]:
		if body!="copter":
			for x in [8,28]:
				ball(x,31,6,5,EDGE)
				ball(x,31,4,3,METAL)
				ball(x,31,2,2,LEATHER)
		ball(17,24+lift,14,9,coat)
		ball(18,24+lift,10,7,BRASS)
		for i in 4: rect(13+i*3,23+lift,2,6-i%2,EDGE)
		stroke(5,18+lift,29,19+lift,3,METAL)
		return
	if body in ["horse","cat","lizard","deer","hoof"]:
		var fur := skin.darkened(0.36) if body!="horse" else coat.lerp(EDGE,0.32)
		for i in 4:
			var x := 7+i*6
			stroke(x,28,x+step*(1 if i%2 else -1),35,3,fur)
			rect(x+step*(1 if i%2 else -1)-1,35,4,2,EDGE)
		ball(16,28,13,5,fur)
		stroke(7,26,2,30+step,2,gem)
		if body in ["horse","cat","lizard"]:
			ball(28,25,6,7,fur)
			ball(31,25,4,4,fur.lightened(0.2))
			rect(28,22,3,2,gem)
			stroke(25,20,24,16,2,fur)
			stroke(30,20,32,16,2,fur)
			stroke(31,25,35,25,2,INK)
	elif body=="coil":
		ball(15,32,12,4,coat)
		ball(10,33,7,2,skin)
		stroke(20,28,27,32,5,skin)
		stroke(27,32,34,30-step,3,coat)
	elif body=="robe":
		for j in range(21,36):
			var width := 6+(j-21)/3
			rect(18-width,j,2*width,1,coat.lerp(EDGE,0.24))
			rect(18-width+1,j,2,1,gem)
			rect(18,j,4,1,coat.lightened(0.19))
			dot(23,j,BRASS)
		stroke(8,35,27,35,2,gem)
	elif body!="mist":
		for d in [-1,1]:
			var bx: int = 17+d*(6 if wide else 5)+d*step
			stroke(17+d*4,25,bx,33,6 if wide else 5,EDGE)
			ball(bx,31,4,4,coat)
			ball(bx+1,35-maxi(0,step*d),5,2,coat.lerp(EDGE,0.62))
			rect(bx-2,31,4,2,gem if body=="plate" else LEATHER)
	var chest := skin if body in ["brute","ogre","rock"] else coat
	ball(18,23+lift,10 if wide else 8,8,chest)
	if body in ["plate","cloth","robe","wing","bat"]:
		for d in [-1,1]:
			stroke(18+d*7,18+lift,18,24+lift,2,gem)
			stroke(18+d*7,20+lift,18,26+lift,1,coat.darkened(0.5))
		ball(18,23+lift,2,2,BRASS)
		dot(18,22+lift,PEARL)
	elif wide:
		stroke(11,18+lift,22,27+lift,3,LEATHER)
		stroke(13,18+lift,23,26+lift,1,BRASS)
	stroke(11,27+lift,24,27+lift,3,EDGE)
	rect(16,26+lift,5,3,BRASS)
	rect(17,27+lift,3,1,EDGE)


func head(x:int,y:int,style:String,r:int) -> void:
	var hair := gem if style in ["mane","crown","antler","crest"] else coat.lightened(0.08)
	var fur := skin
	if style=="skull": fur = Color("e8d6af")
	if style=="mask": fur = Color("fff2cd")
	if style in ["hood","helm","plume","pointed","void","shaman","fiend"]: fur = EDGE
	if style=="crown" and body=="plate": fur = Color("d1d5aa")
	if style in ["mane","braid","scarf","antler","hood","pointed","blind","crown"]:
		if style=="braid": hair = Color("e86933") if weapon=="bow" and body=="cloth" else BRASS
		if style=="crown" and body=="robe": hair = Color("fff2ab")
		ball(x-2,y,r+1,r+2,hair.darkened(0.24))
		stroke(x-6,y-3,x-8,y+6,3,hair)
		if style in ["scarf","blind"]:
			stroke(x-6,y-2,x-13,y-3+step,2,gem)
			stroke(x-12,y-3+step,x-16,y-7+step,2,gem)
	if style=="tree":
		for i in 5: ball(x-8+i*4,y-5-i%2,5,5,gem.darkened(0.15*i))
	if style in ["ox","horns","antler","fiend","tusk"]:
		for d in [-1,1]:
			var horn := BRASS if style=="horns" else PEARL
			stroke(x+d*5,y-3,x+d*9,y-5,4,horn.lerp(LEATHER,0.45))
			stroke(x+d*9,y-5,x+d*10,y-9,2,horn)
			dot(x+d*10,y-10,PEARL)
			if style=="antler":
				stroke(x+d*10,y-8,x+d*13,y-10,2,BRASS)
				stroke(x+d*9,y-6,x+d*6,y-10,1,BRASS)
	if style in ["panda","bear","wolf","beast","boar","imp","ghoul","tusk"]:
		for d in [-1,1]:
			ball(x+5*d,y-4,3,3,fur.darkened(0.12))
			if style not in ["bear","panda"]: stroke(x+d*5,y-3,x+d*10,y-9,2,fur)
	ball(x,y,r,r,fur)
	if style=="stone":
		for i in 4:
			ball(x-5+4*i,y-4-i%2,3,4,skin)
			rect(x-6+4*i,y-6-i%2,2,2,skin.lightened(0.47))
	if style=="snake":
		for i in 5:
			var s := x-7+i*4
			stroke(s,y-4,s+i%2,y-9+i%3,3,coat)
			ball(s+i%2,y-9+i%3,2,2,skin)
			dot(s+i%2+1,y-9+i%3,gem)
	if style in ["helm","plume","pilot","crest","sailor","shaman","pointed","beetle"]:
		ball(x,y-3,r+1,r-1,coat)
		stroke(x-r,y-3,x+r,y-3,2,gem)
		for d in [-1,1]: stroke(x+r*d,y-3,x+(r-1)*d,y+4,2,coat)
		if style=="pointed":
			for i in 8: stroke(x-7+i,y-5,x+7-i,y-5-i,2,coat)
			rect(x-9,y-4,19,2,gem)
		if style=="sailor":
			stroke(x-r,y-4,x,y-8,3,coat)
			stroke(x+r,y-4,x,y-8,3,coat)
			rect(x-1,y-7,3,4,BRASS)
		if style in ["plume","crest","beetle"]:
			stroke(x+1,y-4,x+3,y-10,3,gem)
			stroke(x+2,y-10,x-5,y-10+step,3,coat.lightened(0.16))
			stroke(x-5,y-10+step,x-8,y-7+step,2,coat)
	if style in ["sage","dwarf"]:
		ball(x-3,y-4,r,r-2,PEARL)
		ball(x-6,y,3,5,PEARL.darkened(0.25))
		ball(x+4,y-5,4,2,PEARL)
	if style=="china":
		for i in 7:
			rect(x-11+2*i,y-4-i,23-4*i,1,gem.lerp(LEATHER,0.06*i))
		rect(x-10,y-4,21,2,coat)
	if style=="mohawk":
		for i in 5:
			stroke(x-4+i*2,y-4,x-5+i*2,y-8-i%3,3,gem)
	if style=="crown":
		for i in 4: stroke(x-6+i*4,y-4,x-7+i*5,y-8-(i%2),2,BRASS)
		rect(x-r,y-5,2*r+1,3,BRASS)
		rect(x-1,y-6,3,4,gem)
		dot(x,y-5,PEARL)
	if style in ["mane","braid","blind","scarf"]:
		for i in 4:
			stroke(x-6+3*i,y-6,x-5+4*i,y-4-(i%2)*3,3,hair)
		if style=="braid":
			for i in 4: ball(x-8-i,y+2+i*2,2,2,hair)
	if style=="hood":
		stroke(x-r+1,y-2,x+1,y-r-1,2,coat.lightened(0.2))
		stroke(x+1,y-r-1,x+r,y-2,2,coat.lightened(0.2))
		dot(x+1,y-r,gem)
	for d in [-1,1]:
		var ex: int = x+1+d*3
		if style=="pilot": ball(ex,y,3,3,BRASS)
		if style=="panda": ball(ex,y,3,3,INK)
		stroke(ex-d,y-1,ex+2*d,y-2,2,INK)
		rect(ex-2,y,4,2,INK)
		var light := gem if style not in ["mask","pilot","panda","sage","braid","mane"] else PEARL
		rect(ex-1,y,2,1,light)
		dot(ex-1,y+1,light.darkened(0.17))
		if style=="mask":
			stroke(ex+d,y+1,ex+2*d,y+3,1,coat)
			dot(ex-d,y+3,coat)
	if style=="blind": rect(x-r+1,y-1,2*r-1,3,INK)
	if style in ["sage","dwarf","sailor","antler","china"]:
		var beard := PEARL if style in ["sage","dwarf"] else (INK if style!="antler" else gem)
		for j in 7:
			var w := 5-j/2
			rect(x+1-w,y+3+j,w*2,1,beard.lerp(EDGE,0.065*j))
			dot(x-1,y+3+j,beard)
		rect(x,y+3,3,1,INK)
	elif style in ["bear","panda","ox","tusk","boar","wolf","beast"]:
		ball(x+2,y+4,5,3,fur.lightened(0.22))
		rect(x+1,y+2,3,2,INK)
		if style in ["tusk","boar","wolf","beast","ox"]:
			for d in [-1,1]: stroke(x+2+d*3,y+5,x+2+d*4,y+2,2,PEARL)
	elif style in ["skull","ghoul","fiend","mask"]:
		rect(x-2,y+3,7,2,INK)
		for j in 3: rect(x-1+j*2,y+3,1,2,PEARL)
	elif style in ["scarf","void","helm","plume","shaman"]:
		rect(x-4,y+3,11,3,coat)
		stroke(x-3,y+4,x+1,y+6,1,gem)
		stroke(x+1,y+6,x+5,y+4,1,gem)
	if style in ["helm","beetle","mask","plume"]:
		rect(x,y-4,2,6,gem if style!="mask" else coat)
		dot(x,y-4,PEARL)


func arms() -> void:
	if body in ["copter","cart"]: return
	var big := body in ["brute","rock","ogre","plate","hoof","machine"]
	for d in [-1,1]:
		var hand: int = 17+10*d+(swing if d>0 else step)
		var y := 25+lift+(0 if d<0 else mini(0,swing*2))
		var size := 5 if big else 4
		stroke(18+d*8,19+lift,hand,y,5 if big else 4,coat)
		ball(18+d*9,20+lift,size,size,coat.lightened(0.06))
		stroke(18+d*9-size+2,18+lift,18+d*9+size-2,18+lift,1,gem)
		ball(hand,y,size-1,size-1,skin)
		rect(hand-2,y-1,4,1,skin.lightened(0.27))
	if body=="plate" and weapon not in ["great","glaive"]:
		ball(8,25+lift,5,6,coat)
		ball(8,25+lift,4,5,gem)
		ball(8,25+lift,3,4,coat)
		rect(7,23+lift,2,5,BRASS)


func equipment() -> void:
	var x := 28+swing
	var y := 25+lift+mini(0,swing*2)
	match weapon:
		"knife","blade","glaive","twin","sword","katana","great","cleaver":
			for d in ([-1,1] if weapon=="twin" else [1]):
				var hand: int = x if d>0 else 7
				var h := 10 if weapon=="knife" else (18 if weapon in ["great","katana"] else 14)
				var p: int = hand+d*5
				var width := 5 if weapon in ["great","cleaver"] else 3
				var metal := METAL if weapon not in ["twin","glaive"] else gem
				stroke(hand-d,y+4,hand+d,y-3,2,LEATHER)
				stroke(hand+d,y-3,p,y-h+absi(swing),width,metal)
				stroke(hand+d*2,y-3,p+d,y-h+absi(swing)-1,1,PEARL)
				stroke(hand-2*d,y-4,hand+4*d,y-2,2,BRASS)
				dot(hand,y-3,gem)
				if weapon in ["twin","glaive","katana"]:
					stroke(p,y-h+absi(swing),p-3*d,y-h-3+absi(swing),2,metal)
				if weapon=="glaive":
					stroke(hand,y,hand+6,y+7,2,gem)
					stroke(hand+6,y+7,hand+4,y+9,2,PEARL)
		"bow":
			stroke(x-2,y-11,x+4,y-5,2,gem)
			stroke(x+4,y-5,x+4,y+3,2,BRASS)
			stroke(x+4,y+3,x-2,y+9,2,gem)
			stroke(x-2,y-11,x-2-swing,y-1,1,PEARL)
			stroke(x-2-swing,y-1,x-2,y+9,1,PEARL)
			stroke(x-4,y-1,x+7,y-1,1,PEARL)
			rect(x+6,y-2,2,3,METAL)
		"claw","fist":
			for d in [-1,1]:
				var at: int = x if d>0 else 6
				ball(at,y,4,4,coat)
				for i in 3: stroke(at-2+2*i,y,at-2+2*i+(i-1)*2,y-(3 if weapon=="fist" else 7)+i,2,PEARL)
		"gun","rocket":
			stroke(14,27+lift,35,y-5,5,LEATHER)
			stroke(19,24+lift,36,y-6,3,METAL)
			rect(34,y-8,4,6,EDGE)
			rect(32,y-7,2,4,BRASS)
			if weapon=="rocket": rect(33,y-7,5,4,gem)
			if swing>0: ball(37,y-6,2,3,BRASS)
		"fire","acid","zap","spark","wave","frost","flask","bomb":
			var c := gem
			if weapon=="wave": c = Color("62e1ff")
			ball(x+2,y-4,5,5,coat.lerp(INK,0.4) if weapon=="bomb" else c)
			if weapon=="zap":
				stroke(x+6,y-15,x,y-8,2,gem)
				stroke(x,y-8,x+5,y-8,2,gem)
				stroke(x+5,y-8,x+1,y-1,2,PEARL)
			if weapon in ["fire","acid"]:
				for j in 3: stroke(x+j*2,y-6,x+j*2+1,y-11-(j%2)*3,2,c)
			if weapon in ["flask","bomb"]:
				rect(x+1,y-11,3,4,METAL)
				rect(x,y-12,5,2,LEATHER)
			ball(x+1,y-5,2,2,PEARL)
			for i in 3: dot(x+5-i*4,y-11-i%2*2,c)
		"hook","anchor","saw":
			if weapon=="saw":
				for i in 8:
					var d := Vector2.from_angle(i*TAU/8+step*0.3)
					stroke(x+1,y,x+1+int(8*d.x),y+int(8*d.y),3,METAL)
				ball(x+1,y,6,6,METAL)
				ball(x+1,y,4,4,BRASS)
				ball(x+1,y,2,2,EDGE)
			else:
				stroke(x+2,y-8,x+2,y+6,3,METAL)
				ball(x+2,y-8,3,3,METAL)
				rect(x+1,y-9,2,2,EDGE)
				for d in ([-1,1] if weapon=="anchor" else [1]):
					stroke(x+2,y+6,x+2+5*d,y+4,3,METAL)
					stroke(x+2+5*d,y+4,x+2+5*d,y-2,2,PEARL)
				if weapon=="hook": rect(4,y-9,6,10,METAL)
		"rock": ball(8,25+step,6,6,skin)
		_:
			for d in ([-1,1] if weapon=="axes" else [1]):
				var at: int = x if d>0 else 7
				var top := y-13
				var end: int = at+2*d
				var size := 5 if weapon=="log" else 3
				stroke(at-d,y+6,end,top,size,LEATHER)
				stroke(at-d+1,y+5,end+1,top,1,BRASS)
				match weapon:
					"maul","mace","club","log":
						var material := LEATHER if weapon in ["log","club"] else METAL
						rect(end-5,top-3,10,8,material)
						rect(end-4,top-3,8,2,material.lightened(0.4))
						rect(end-2,top-4,4,10,gem)
					"axe","axes","scythe","shovel":
						var c := METAL if weapon!="scythe" else gem
						ball(end,top+1,5,5,c)
						ball(end,top+1,3,4,coat)
						if weapon=="scythe": stroke(end+2,top,end-8,top-6,2,c)
						if weapon=="shovel": rect(end-3,top-4,7,8,METAL)
						rect(end-1,top-3,2,9,BRASS)
					"fork","spear","sting":
						for i in ([-1,0,1] if weapon=="fork" else [0]):
							stroke(end,top+4,end+i*3,top-1,2,METAL)
							stroke(end+i*3,top-1,end+i*3+1,top-5,2,gem)
					"branch":
						for i in 3: ball(end-3+3*i,top+i%2,3,4,gem)
					_:
						ball(end,top,4,4,BRASS)
						ball(end,top-1,3,3,gem)
						dot(end-1,top-2,PEARL)
						dot(end,top-6,gem)


func flying() -> void:
	if body=="fairy":
		for d in [-1,1]:
			for j in 2:
				var x: int = 18+10*d
				var y := 11+j*13+lift
				ball(x,y,6,8,gem)
				ball(x,y,4,6,coat)
				ball(x,y,2,3,skin)
		ball(18,23,5,7,skin)
		head(19,16+lift,"imp",7)
		stroke(16,26,14+step,30,3,skin)
		stroke(14+step,30,20,34,2,gem)
		return
	wings(18,21+lift+step,body=="phoenix" or weapon=="frost")
	stroke(15,24,10,31+step,6,coat)
	stroke(10,31+step,4,31,4,skin)
	stroke(4,31,1,25+step,2,gem)
	ball(18,22+lift,10,8,coat)
	ball(20,25+lift,6,6,skin)
	for i in 3:
		stroke(16,22+lift+i*3,23,23+lift+i*3,1,gem)
	for d in ([-1,1] if body=="hydra" else [1]):
		if d<0:
			coat = Color("b63e2a")
			skin = Color("e05d2d")
			gem = Color("ffdc49")
		var x: int = 18+8*d+swing
		stroke(20,22,x,15+lift,7,skin)
		head(x,14+lift,face,5)
		ball(x+2,18+lift,5,3,BRASS if body=="phoenix" else skin)
		rect(x+2,18+lift,5,1,INK)
		rect(x+3,18+lift,1,2,PEARL)
		stroke(x-2,10+lift,x-5,5+lift,2,gem)
	if body=="phoenix":
		for i in 5: stroke(17+i*2,24,3+i*3,35-i%2*6,2,gem if i%2 else skin)


func insect() -> void:
	for d in [-1,1]:
		for i in 4:
			var bend := i*5+12+lift
			var x: int = 18+d*(13+i%2*2)
			stroke(17,22,x,bend,3,coat)
			stroke(x,bend,x+3*d,bend+7+step*(i%2),2,skin)
			dot(x,bend-1,gem)
	ball(15,16+lift,10,11,coat)
	ball(17,18+lift,8,8,skin)
	for i in range(-1,2): rect(15+i*5,9+lift,3,5,gem)
	head(21,21+lift,face,6)
	if body=="spider":
		for i in 4: rect(16+i*3,19+lift-i%2,2,2,gem)
	for d in [-1,1]:
		ball(19+9*d,27+lift,5,4,skin)
		stroke(19+9*d,29,19+6*d,32+swing,3,gem)
	if weapon=="sting" and body=="bug":
		stroke(8,19,6,7,3,skin)
		stroke(6,7,13,4,4,skin)
		stroke(13,4,16,8,2,gem)
