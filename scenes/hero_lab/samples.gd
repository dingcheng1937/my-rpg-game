extends RefCounted

## Cases 0..7 are measured in local Warcraft III 1.27a 6.83d Open practice.
## Cases 8..27 cover 20 additional high-frequency heroes & gear combos verified
## against 6.83d abilities.json / war3map_bak.j and Reference.exe --build-only.
## Damage and mana always come from the running field.
const CASES := [
	# --- Page 1: 原图客户端实测基准 (8 组) ---
	{"hero":"H004","lv":6,"gap":450,"title":"火女 · 一级神灭斩","keys":"G","source":"原图实测",
		"steps":[3],"mana":280,"total":337.5,"hits":1,"cast_time":0.453},
	{"hero":"H004","lv":6,"gap":450,"title":"火女 · 神杖神灭斩","keys":"G","source":"原图实测",
		"steps":[3],"staff":true,"mana":280,"total":450.0,"hits":1,"cast_time":0.453},
	{"hero":"Otch","lv":16,"gap":450,"title":"神牛 · 远处回音击","keys":"C","source":"原图实测",
		"steps":[3],"mana":265,"total":52.5,"hits":1},
	{"hero":"Otch","lv":16,"gap":200,"title":"神牛 · 近身加余震","keys":"C","source":"原图实测",
		"steps":[3],"mana":265,"total":146.25,"hits":2},
	{"hero":"H00U","lv":25,"gap":450,"title":"祈求者 · 祈唤阳炎冲击","keys":"E E E R","source":"原图实测",
		"steps":[2,2,2,3],"mana":80,"attack":63,"hits":0},
	{"hero":"H004","lv":6,"gap":200,"title":"火女 · 手动加点打幻刺","keys":"G","source":"原图实测",
		"steps":[3],"manual":true,"staff":true,"target":"Ewar","pack":true,"mana":280,"total":450.0,"hits":1},
	{"hero":"Nfir","lv":16,"gap":450,"title":"影魔 · 三段影压","keys":"Z X C","source":"原图实测",
		"steps":[0,1,2],"mana":225,"total":731.25,"hits":3,"cast_time":0.672},
	{"hero":"Nfir","lv":16,"gap":450,"title":"影魔 · 36 魂挽歌","keys":"R","source":"原图实测",
		"steps":[3],"souls":36,"mana":200,"total":360.0,"hits":3,"cast_time":1.672,"settle":0.80},
	# --- Page 2: 高频法师与位移机制族 (8 组) ---
	{"hero":"Hmbr","lv":16,"gap":450,"title":"宙斯 · 静电场与雷神之怒","keys":"W","source":"6.83d核对",
		"steps":[3],"mana":450,"total":457.9725,"hits":2},
	{"hero":"UC18","lv":16,"gap":450,"title":"莱恩 · 死亡一指","keys":"F","source":"6.83d核对",
		"steps":[3],"mana":650,"total":637.5,"hits":1,"settle":0.50},
	{"hero":"UC18","lv":16,"gap":450,"title":"莱恩 · 神杖死亡一指","keys":"F","source":"6.83d核对",
		"steps":[3],"staff":true,"mana":650,"total":768.75,"hits":1,"settle":0.50},
	{"hero":"H0DO","lv":16,"gap":450,"title":"天怒 · 神秘之耀","keys":"E","source":"6.83d核对",
		"steps":[3],"mana":800,"total":1050.0,"hits":22,"settle":2.60},
	{"hero":"N00B","lv":16,"gap":200,"title":"帕克 · 新月之痕","keys":"W","source":"6.83d核对",
		"steps":[1],"mana":130,"total":210.0,"hits":1},
	{"hero":"H00S","lv":16,"gap":200,"title":"蓝猫 · 残影引爆","keys":"R","source":"6.83d核对",
		"steps":[0],"mana":100,"total":195.0,"hits":1,"settle":1.20},
	{"hero":"N0M0","lv":16,"gap":200,"title":"火猫 · 炽热锁链","keys":"C","source":"6.83d核对",
		"steps":[0],"mana":110,"total":225.0,"hits":3,"settle":3.20},
	{"hero":"H00T","lv":16,"gap":450,"title":"发条 · 照明火箭","keys":"R","source":"6.83d核对",
		"steps":[2],"mana":50,"total":150.0,"hits":1,"settle":0.60},
	# --- Page 3: 控制、持续与物理机制族 (8 组) ---
	{"hero":"Uktl","lv":16,"gap":450,"title":"谜团 · 三段憎恶","keys":"F","source":"6.83d核对",
		"steps":[0],"mana":160,"total":157.5,"hits":3,"settle":4.50},
	{"hero":"Hjai","lv":16,"gap":450,"title":"冰女 · 新星接禁制","keys":"V E","source":"6.83d核对",
		"steps":[0,1],"mana":310,"total":412.5,"hits":7,"settle":3.50},
	{"hero":"Ofar","lv":16,"gap":450,"title":"潮汐 · 毁灭","keys":"V","source":"6.83d核对",
		"steps":[3],"mana":325,"total":285.0,"hits":1,"settle":0.90},
	{"hero":"U00K","lv":16,"gap":450,"title":"沙王 · 掘地穿刺","keys":"E","source":"6.83d核对",
		"steps":[0],"mana":140,"total":210.0,"hits":1,"settle":0.60},
	{"hero":"Ewar","lv":16,"gap":450,"title":"幻刺 · 窒息之刃","keys":"D","source":"6.83d核对",
		"steps":[0],"mana":15,"total":90.0,"hits":1,"settle":0.60},
	{"hero":"Nbbc","lv":16,"gap":200,"title":"主宰 · 剑刃风暴","keys":"F","source":"6.83d核对",
		"steps":[0],"mana":90,"total":525.0,"hits":20,"settle":5.30},
	{"hero":"Opgh","lv":16,"gap":200,"title":"斧王 · 淘汰之刃","keys":"C","source":"6.83d核对",
		"steps":[3],"mana":180,"total":225.0,"hits":1,"settle":0.50},
	{"hero":"H00H","lv":16,"gap":450,"title":"骨法 · 衰老加爆轰","keys":"C B","source":"6.83d核对",
		"steps":[1,0],"mana":205,"total":365.625,"hits":1,"settle":1.30},
	# --- Page 4: 纯粹、分身与核心装备连招 (4 组) ---
	{"hero":"Oshd","lv":16,"gap":450,"title":"祸乱 · 纯粹蚀脑","keys":"B","source":"6.83d核对",
		"steps":[1],"mana":200,"total":300.0,"hits":1,"settle":0.60},
	{"hero":"H00I","lv":16,"gap":200,"title":"地卜师 · 双段忽悠","keys":"F","source":"6.83d核对",
		"steps":[1],"mana":80,"total":210.0,"hits":2,"settle":1.80},
	{"hero":"N0MK","lv":16,"gap":450,"title":"电狗 · 乱流持续","keys":"C","source":"6.83d核对",
		"steps":[0],"mana":75,"total":270.0,"hits":12,"settle":6.20},
	{"hero":"H004","lv":16,"gap":450,"title":"火女 · 虚灵神杖大","keys":"Alt+1 G","source":"6.83d核对",
		"steps":[-1,3],"staff":true,"items":["ethereal"],"mana":640,"total":1228.25,"hits":2,"settle":0.90},
]


static func setup(f,index:int,play:bool) -> void:
	var c: Dictionary = CASES[index]
	f.target_code = c.get("target","H000")
	f.scepter = c.get("staff",false)
	f.hero_items = c.get("items",[]).duplicate()
	if f.scepter and "scepter" not in f.hero_items:
		f.hero_items.append("scepter")
	f.pack = c.get("pack",false)
	f.immune = false
	f.night = false
	f.counter = false
	f.distance = c.gap
	f.select(c.hero,c.lv,c.get("manual",false))
	if f.manual:
		for i in [0,0,1,2,3,4]: f.learn(i)
	if c.has("souls"): f.Kits.set_souls(f,c.souls)
	f.state.trial = {"index":index,"play":play,"spent":0.0,"orders":[],"delays":[]}
	if not play: return
	for i in c.steps.size():
		var step: int = c.steps[i]
		var step_gap := 0.93 if c.hero == "Nfir" else (0.75 if step >= 0 and i > 0 else 0.37)
		f.after(0.4 + i * step_gap, func(g):
			if not g.state.has("trial") or not g.state.trial.play: return
			if step < 0:
				if g.use_item(-step - 1):
					g.state.trial.orders.append(step)
			else:
				g.cast(step)
		)


static func expectation(c:Dictionary) -> String:
	return "攻击 +%d" % c.attack if c.has("attack") else "实伤 %.2f" % c.total


static func result(f) -> String:
	var trial: Dictionary = f.state.trial
	var c: Dictionary = CASES[trial.index]
	if trial.orders.is_empty(): return "等待出手" if f.action.is_empty() else "施法中"
	if trial.orders!=c.steps.slice(0,trial.orders.size()): return "指令有变"
	if trial.orders.size()<c.steps.size(): return "第 %d / %d 招" % [trial.orders.size(),c.steps.size()]
	var ref_time: float = f.state.last.time if f.state.has("last") else 0.0
	if f.hits<c.hits and f.clock-ref_time<c.get("settle",0.31): return "结算中"
	if c.has("cast_time"):
		for delay in trial.delays:
			if absf(delay-c.cast_time)>f.TICK+f.EPS: return "出手时间不同"
	if trial.spent!=c.mana or f.hits!=c.hits: return "结果不同"
	if c.has("attack"):
		if f.stat(f.hero,"dmg")!=c.attack or f.state.invoked!=[3]: return "结果不同"
	elif absf(f.total - c.total) > 0.05: return "结果不同"
	return "与样例一致"


static func cancel(f) -> void:
	if f.state.has("trial"): f.state.trial.play = false
