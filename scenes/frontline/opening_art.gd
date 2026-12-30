extends RefCounted
## Small original pixel sprites in the project's palette. All offsets are relative
## to the unit's feet. Movement, charge and release are sampled from the simulator.

const STOMP := preload("res://scenes/frontline/lane_data.gd").OPENING.stomp
const PALETTE := {
	"x":"151324","p":"322348","v":"584178","l":"8765ab","s":"aba4cd","w":"fff3c6",
	"b":"5d2937","r":"962438","o":"e54a27","f":"ff822e","g":"ffbe42","y":"ffdf78",
	"t":"8d4c38","m":"bd6b3b","h":"e39954","a":"874745","k":"ffbd80","c":"fbeaab",
	"u":"244464","q":"3385a1","i":"75e5de","d":"4b2d35","e":"724136","n":"bc8661"
}
const SHADOW := [
	"  x                  x  ",
	" xpx     x    x      xpx",
	" xvx    xrxx xrxx   xvx ",
	" xvpx  xroxpxporx  xpvlx",
	" xlvpx xofrxxrofx xpvxx ",
	"  xlvpxxfoppprofxpvlx   ",
	"   xvpvppxxxxxxxpvpx    ",
	"    xxpppxpxpxpppxx     ",
	"    xppxgyoxxoygxppx    ",
	"  xxpvxxrffxxffrxxvpxx  ",
	" xlvppxxxrxppxrxxxppvlx ",
	"xvpxxroxpxvppvxpxorxxpvx",
	"xx pxrfopxwwwwxpofrxp xx",
	"  xvporgoxxxxxogropvx   ",
	" xvvpxxrfooyyofrxxpvvx  ",
	" xppx  xppoffoppx  xppx ",
	"xpox   xxvprrpvxx   xopx",
	"xxfx    xppoxppx    xfxx",
	" xox   xvpoxxvppx   xox ",
	" xx    xpppx xvpvx   xx ",
	"      xvpxrxx xppx      ",
	"      xpx xox  xpvx     ",
	"      xx  xx    xxx     ",
]
const MAGE := [
	"           x    x      ",
	"       x  xfx  xox     ",
	"      xoxxfgfx xfx     ",
	"      xfffgffxxofxx    ",
	"    xxoggggffffrrofxx  ",
	"   xofgfggffffoooorx   ",
	"  xofgfyygfffoorrroox  ",
	"  xofgyffogfoobkgfrx   ",
	" xofffoooggobkkckrox   ",
	" xoforrrrookkkxxkkox   ",
	" xoorroorkkkkuxckkbx   ",
	" xroorrorbakkkukckx    ",
	" xrorbroogbaakkkkx     ",
	"  xrobrwgyrbbabxx      ",
	"  xrrxxoyggofgyx       ",
	" xroxxkbxrorfiox       ",
	" xrrxkkxrbbyygox       ",
	" xrxxxgxroorrbrox      ",
	" xx xgraoffobxoxfx     ",
	"   xgyroorrkx xrgx     ",
	"   xxorgyxbx  xgxx     ",
	"    xxx xpx   xpx      ",
	"        xx    xxx      ",
]
const KHAN := [
	"           x      x     ",
	"          xcx    xcx    ",
	"          xscxxxxcsx    ",
	"          xshooooosx    ",
	"           xggfffggxx   ",
	"          xhggggggyfx   ",
	"          xxttkxxhtox   ",
	"           xebhwxhmx    ",
	"         xxxemttttmxx   ",
	"        xgsyxbeaaebygx  ",
	"        xyssgxdddbgswx  ",
	"        xgslggggggysgx  ",
	"        xxtxqiuuuiqxx   ",
	"  xxxxxxxeexqguiguxmx   ",
	" xdhhmmmmetxugygyuxmx   ",
	" xexhhttttexxxggxxxtx   ",
	"xexxhttttttetthhttxx    ",
	"xd xmeteeeeeeemmtex     ",
	"x   xebddxxxxebdex      ",
	"    xexdx   xexdx       ",
	"   xmx xex  xmx xex     ",
	"   xxx xxx  xxx xxx     ",
]
const SCOUT := [
	"          x   x     ",
	"         xnxxxnx    ",
	"         xcgffcx    ",
	"         xfooorx    ",
	"          xnhxhx    ",
	"         xxttwwx    ",
	"        xhxeetx     ",
	"        xmhgqimx    ",
	"        xetuggex    ",
	"  xxxxxxxdxqugxx    ",
	" xthhhmtedxggmx     ",
	"xexhmttmmethtmx     ",
	"xdxheeeeettoex      ",
	"x  xtdxxxxtdex      ",
	"   xdxex xextx      ",
	"  xdx xx xdx xx     ",
	"  xxx    xxx        ",
]
# Each patch replaces rows in a 24-pixel cel. The bottom of every cel is
# anchored at the same foot position for selection and collision.
const CELLS := {
	"ninja_mage":{
		"back":[6,[
			"  xofgfyggfffgfffooox", "  xfgfooggffgfffffroox",
			" xoforrogfffgofffrox", " xrorfoogffoofforox",
			" xrrorofffoorroorx", " xrobrrofooorrbrx",
			" xrobbrroorrrxagx", "  xrbxrrrbbxxyggx",
			"  xrrxxgyggggyxkx", " xroxbkbxrygbxkx",
			" xrrxkkxrrbybrxkx", " xrxxgxxrgggggxgx",
		]],
		"cast":[12,[
			" xrorbroogbaakkkkx xgx", " xroobxwgyrrbabxxxxkkx",
			"xorrxxyoyggofgyxkkakx", "xrrxxkkbxrorfioxgxxx",
			"xrxxkkxxrbbyygoxx", "xx xgxxroorrbrox",
			"  xgyraoffobxoxfx", " xgyrorrrokx xrgx",
		]],
		"out":[12,[
			" xrorbroogbaakkkkx", "  xrobrwgyrbbabxxxxxx",
			"  xrrxxoyggofgyggakkkx", " xroxxkbxrorfioxgxxxx",
			" xrrxkkxrbbyygox", " xrxxxgxroorrbrox",
			" xx xgrroffobxoxfx", "   xgyroorrkx xrgx",
		]],
		"left":[18,[
			" xxxgyraooogrbxx", "  xggroorrxkxrx",
			"   xorgyxkxxxgx", "    xxx xpx  xx", "        xx",
		]],
		"right":[18,[
			" xx xyraoffobxoxfx", "    xgyorrbxxkxrgx",
			"    xxorgxxx xkxx", "       xxx   xpx", "              xx",
		]],
	},
	"wind_hunter":{
		"back":[6,[
			"   xvpvppxxxxxxxpvpx", "    xxppvxvpvpvppxx",
			"    xppxpppvppppxppx", "  xxpvxxpvplvpvpxxvpxx",
			" xlvppxxxvpglpvxxxppvlx", "xvpxxroxppxofxppxorxxpvx",
			"xx pxrfopxvrrvxpoffxp xx", "  xvporgoppffppgropvx",
			" xvvpxxrrpopfoprrxpvvx", " xppx  xppvrrvppx  xppx",
		]],
		"cast":[7,[
			"x   xxpppxpxpxpppxx    x", "xfx xppxgyoxxoygxppx xfx",
			"xooxpvxxrffxxffrxxvpxoox", "xrvvppxxxrxppxrxxxppvvrx",
			" xppxroxpxvppvxpxorxppx", "  xxxrfopxwwwwxpofrxxx",
			"    xorgoxxxxxogrox", "     xxrfggwwgfrxx",
			"       xppofwoppx", "       xxvpffpvxx", "        xppoxppx",
			"       xvpoxxvppx", "       xpppx xvpvx",
		]],
		"out":[11,[
			"xvpxxroxpxvppvxpxorxxpvx", "xx pxrfopxwwwwxpofrxp xx",
			"  xvporgoxxxxxogropvxxx", " xvvpxxrfggyygfrxxpvvfx",
			" xppx  xppoffoppx  xfox", "xpox   xxvprrpvxx   xx",
			"xxfx    xppoxppx", " xox   xvpoxxvppx", " xx    xpppx xvpvx",
		]],
		"left":[19,["      xvppxx xvpvx","     xvpxrfxx xppx","    xppx xox   xvx","    xxx  xx"]],
		"right":[19,["       xpppxx xvpvx","       xvpxrxx xppx","        xx xfx  xpvx","           xx   xxx"]],
	},
	"khan":{
		"left":[19,["   xex dx    xedxx","  xmx  xex    xmxx","  xxx  xxx    xxx"]],
		"right":[19,["    xedxx  xex  xdx","     xmxx xmx   xex","     xxx  xxx   xxx"]],
		"rear":[17,["xd xmeteeeeeeemtxxex","x   xebddxxxxtttxxmx","    xexdx    xdmx xx","   xmx xex   xxx","   xxx xxx"]],
	},
	"outrunner":{
		"left":[14,["  xdx ex  xdxex"," xdx  xx   xdx"," xxx       xxx"]],
		"right":[14,["   xdxex  xdx ex","    xdx  xdx  xx","    xxx  xxx"]],
	},
}
# Hand-drawn 18 x 18 glyphs. The first three share a silhouette, with one,
# two or three pips on the exposed lower left edge to show increasing reach.
const GLYPHS := [
	[
		"          r", "      r  ro    r", "      o  og   or", "   r rog yg  ro",
		"   o  go wy ogr", " r  go g wy og  r", " ro  ygwywygy  or", "  og  wwwwyy  go",
		"   gwgwwwyygogo", "  roywwwywwygor", "ooogyywwwwyygoo", " rroorgyyygroorr",
		"   rrrooooorrr", "     rrrrrrr",
	],[
		"        g   g", "   o    y   y   o", "    g  oggr g  g", "     yogyygyyog",
		"  o  gwyyyyyywg  o", "   ggyyyyyyyyygg", "    yyrroooroyy", "  o yy xxoxx yy o",
		" o  ggxxgrgxxgg  o", "    ogyyrrryygo", "   goroyyyyyrrog", "  g  rogyyygorr g",
		"     rrgygygorr", "    rr  o o  rr", "    r   r r   r",
	],[
		"      rr", "    roooor", "      roggor", "        rogyr", "  rrr    rogyor",
		"    roghhggoygr", "rr    rooggygwr", "  rroooggyyygwy", "     rogywwwwwy",
		"   roogywwwwwwy", "rrroogggyywwwgy", "   roggggyyywgr", "  rroorrrgyygr",
		"  rr   rogogr", "     rogogr", "   rroor",
	],[
		"     rogyygor", "     rogyygor", "    r ogyygo r", "    o rgwwgr o",
		"   or rywwyr ro", "    r  ywwy  r", "   r  ogwwgo  r", "  rooogywwygooor",
		" roygyyywwyyygyor", " ogyr gywwyg rygo", " gy  ogwwwwgo  yg", " gyrrygywwygyrryg",
		" ogyyyywwwwyyyygo", "  roygggyygggyor", "   rroooooooorr",
	],[
		"           o", "        r  go", "       o  rgo", "       go rggr", "    r  gg oygr",
		"     o gyogwyr  o", "     oggwygwyr ro", "     ogywwyyg oyr", "  r  rgywwyygoygr",
		"  ro ogywwwwwygr", "   rggyywwwwwygr", "   roywwwwwyygo", "    roywwwwygo",
		"     roywwygor", "       rooor", "         r",
	],[
		"          rrogyyr", "         rogyyyg", "        rogywwg", "       rogywwgo",
		"      rogywwgr", "     rogywwgo", "    rogywwwyyygo", "   rogywwwwwwgo",
		"  rogyyyywwwgo", "  rrooogwwygo", "      ogwygo", "     ogwyor", "    ogwyor",
		"   ogyor", "  ogor", " ro", "r",
	],
]
static var textures := {}


static func skill_icon(id: String, slot: int) -> Texture2D:
	var key := id + str(slot)
	if textures.has(key): return textures[key]
	var shadow := id == "wind_hunter"
	var index := (0 if slot < 3 else 1) if shadow else slot+2
	var base := Color(["41182a","381535","281646","3b1026"][slot] if shadow else ["571d12","473118","421725","37133b"][slot])
	var palette := PALETTE.duplicate()
	if shadow and slot in [1,2]:
		palette.r = "862753" if slot == 1 else "58367f"
		palette.o = "ec4669" if slot == 1 else "b355ef"
		palette.g = "ff9679" if slot == 1 else "ed93ff"
		palette.y = "ffdeaf" if slot == 1 else "ffe4fb"
	var image := Image.create_empty(18,18,false,Image.FORMAT_RGBA8)
	for y in 18:
		for x in 18:
			var v := Vector2(x-9,y-9)
			var color := base.darkened(clampf(v.length()*0.045,0,0.65))
			if (x+y*3)%8==0: color = color.lightened(0.042)
			if y > 0 and y <= GLYPHS[index].size():
				var row: String = GLYPHS[index][y-1]
				if x < row.length() and row[x] != " ": color = Color(palette[row[x]])
			if index == 0 and y >= 15 and y <= 16 and x%3 != 0 and x < 3*(slot+1):
				color = Color("fff2a1")
			image.set_pixel(x,y,color)
	textures[key] = ImageTexture.create_from_image(image)
	return textures[key]


static func sprite(id: String, pose := "") -> Texture2D:
	var key := id + pose
	if textures.has(key): return textures[key]
	var rows: Array = {"wind_hunter":SHADOW,"ninja_mage":MAGE,"khan":KHAN,"outrunner":SCOUT}[id].duplicate()
	if not pose.is_empty():
		var patch: Array = CELLS[id][pose]
		for i in patch[1].size(): rows[patch[0]+i] = patch[1][i]
	var image := Image.create_empty(24,24,false,Image.FORMAT_RGBA8)
	for y in rows.size():
		var line: String = rows[y]
		for x in line.length():
			if line[x] != " ":
				image.set_pixel(x + (2 if id=="outrunner" else 0),y+24-rows.size(),Color(PALETTE[line[x]]))
	textures[key] = ImageTexture.create_from_image(image)
	return textures[key]


static func paint(canvas: Node2D, u: Dictionary, px: Vector2, clock: float, charge: float, swing: float, marked: bool, masks: Dictionary) -> void:
	var hero: bool = u.kind == "hero"
	var id: String = u.hero_id if hero else u.kind
	var size := 48 if id != "khan" else 60
	var facing: Vector2 = u.dir
	var sign_x := -1.0 if facing.x < -0.02 else 1.0
	var beat := sin(clock*13) if u.moving else sin(clock*3.2)
	var pose := ""
	if hero and charge > 0.08:
		pose = "cast"
	elif hero and swing > 0.35:
		pose = "out"
	elif hero and facing.y < -0.72:
		pose = "back"
	elif id == "khan" and u.stomp_left >= 0:
		pose = "rear"
	elif u.moving and absf(beat) > 0.35:
		pose = "left" if beat < 0 else "right"
	var tex := sprite(id,pose)
	var mask: Texture2D = masks[tex]
	var lift := roundf(absf(beat)*3) if u.moving else roundf(beat)
	var p := px - Vector2(0,lift)
	var tint := Color("fb5c32") if id == "wind_hunter" else Color("ffb344")
	var fire: Vector2 = p - Vector2(0,size*0.49)
	if not hero:
		if u.stomp_left >= 0:
			var rise: float = 1.0 - u.stomp_left / STOMP.windup
			p.y -= roundf(rise*12.0)
			canvas.draw_arc(u.pos,30,-PI/2,TAU*rise-PI/2,32,Color("ffde89"),3)
		var hand := p+Vector2(16*sign_x,-size*0.40)
		var head := hand+Vector2(10*sign_x,-size*0.54).rotated(sign_x*(1.5*swing-charge*0.38))
		canvas.draw_line(hand+Vector2(-3*sign_x,12),head,Color("321d28"),5)
		canvas.draw_line(hand+Vector2(-3*sign_x,12),head,Color("df9950"),2)
		for i in 3:
			var w := 10-3*i if id=="khan" else 4-i
			canvas.draw_rect(Rect2(head.x-w,head.y-4+i*4,2*w,4),[Color("fff2c0"),Color("96c8d0"),Color("3d7489")][i])
	else:
		for i in 7:
			var age := fposmod(clock*1.7 + i*0.147,1.0)
			var ember := p + Vector2(18*sin(i*11.0+age),-12.0-age*40)
			canvas.draw_rect(Rect2(ember.round(),Vector2(2,3)),Color(tint,(1-age)*0.8))
		if id == "wind_hunter":
			for n in 2:
				var r := 22.0 + charge*9 - n*6
				canvas.draw_circle(fire,r,Color("e63429",0.14+charge*0.20))
	var box := Rect2((p-Vector2(size/2.0,size)).round(),Vector2(size*sign_x,size))
	if marked:
		for offset in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
			canvas.draw_texture_rect(mask,Rect2(box.position+offset*2,box.size),false,Color("ffda78"))
	canvas.draw_texture_rect(tex,box,false,Color("97aeef") if u.stun>0 else Color.WHITE)
	if u.flash > 0: canvas.draw_texture_rect(mask,box,false,Color(1,0.95,0.82,u.flash*0.72))
	if not hero: return
	var hand := fire + facing*(17-5*charge + 11*swing)
	if id == "ninja_mage" and pose == "cast":
		hand = p + Vector2(19*sign_x,-22.0-9.0*charge)
	var radius := 4.0 + 6*charge + 2*swing
	if charge > 0 or swing > 0 or id == "ninja_mage":
		canvas.draw_circle(hand,radius*1.7,Color(tint,0.25))
		canvas.draw_rect(Rect2((hand-Vector2.ONE*radius*0.68).round(),Vector2.ONE*roundf(radius*1.36)),tint)
		canvas.draw_rect(Rect2((hand-Vector2.ONE*radius*0.36).round(),Vector2.ONE*roundf(radius*0.72)),Color("fff8bb"))
	if charge > 0:
		for i in 3:
			var ember := hand + Vector2.from_angle(clock*5+i*TAU/3)*(13-charge*6)
			canvas.draw_rect(Rect2(ember.round(),Vector2(3,3)),Color("fff0ad"))
