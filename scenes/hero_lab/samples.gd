extends RefCounted

## The comparison values are fixtures. Damage and mana always come from the
## running field. Cast times come from the original channel and effect events.
const CASES := [
	{"hero":"H004","lv":6,"gap":450,"title":"火女 · 一级神灭斩","keys":"G",
		"steps":[3],"mana":280,"total":337.5,"hits":1,"cast_time":0.453},
	{"hero":"H004","lv":6,"gap":450,"title":"火女 · 神杖神灭斩","keys":"G",
		"steps":[3],"staff":true,"mana":280,"total":450.0,"hits":1,"cast_time":0.453},
	{"hero":"Otch","lv":16,"gap":450,"title":"神牛 · 远处回音击","keys":"C",
		"steps":[3],"mana":265,"total":52.5,"hits":1},
	{"hero":"Otch","lv":16,"gap":200,"title":"神牛 · 近身加余震","keys":"C",
		"steps":[3],"mana":265,"total":146.25,"hits":2},
	{"hero":"H00U","lv":25,"gap":450,"title":"祈求者 · 祈唤阳炎冲击","keys":"E E E R",
		"steps":[2,2,2,3],"mana":80,"attack":63,"hits":0},
	{"hero":"H004","lv":6,"gap":200,"title":"火女 · 手动加点打幻刺","keys":"G",
		"steps":[3],"manual":true,"staff":true,"target":"Ewar","pack":true,"mana":280,"total":450.0,"hits":1},
	{"hero":"Nfir","lv":16,"gap":450,"title":"影魔 · 三段影压","keys":"Z X C",
		"steps":[0,1,2],"mana":225,"total":731.25,"hits":3,"cast_time":0.672},
	{"hero":"Nfir","lv":16,"gap":450,"title":"影魔 · 36 魂挽歌","keys":"R",
		"steps":[3],"souls":36,"mana":200,"total":360.0,"hits":3,"cast_time":1.672,"settle":0.80},
]


static func setup(f,index:int,play:bool) -> void:
	var c: Dictionary = CASES[index]
	f.target_code = c.get("target","H000")
	f.scepter = c.get("staff",false)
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
		var slot: int = c.steps[i]
		f.after(0.4+i*(0.93 if c.hero=="Nfir" else 0.37),func(g):
			if g.state.has("trial") and g.state.trial.play: g.cast(slot)
		)


static func expectation(c:Dictionary) -> String:
	return "攻击 +%d" % c.attack if c.has("attack") else "实伤 %.2f" % c.total


static func result(f) -> String:
	var trial: Dictionary = f.state.trial
	var c: Dictionary = CASES[trial.index]
	if trial.orders.is_empty(): return "等待出手" if f.action.is_empty() else "施法中"
	if trial.orders!=c.steps.slice(0,trial.orders.size()): return "指令有变"
	if trial.orders.size()<c.steps.size(): return "第 %d / %d 招" % [trial.orders.size(),c.steps.size()]
	if f.hits<c.hits and f.clock-f.state.last.time<c.get("settle",0.31): return "结算中"
	if c.has("cast_time"):
		for delay in trial.delays:
			if absf(delay-c.cast_time)>f.TICK+f.EPS: return "出手时间不同"
	if trial.spent!=c.mana or f.hits!=c.hits: return "结果不同"
	if c.has("attack"):
		if f.stat(f.hero,"dmg")!=c.attack or f.state.invoked!=[3]: return "结果不同"
	elif not is_equal_approx(f.total,c.total): return "结果不同"
	return "与样例一致"


static func cancel(f) -> void:
	if f.state.has("trial"): f.state.trial.play = false
