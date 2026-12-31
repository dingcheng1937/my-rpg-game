extends "res://scenes/hero_lab/pixels.gd"

## Map art is preferred where present. These symbols also work in an offline
## export with no local client or map. Raw IDs keep a spell's art when stolen.
const MOTIFS := {
	"A02A":"arrowV", "A17O":"waveV", "ACac":"auraA", "A0IN":"swapB", # 复仇之魂
	"A020":"boltB", "A2WQ":"boltI", "A0N5":"auraB", "A29G":"stormA", # 奥林匹斯之王
	"A0DW":"wingN", "A0DX":"heartM", "A01B":"leafN", "A0DY":"arrowT", # 魅惑魔女
	"A0FN":"waveT", "A0G6":"waveB", "A0KX":"swapT", "A0G8":"mirrorI", # 变体精灵
	"A1E9":"starI", "A04C":"lockI", "AHab":"auraB", "A03R":"iceI", # 水晶室女
	"A190":"hammerB", "A01K":"bladeG", "A2IS":"shoutB", "A1WH":"fistR", # 流浪剑客
	"A063":"mirrorT", "A24D":"webN", "A2KU":"waveI", "A07U":"noteT", # 娜迦海妖
	"A0SK":"rockE", "A0DL":"totemA", "A0DJ":"quakeE", "A0DH":"quakeR", # 撼地神牛
	"A0RG":"smokeV", "A00J":"eyeS", "A0DZ":"bladeV", "A0K9":"bootV", # 隐形刺客
	"A0A5":"pawE", "A1EF":"clawM", "A0A8":"auraN", "A0AG":"pawG", # 德鲁伊
	"A01F":"flameF", "A027":"sunF", "A18X":"ghostF", "A01P":"boltF", # 秀逗魔导士
	"A05G":"spinR", "A047":"healN", "A00K":"bladeF", "A0M1":"bladeA", # 主宰
	"A14L":"silenceV", "A0LZ":"bladeV", "A2NT":"skullV", "A0L3":"silenceA", # 沉默术士
	"A01Z":"leafN", "A26N":"leafP", "A2ML":"shieldN", "A07Z":"treeN", # 树精卫士
	"A1AA":"quakeA", "A1A8":"ghostT", "A1CD":"auraT", "A1A1":"rockR", # 牛头人酋长
	"A085":"sunA", "A10X":"dropB", "A112":"healT", "A2XQ":"ghostA", # 光之守卫
	"A03Y":"quakeE", "A1P9":"clawF", "A2X2":"clawR", "A0LC":"shoutR", # 熊战士
	"A04W":"flameF", "A011":"flameR", "A083":"dropR", "A088":"starA", # 食人魔魔法师
	"A049":"boltR", "A05E":"rocketF", "A0BQ":"gearE", "A065":"gearB", # 地精修补匠
	"A21E":"treeN", "A01O":"gateT", "AEfn":"leafN", "A1W8":"stormN", # 先知
	"A10D":"arrowA", "A30C":"smokeS", "A0YK":"bootA", "A0DB":"mirrorA", # 幻影长矛手
	"A0LL":"rockE", "A0BZ":"rockG", "A19Q":"shieldG", "A0CY":"fistE", # 山岭巨人
	"A05J":"bombR", "A06H":"webI", "A06B":"skullF", "A0AK":"bombN", # 地精工程师
	"A0KM":"crossM", "A0LV":"starA", "A28T":"wingA", "A0LT":"healA", # 圣骑士
	"A042":"moonI", "A041":"bladeI", "A062":"auraV", "A054":"moonV", # 月之骑士
	"A2ZO":"bombE", "A03S":"skullR", "A03U":"targetG", "A04P":"targetR", # 矮人狙击手
	"A0BE":"axeM", "A21L":"spinA", "A0O0":"heartR", "A1EJ":"fistA", # 巨魔战将
	"A010":"boltA", "A0RX":"maskN", "A00P":"linkA", "A00H":"snakeF", # 暗影萨满
	"A1TA":"linkT", "A1T8":"orbI", "A28Q":"boltB", "A1TB":"gateI", # 守护精灵
	"A06M":"hammerE", "Acdh":"drinkE", "A0MX":"fistE", "A0MQ":"mirrorN", # 熊猫酒仙
	"A00S":"quakeE", "A2ON":"bladeM", "A00V":"shieldM", "A2O6":"bootF", # 半人马酋长
	"A004":"bladeA", "A1IQ":"maskS", "A07A":"bootT", "A0B4":"targetA", # 赏金猎人
	"A03F":"flameF", "A2AI":"dragonE", "A0CL":"dropN", "A03G":"dragonR", # 龙骑士
	"A022":"dropB", "AEbl":"gateV", "A0KY":"shieldV", "A2WE":"orbV", # 敌法师
	"A026":"arrowI", "A2WF":"waveI", "A2O2":"auraI", "A0VC":"bowB", # 卓尔游侠
	"A08N":"healA", "A08V":"shieldA", "A06A":"auraR", "A0ER":"wingA", # 全能骑士
	"A0O1":"axeE", "A0BD":"heartN", "A0OO":"wingN", "A0O2":"shoutE", # 兽王
	"A0O7":"flameI", "A0O6":"iceB", "A2VO":"dropF", "A0O5":"flameF", # 双头龙
	"A0IL":"dropP", "A1NI":"drinkN", "A0O3":"starA", "ANcr":"fistP", # 炼金术士
	"A0KV":"starV", "A0L8":"arrowB", "A0LN":"bootI", "A0KU":"moonS", # 月之女祭司
	"A14P":"ghostB", "A14R":"spiralB", "A0QW":"boltI", "A14O":"orbB", # 风暴之灵
	"A0QP":"healR", "A0QN":"arrowF", "A0QQ":"heartM", "A0QR":"clawR", # 神灵武士
	"A1EA":"shieldV", "A0RV":"eyeV", "A0RO":"bladeV", "A0RP":"webV", # 圣堂刺客
	"A0S9":"orbV", "A0SC":"moonM", "A0SB":"gateV", "A0S8":"linkV", # 仙女龙
	"A0Z4":"rocketE", "A0Z5":"gearF", "A0Z6":"rocketA", "A0Z8":"hookG", # 发条地精
	"A136":"waveB", "A13T":"bladeI", "A11N":"crossR", "A11K":"shipT", # 舰队统帅
	"A12J":"linkN", "A12K":"arrowN", "A14I":"bootN", "A12P":"bowN", # 风行者
	"A1SO":"rocketF", "A1SQ":"rocketG", "A229":"gearG", "A1T5":"bombF", # 矮人直升机
	"A1TV":"boltR", "A1SW":"swapB", "A1SU":"auraV", "A1U6":"stormB", # 干扰者
	"A1YO":"iceI", "A1S7":"orbI", "A1YR":"starB", "A1YQ":"fistI", # 巨牙海民
	"A1RJ":"wingF", "A1YX":"orbF", "A1YY":"sunF", "A1RK":"starF", # 凤凰
	"A0FW":"dropP", "A0GP":"spikeE", "A0M3":"shieldE", "A0FV":"fistR", # 刚背兽
	"A27F":"handN", "A27G":"boltN", "A27V":"auraN", "A27H":"handV", # 大魔导师
	"A2H3":"linkF", "A2H0":"fistF", "A2HS":"shieldF", "A2JK":"flameF", # 灰烬之灵
	"A2JB":"arrowA", "A2J2":"healN", "A2EY":"bladeA", "A2CI":"crossA", # 军团指挥官
	"A2BE":"arrowB", "A2IT":"waveA", "A2HN":"silenceA", "A2BG":"starA", # 天怒法师
	"A2FK":"spinG", "A2E3":"hookE", "A2E4":"shieldN", "A2E5":"gearR", # 地精撕裂者
	"A2UU":"rockN", "A2TJ":"orbE", "A2QI":"handN", "A2TI":"boltT", # 大地之灵
	"A2QT":"orbA", "A2T5":"silenceE", "A2SG":"flameN", "A2TF":"maskA", # 神谕者
	"A0YM":"bladeV", "A0PL":"bootS", "A03P":"eyeS", "A03Q":"bladeR", # 幻影刺客
	"A1C0":"arrowT", "A0G2":"snakeN", "A0MP":"shieldI", "A1AT":"eyeP", # 蛇发女妖
	"A02H":"moonV", "A08E":"maskV", "A086":"wingS", "A03K":"moonS", # 暗夜魔王
	"AHtb":"flameN", "AUav":"dropR", "AOcr":"bladeN", "A01Y":"skullN", # 骷髅王
	"A10R":"biteF", "A1OP":"flameR", "A094":"bombF", "A0MU":"skullF", # 末日使者
	"A0X7":"spikeE", "A1H5":"flameV", "A2KO":"shieldV", "A09U":"bladeS", # 地穴刺客
	"A05C":"bootT", "A29K":"quakeB", "A0JJ":"hammerI", "A034":"eyeM", # 鱼人守卫
	"A0Q7":"bladeR", "A0ME":"gateS", "A04A":"shoutV", "A306":"waveR", # 痛苦女王
	"A030":"bowF", "A2UO":"arrowF", "A025":"bootS", "A04Q":"skullM", # 骷髅射手
	"A0LK":"bootV", "A0CZ":"swapV", "A081":"lockV", "A0J1":"spiralV", # 虚空假面
	"A09V":"dropP", "A1A3":"flameP", "A0MM":"shieldP", "A080":"snakeP", # 冥界亚龙
	"A1E7":"auraI", "A1DP":"linkB", "A1E6":"boltV", "A1AO":"eyeB", # 闪电幽魂
	"A2TT":"clawR", "A0SS":"biteR", "A194":"dropM", "A0SW":"maskP", # 噬魂鬼
	"A0MT":"starP", "A2TD":"ghostP", "A09D":"totemP", "A0CC":"linkP", # 湮灭法师
	"A046":"waveT", "A04E":"shieldT", "A226":"hookT", "A29I":"spikeT", # 潮汐猎人
	"A2OI":"maskV", "A0GK":"skullV", "A04Y":"moonV", "A02Q":"handV", # 祸乱之源
	"A05V":"waveP", "A01N":"auraP", "A060":"heartP", "A067":"bladeP", # 死灵法师
	"A06I":"hookR", "A06K":"dropP", "A06D":"fistP", "A0FL":"biteM", # 屠夫
	"A1P8":"bootB", "A30F":"auraB", "A0G5":"hammerB", "A0G4":"fistV", # 裂魂人
	"A1QW":"spiderM", "A0CA":"bootR", "A0CG":"clawT", "A0CT":"swapI", # 地穴编织者
	"A0EY":"flameV", "A0BR":"ghostR", "A0FU":"auraM", "A29J":"skullS", # 影魔
	"A06O":"spikeE", "A0H0":"smokeE", "A0FA":"dropP", "A06R":"quakeE", # 沙王
	"A0I6":"shoutR", "A0S1":"skullR", "A0C6":"spinM", "A0E2":"axeR", # 斧王
	"A311":"fistM", "A2X9":"bladeM", "A0I8":"dropM", "A0LH":"clawM", # 嗜血狂魔
	"A0I3":"arrowP", "A0MF":"shieldS", "A0MG":"bladeI", "A0NS":"swapP", # 地狱领主
	"A0HW":"bladeS", "A0FX":"smokeV", "A0NA":"shieldV", "A0H9":"ghostS", # 幽鬼
	"A0NM":"drinkV", "A0NE":"healN", "A0NO":"skullM", "A0NT":"totemV", # 巫医
	"A0OI":"orbT", "A0OJ":"lockT", "A0IF":"auraT", "A0OK":"sunV", # 黑曜毁灭者
	"A0J5":"linkM", "A0AS":"skullV", "A06P":"spiralM", "S008":"rockF", # 术士
	"A0NB":"webE", "A0N8":"gateA", "A0N7":"clawE", "A0MW":"mirrorE", # 地卜师
	"A2X6":"dropV", "A10L":"shieldM", "A0OR":"waveV", "A10Q":"webM", # 暗影牧师
	"A01I":"stormF", "A0RA":"gateS", "AIcd":"auraP", "A0R0":"gateS", # 深渊领主
	"A15S":"skullP", "A0R5":"heartP", "A15V":"graveP", "A15J":"fistP", # 不朽尸王
	"A0QE":"spiralS", "A0QG":"shieldV", "A0R7":"bootI", "A0QK":"mirrorV", # 黑暗贤者
	"A21W":"iceI", "A21X":"boltV", "A21V":"flameF", "A21Y":"starV", # 祈求者
	"A0I7":"lockV", "A180":"mirrorS", "A0B1":"auraS", "A1BX":"spiralS", # 谜团
	"A1EL":"dropE", "A19V":"flameF", "A19Z":"wingF", "A19O":"linkF", # 蝙蝠骑士
	"A1MG":"bootI", "A1HS":"spiralI", "A1HQ":"fistI", "A1MI":"iceB", # 远古冰魄
	"A1IM":"skullT", "A1J7":"bootT", "A1HR":"swapV", "A1IN":"smokeT", # 鱼人夜行者
	"A2KZ":"ghostS", "A0H4":"mirrorS", "A1RI":"dragonS", "A07Q":"swapR", # 灵魂守卫
	"A06W":"quakeV", "A20T":"bombV", "A06V":"stormI", "A21F":"starV", # 受折磨的灵魂
	"A1S8":"lockS", "A1SB":"ghostV", "A1S4":"dropV", "A2XI":"starS", # 暗影恶魔
	"A07F":"iceI", "A08R":"shieldI", "A053":"skullB", "A05T":"orbI", # 巫妖
	"A02M":"wingP", "A0P6":"silenceS", "A02C":"starP", "A073":"ghostT", # 死亡先知
	"A0X5":"spikeR", "A0MN":"maskP", "A02N":"linkV", "A095":"handR", # 恶魔巫师
	"A173":"waveP", "A0MY":"spikeP", "A0MS":"snakeP", "A013":"starP", # 剧毒术士
	"A02S":"waveA", "A037":"fistV", "A1RD":"bootR", "A29L":"spiralV", # 半人猛犸
	"A08X":"dropS", "A1NA":"ghostB", "A0VX":"shieldE", "A1NE":"wingV", # 死灵飞龙
	"A055":"arrowR", "A0RW":"gateR", "A03N":"bladeM", "A03O":"mirrorM", # 混沌骑士
	"A2NE":"wingI", "A2LA":"iceT", "A2LB":"heartI", "A0Z0":"skullI", # 寒冬飞龙
	"A2M1":"boltT", "A2LM":"auraB", "A2LL":"ghostI", "A2M0":"mirrorB", # 弧光守望者
	"A03D":"pawS", "A0ZF":"shoutS", "A03E":"clawE", "A093":"pawM", # 狼人
	"A0BH":"spiderM", "A2ZS":"webG", "A0BK":"biteP", "A0WQ":"dropM", # 育母蜘蛛
	"A0FH":"flameR", "A0F0":"flameV", "A0VZ":"iceB", "A0XL":"ghostI", "A0VP":"spikeI",
	"A0VK":"spiralV", "A0VM":"waveF", "A0VO":"ghostF", "A0VN":"rockF", "A0VQ":"boltV",
	"A0VG":"sunF", "A0VS":"orbV", "A10U":"gateA", "A10V":"sunA", "A1WF":"bombR",
	"A2YO":"gearF", "pack":"handG", "poof":"gateE", "A2J1":"rockV", "A24A":"auraI",
	"A24B":"orbI", "A0HA":"wingV", "A01V":"eyeN", "wake":"sunV", "A0KW":"swapT",
	"to_double":"mirrorB", "A1S9":"dropV", "A0RQ":"webM", "A0SA":"swapA", "A2JL":"flameR",
	"A2TH":"rockN", "A2S9":"rockT", "A2KQ":"flameF", "return":"swapE", "recall":"ghostT",
	"A0A7":"pawA", "A1EC":"shoutE", "A2MC":"gateA", "ACtb":"rockE", "Acyc":"spiralT",
	"A2U5":"spikeE", "A27X":"targetN", "release":"linkG",
	"A0GC":"swapT", "A0SX":"starM", "A121":"waveA", "A1MN":"arrowI", "A1NH":"drinkN",
	"A1Z3":"crossR", "A20N":"crossF", "A21M":"axeM", "A21N":"spinA", "A24E":"noteS",
	"A2E6":"gearF", "A2FX":"gearE", "A2MB":"waveT", "A2XK":"orbI", "fire":"orbF", "to_body":"swapB",
}
const COLORS := {
	"R":["8c1322","ff4436","ffd088"], "M":["700739","e83261","ffc0c5"],
	"F":["a62909","ff8123","fff5a4"], "A":["96510c","ffbf32","fffcd7"],
	"E":["663227","be753f","ffe5a5"], "G":["343746","a4acbb","fff7cf"],
	"N":["125435","67bd3f","efff8a"], "P":["3c5511","aadb1b","cdff91"],
	"T":["0b535d","18c497","c0fff4"], "I":["0d5592","58d7fc","eeffff"],
	"B":["1e2881","5287ed","b5fbff"], "V":["5a177e","b85eff","ffcdfb"],
	"S":["281847","7954b8","f8a6ff"],
}
static var icons := {}
var dark: Color
var glow: Color
var light: Color
var seed_id: int
var mark: String


static func icon(id:String) -> Texture2D:
	if not icons.has(id):
		icons[id] = ImageTexture.create_from_image(new().tile(id))
	return icons[id]


func tile(id:String) -> Image:
	var key: String = MOTIFS.get(id,"starT")
	var shades: Array = COLORS[key.right(1)]
	mark = key.left(-1)
	dark = Color(shades[0])
	glow = Color(shades[1])
	light = Color(shades[2])
	seed_id = absi(hash(id))
	pixels = Image.create_empty(SIZE,SIZE,false,Image.FORMAT_RGBA8)
	pixels.fill(INK.darkened(0.55))
	# Faceted inner light, rim and small motes behind the silhouette.
	var tilt := seed_id%4
	for y in range(1,39):
		for x in range(1,39):
			var dx := x-18-tilt
			var dy := y-20
			var band := (dx*dx+dy*dy)/88
			var noise := ((3*x+7*y+seed_id)%23)/20
			dot(x,y,dark.lerp(INK,clampf(0.09*(band+noise),0.0,0.89)))
	for i in 15:
		var x := 3+posmod(seed_id/(i+1)+11*i,34)
		var y := 3+posmod(seed_id/(18-i)+19*i,34)
		var c := glow if i%3==0 else dark.lightened(0.18)
		rect(x,y,1+i%2,1+i%2,c)
	lines()
	for x in range(1,39):
		dot(x,1,glow.darkened(0.37))
		dot(1,x,glow.darkened(0.52))
		dot(38,x,dark.darkened(0.47))
		dot(x,38,dark.darkened(0.47))
	return pixels


func slash(x:int,y:int,a:int,b:int,w:=4) -> void:
	stroke(x,y,a,b,w+2,INK)
	stroke(x,y,a,b,w,glow)
	stroke(x,y-1,a,b-1,maxi(1,w/2),light)


func arc(x:int,y:int,r:int,from:float,to:float,w:int,c:Color,ratio:=1.0) -> void:
	var steps := ceili(absf(to-from)*r*1.25)
	for i in steps+1:
		var a := from+(to-from)*float(i)/steps
		rect(roundi(x+cos(a)*r)-w/2,roundi(y+sin(a)*r*ratio)-w/2,w,w,c)


func ray(x:int,y:int,angle:float,len:int,w:int,c:Color) -> void:
	stroke(x,y,roundi(x+len*cos(angle)),roundi(y+len*sin(angle)),w,c)


func flash(x:int,y:int,width:int) -> void:
	stroke(x-width,y,x+width,y,2,light)
	stroke(x,y-width,x,y+width,2,light)
	rect(x-2,y-2,4,4,Color.WHITE)


func jewel(x:int,y:int,r:int) -> void:
	ball(x,y,r,r,glow)
	ball(x-1,y-1,maxi(1,r-3),maxi(1,r-3),light)
	dot(x-2,y-2,Color.WHITE)


func lines() -> void:
	match mark:
		"arrow","blade","bow":
			if mark=="bow":
				arc(10,30,22,-1.92,0.36,4,glow)
				arc(10,30,20,-1.92,0.36,1,light)
				stroke(4,10,10,30,1,light)
				stroke(10,30,29,36,1,light)
			else:
				for i in 3: stroke(3+i*6,24+i*6,20+i*6,7+i*6,2,dark.lightened(0.27))
			if mark=="blade":
				slash(7,33,15,25,4)
				slash(14,26,29,11,8)
				stroke(15,24,34,5,3,light)
				slash(8,20,20,32,3)
				jewel(14,26,3)
			else:
				slash(8,32,32,8,3)
				stroke(22,8,32,8,4,glow)
				stroke(32,8,32,18,4,glow)
				stroke(24,12,31,9,4,light)
				stroke(28,16,31,9,3,light)
				flash(32,8,4)
		"wave","smoke","shout":
			if mark=="shout":
				ball(9,19,6,11,glow)
				ball(12,21,5,6,INK)
				stroke(7,12,14,15,2,light)
				for i in 3:
					arc(11,20,9+i*6,-0.85,0.85,3,glow)
					arc(11,20,8+i*6,-0.68,0.25,1,light)
				return
			for i in 3:
				var y := 12+i*8
				if mark=="smoke": ball(14+6*i,y,7,6,glow)
				arc(12,y,8,-PI,0,4,glow,0.65)
				arc(28,y,8,0,PI,4,glow,0.65)
				arc(12,y-1,8,-PI,0,1,light,0.65)
				arc(28,y-1,8,0,PI,1,light,0.65)
		"bolt","storm":
			if mark=="storm":
				for i in 3: ball(10+i*10,10-i%2*3,7,5,glow)
				for i in [7,23]: stroke(i+5,14,i-1,28,2,light)
			slash(26,6,13,21,6)
			slash(13,21,26,18,4)
			slash(26,18,13,34,5)
			stroke(26,6,12,22,2,Color.WHITE)
			stroke(12,22,27,17,1,Color.WHITE)
			stroke(27,17,12,35,2,Color.WHITE)
			flash(12,34,4)
		"aura","gate","moon","sun","orb":
			if mark=="aura":
				for i in 3: arc(20,26-i*6,15-3*i,0,TAU,3,glow if not i else light,0.44)
				flash(20,10,6)
			elif mark=="gate":
				for i in 4: arc(20,20,15-i*3,0,TAU,2,glow if i%2 else light,0.77)
				ball(20,20,4,4,INK)
			else:
				for i in 12:
					var angle := i*TAU/12
					ray(20,20,angle,15+2*(i%2),2,glow if mark=="sun" else dark)
				jewel(20,20,11 if mark!="moon" else 14)
				if mark=="moon":
					ball(25,15,12,12,INK)
					flash(26,13,5)
				else: flash(15,15,4)
		"spiral","spin","gear","target":
			for i in 8:
				var a := i*TAU/8
				if mark=="gear": ray(20,20,a,15,5,glow)
				if mark=="spin": arc(20+roundi(cos(a)*9),20+roundi(sin(a)*9),7,a-2,a+0.48,3,light)
				if mark=="target" and i%2==0: ray(20,20,a,16,2,light)
			if mark=="spiral":
				for i in 110:
					var t := i*0.117
					rect(19+roundi(cos(t)*t),19+roundi(sin(t)*t),3,3,glow if i>40 else light)
			else:
				arc(20,20,11,0,TAU,4,glow)
				arc(20,20,12,PI,TAU,2,light)
				ball(20,20,6,6,INK)
				jewel(20,20,3)
		"star","ice","quake","spike":
			if mark=="spike":
				for i in 5:
					var x := 5+i*7
					var y := 6+absi(2-i)*6
					slash(x,30,x+4,y,5)
					stroke(x-1,30,x+4,y-3,1,light)
				return
			if mark=="quake":
				for i in 2: arc(20,26,11+i*5,0,TAU,2,glow,0.45)
				for i in [-1,0,1]: slash(20,27,20+i*13,6+8*absi(i),3)
				flash(20,24,7)
				return
			var branches := 6 if mark=="ice" else 8
			for i in branches:
				var a := i*TAU/branches
				ray(20,20,a,15,3,glow)
				ray(20,20,a,14,1,light)
				if mark=="ice":
					var p := Vector2(20,20)+Vector2.from_angle(a)*8
					for d in [-1,1]: ray(roundi(p.x),roundi(p.y),a+0.88*d,7,2,light)
			jewel(20,20,7)
			flash(20,20,6)
		"heart","drop","flame","leaf":
			if mark=="heart":
				for x in [13,27]: ball(x,15,9,9,glow)
				for i in 14: rect(7+i,19+i,27-2*i,1,glow)
				stroke(33,20,20,33,3,dark)
				flash(12,13,4)
			elif mark=="leaf":
				for i in 20: stroke(9,31,33-i,6+i/3,5,glow)
				ball(20,19,11,10,glow)
				stroke(23,17,32,6,5,glow)
				stroke(5,35,30,9,2,light)
				for i in [13,18,23]:
					stroke(i,39-i,i,32-i,1,light)
					stroke(i,39-i,i+7,39-i,1,light)
			else:
				ball(20,24,11,11,glow)
				for i in 18:
					var w := mini(9,(i+1)/2)
					rect(20-w,5+i,w*2+1,1,glow)
				if mark=="flame":
					for i in [10,29]:
						stroke(i,24,i-3,13,5,glow)
						stroke(i-3,13,i,9,2,glow)
					stroke(20,20,24,5,4,glow)
					ball(20,26,6,7,light)
					stroke(19,27,17,13,3,light)
					flash(19,26,4)
				else: arc(20,23,8,2.0,3.8,2,light)
		"swap","mirror":
			if mark=="swap":
				for i in [-1,1]:
					var y: int = 20+6*i
					slash(20+i*13,y,20-i*13,y,4)
					slash(20-i*13,y,20-i*5,y+i*7,3)
			else:
				for x in [10,20,30]:
					ball(x,23,6,9,glow if x==20 else dark)
					jewel(x,12 if x==20 else 15,5)
					stroke(x-3,14,x+3,14,2,INK)
				flash(20,6,4)
		"hand","fist","claw":
			if mark=="claw":
				for i in 3:
					slash(5+i*7,28+i*3,19+i*7,5+i*2,3)
					stroke(4+i*7,31+i*3,13+i*7,16+i*3,1,light)
				return
			ball(20,23,11,10,glow)
			rect(15,28,13,7,glow)
			stroke(9,25,6,17,5,light)
			for i in 4:
				var x := 11+6*i
				var y := (7 if mark=="hand" else 14)+absi(1-i)*2
				slash(x,20,x,y,4)
			if mark=="fist": slash(10,24,22,19,5)
			else: flash(20,23,5)
		"web","spider","paw":
			if mark=="paw":
				for i in 4: ball(8+i*8,9+4*absi(1-i)-2*int(i>1),3,4,glow)
				ball(20,24,10,8,glow)
				ball(14,27,5,5,glow)
				ball(26,27,5,5,glow)
				flash(17,21,3)
			elif mark=="web":
				for i in 8: ray(20,20,i*TAU/8,17,2,glow)
				for r in [5,10,14]: arc(20,20,r,0,TAU,1,light)
				flash(30,10,3)
			else:
				for side in [-1,1]:
					for i in 4:
						var x: int = 20+side*(8+mini(i,3-i)*4)
						var y := 7+i*7
						stroke(20,20,x,y,3,glow)
						stroke(x,y,x+3*side,y+6,2,light)
				ball(20,15,7,8,glow)
				ball(20,25,6,5,dark)
				for x in [17,22]: rect(x,24,3,3,light)
		"heal","cross","silence":
			if mark=="heal":
				arc(20,20,15,0,TAU,2,glow)
				slash(20,10,20,30,6)
				slash(10,20,30,20,6)
				rect(17,15,7,9,glow)
				flash(17,16,4)
			elif mark=="cross":
				for i in [-1,1]: slash(20+i*11,8,20-i*11,32,4)
			else:
				arc(20,20,13,0,TAU,4,glow)
				stroke(11,21,29,21,3,light)
				slash(9,32,31,8,4)
		"hammer","axe","hook","totem":
			if mark=="hook":
				for i in 4: arc(6+4*i,9+4*i,4,0,TAU,2,light)
				arc(23,22,10,-1.5,3,4,glow)
				slash(23,12,28,7,3)
				stroke(25,14,29,18,3,light)
				return
			if mark=="totem":
				rect(13,7,14,27,dark)
				for y in [8,15,27,33]: slash(11,y,29,y,3)
				for i in [-1,1]:
					slash(20+i*6,15,20+i*14,9,2)
					rect(19+i*4,19,3,4,light)
				return
			slash(7,33,30,10,4)
			if mark=="hammer":
				slash(15,7,32,24,10)
				stroke(12,11,21,3,2,light)
				stroke(27,26,35,18,2,light)
			else:
				for i in [-1,1]:
					var p := Vector2(22+i*8,18+i*8)
					arc(roundi(p.x),roundi(p.y),7,0,TAU,4,glow)
					arc(roundi(p.x),roundi(p.y),8,PI*0.75*i-1.4,PI*0.75*i+1.4,2,light)
		"skull","ghost","mask","bite","eye":
			if mark=="eye":
				ball(20,20,16,9,light)
				ball(20,20,9,9,glow)
				ball(20,20,4,7,INK)
				flash(17,16,3)
				return
			if mark=="bite":
				ball(20,20,15,13,glow)
				ball(20,20,14,8,INK)
				for x in [9,14,24,29]:
					for j in 6:
						rect(x-2+j/3,11+j,5-2*(j/3),1,light)
						rect(x-2+j/3,28-j,5-2*(j/3),1,light)
				return
			ball(20,17,13,12,light if mark=="skull" else glow)
			rect(12,21,17,10,glow)
			if mark=="ghost":
				for x in [10,16,22,28]: stroke(x,21,x-4,32+x%3,4,glow)
			elif mark=="mask":
				for i in [-1,1]: stroke(20+i*8,14,20+i*15,5,4,light)
			else:
				for x in [13,18,23]: rect(x,28,4,6,light)
				stroke(20,22,19,25,3,INK)
			for i in [-1,1]: stroke(20+i*8,15,20+i*4,18,4,INK)
		"wing","tree":
			if mark=="wing":
				for side in [-1,1]:
					for i in 4:
						var x: int = 20+side*(15-i*2)
						slash(20+side*3,20+i*3,x,7+i*6,3)
				jewel(20,24,5)
			else:
				slash(20,33,20,14,5)
				for i in 5:
					var x := 8+i*6
					var y := 10+absi(2-i)*5
					stroke(x,y,20,25,2,light)
					ball(x,y,6,6,glow)
				flash(16,9,3)
		"note","link":
			if mark=="link":
				for i in 3:
					var x := 10+i*10
					arc(x,40-x,8,0,TAU,4,glow)
					arc(x,40-x,7,PI,TAU,1,light)
				flash(20,20,3)
			else:
				slash(14,11,31,7,4)
				for x in [14,31]:
					var y := 28 if x==14 else 24
					stroke(x,y,x,y-16,3,light)
					ball(x-5,y,6,5,glow)
		"shield","lock","grave":
			if mark=="shield":
				for i in 25:
					var w := 13-maxi(0,i-12)
					rect(20-w,i+8,w*2,1,glow)
					rect(20,i+8,w,1,dark)
					dot(20-w,i+8,light)
				slash(20,6,7,10,2)
				slash(20,6,33,10,2)
				jewel(20,18,5)
			elif mark=="lock":
				arc(20,15,9,PI,TAU,4,light)
				rect(8,15,24,18,glow)
				ball(20,22,4,4,INK)
				rect(18,22,5,8,INK)
			else:
				ball(20,16,11,11,glow)
				rect(10,16,21,15,glow)
				rect(18,11,4,16,INK)
				rect(13,16,14,4,INK)
				slash(7,32,33,32,4)
		"boot","rocket":
			for i in 3: stroke(4,20+i*6,18+i*4,12+i*6,2,glow)
			if mark=="rocket":
				slash(14,26,29,11,8)
				stroke(29,11,34,6,5,light)
				stroke(17,19,8,18,4,glow)
				stroke(21,23,22,32,4,glow)
				flash(11,29,6)
			else:
				slash(25,9,18,25,10)
				slash(16,29,31,29,6)
				slash(19,6,32,12,4)
				stroke(18,23,25,26,4,glow)
		"bomb","rock","drink":
			if mark=="drink":
				rect(15,7,11,12,glow)
				ball(20,24,12,11,light)
				ball(20,26,9,7,glow)
				slash(14,8,26,8,3)
				flash(16,23,4)
			elif mark=="bomb":
				ball(18,23,13,12,glow)
				stroke(22,13,29,7,3,glow)
				flash(30,7,6)
				arc(18,24,9,3.25,4.55,2,light)
			else:
				for i in 3:
					var x := 10+i*10
					var y := 25-12*(i%2)
					ball(x,y,7,8,glow)
					stroke(x-5,y-3,x-1,y-6,2,light)
		"snake","dragon":
			arc(14,25,9,-1.55,2.8,5,glow)
			arc(24,24,8,2.8,5.2,5,glow)
			ball(24,13,9,7,glow)
			if mark=="dragon":
				stroke(20,13,7,6,4,glow)
				stroke(20,14,7,12,3,light)
				stroke(25,18,33,21,3,light)
			else: stroke(29,17,35,20,2,light)
			stroke(24,10,28,13,3,INK)
			dot(27,12,Color.WHITE)
		"ship":
			slash(19,6,19,29,3)
			for i in 14:
				rect(20,8+i,i,1,light)
				rect(18-i/2,8+i,i/2,1,glow)
			slash(7,26,34,26,4)
			slash(12,31,28,31,4)
		_: push_error("Unknown symbol: "+mark)
