extends RefCounted

## One selection drives the local training field and the optional map comparison.
const HEROES := preload("res://scenes/hero_lab/roster_data.gd").HEROES
const FAVORITES := ["Nfir", "H004", "Nbbc", "H00U", "Opgh", "U00F", "Edem", "Hjai", "H00I", "Ewar"]
const ALIASES := {
	"Hvwd":"vs venge", "Hmbr":"宙斯 zeus", "Emoo":"小鹿 ench", "O00P":"水人 morph",
	"Hjai":"冰女 cm", "H001":"斯温 流浪 sv", "HC49":"小娜迦 naga", "Otch":"老牛 牛头 es",
	"HC92":"隐刺 力丸 riki sa", "N01O":"小熊 ld", "H004":"火女 莉娜 丽娜 lina 秀逗魔导师",
	"Nbbc":"剑圣 jugger jug jugg bm", "N01A":"沉默 sil", "Hamg":"大树 tp", "O015":"大牛 et",
	"Hblm":"光法 kotl", "Huth":"拍拍熊 ursa", "Hmkg":"蓝胖 ogre om", "Ntin":"修补匠 tk",
	"Emns":"fur np", "Ogrh":"猴子 长矛手 pl", "Ucrl":"小小 tiny", "H00K":"炸弹人 tech",
	"H00A":"陈 chen", "E005":"月骑 luna", "Usyl":"火枪 矮人火枪手 sn", "N016":"巨魔 tw",
	"Orkn":"小歪 小Y ss", "O01F":"小精灵 艾欧 io wisp", "Npbm":"熊猫 酒仙 brew",
	"H000":"人马 cw", "Naka":"赏金 bh", "Hlgr":"龙骑 dk", "Edem":"敌法 am",
	"Nbrn":"小黑 黑弓 dr", "Harf":"全能 ok", "H00D":"bm", "E00P":"双头 thd",
	"N01I":"炼金 ga alch", "N01V":"白虎 米拉娜 pom", "H00S":"蓝猫 storm ss",
	"H00Q":"哈斯卡 huskar", "E01Y":"圣堂 ta", "N00B":"帕克 puck", "H00T":"发条 clock",
	"H06S":"船长 昆卡 kunkka", "N0EG":"风行 wr", "E02N":"飞机 gyro", "E02J":"萨尔",
	"E02I":"海民 tusk", "E02F":"凤凰 icarus", "H008":"钢背兽 刚背 bb", "E02X":"拉比克 rubick",
	"N0M0":"火猫 ember", "E02K":"军团 lc", "H0DO":"天怒 sky", "E032":"伐木机 伐木工 timber",
	"N0MU":"土猫", "N0MD":"神谕 oracle", "Ewar":"幻刺 pa", "H00V":"美杜莎 大娜迦 medusa",
	"Udre":"夜魔 ns", "NC00":"骷髅王 sk 骷髅大帝", "UC42":"末日 doom", "U000":"小强 nyx na",
	"UC91":"大鱼人 大鱼 sg", "UC01":"女王 qop", "E004":"小骷髅 骨弓 clinkz",
	"EC45":"虚空 fv", "EC77":"毒龙 vip", "E002":"电魂 剃刀 razor", "U00C":"小狗 naix",
	"H00H":"骨法 pugna", "Ofar":"潮汐 th", "Oshd":"祸乱 bane", "U00E":"死灵法 瘟疫法师 nec",
	"U00F":"胖子 pudge", "O00J":"白牛 sb", "Ubal":"蚂蚁 weaver", "Nfir":"sf 影魔 毁灭阴影",
	"U00K":"沙王 sk", "Opgh":"斧王 axe", "Hvsh":"血魔 bs", "Udea":"亚巴顿 loa",
	"E01B":"幽鬼 spe spec", "E01A":"巫医 wd", "U00P":"黑鸟 od", "E01C":"术士 wl",
	"H00I":"米波 狗头 地卜 meepo", "N01W":"戴泽 暗牧 sp", "N00R":"大屁股 孽主 pit",
	"H00R":"尸王 ud", "H00N":"黑贤 ds", "H00U":"卡尔 召唤师 inv invoker kael",
	"Uktl":"谜团 enigma", "O016":"蝙蝠 bat", "N0HP":"冰魂 aa", "H071":"小鱼人 小鱼 slark",
	"Eevi":"魂守 恐怖利刃 tb", "Ekee":"老鹿 ts", "E02H":"毒狗 sd", "Ulic":"巫妖 lich",
	"UC76":"死亡先知 dp", "UC18":"莱恩 lion", "EC57":"剧毒 venom", "UC11":"猛犸 mag",
	"UC60":"死灵龙 维萨吉 vis", "U00A":"混沌 ck", "N0M7":"冰龙 ww", "N0MK":"天穹守望者 电狗 aw",
	"U008":"狼人 lycan", "U006":"蜘蛛 brood bm",
}


static func search(query := "", team := "", attribute := "") -> Array:
	var result := []
	var secondary := []
	var term := query.strip_edges().to_lower()
	for id in HEROES:
		var h: Dictionary = HEROES[id]
		if team != "" and team != h.team: continue
		if attribute != "" and attribute != h.attribute: continue
		if term.is_empty():
			result.append(id)
			continue
		var words := PackedStringArray([id, h.name, h.title])
		words.append_array(PackedStringArray(h.aliases))
		words.append_array(ALIASES[id].split(" "))
		for s in h.skills:
			words.append(s.name)
			words.append(s.id)
			if s.command != s.id: words.append(s.command)
		var line := "\n" + "\n".join(words).to_lower() + "\n"
		if ("\n" + term + "\n") in line:
			result.append(id)
		elif term in line:
			secondary.append(id)
	if term.is_empty() and team == "" and attribute == "":
		for id in FAVORITES:
			result.erase(id)
		return FAVORITES + result
	return result + secondary


static func ranks(id: String, level: int, manual := false) -> Array:
	var points := [0, 0, 0, 0]
	if not manual:
		var steps: Array = HEROES[id].steps
		for n in mini(level, steps.size()):
			if steps[n] >= 0: points[steps[n]] += 1
	return points


static func need(skill: Dictionary, rank: int) -> int:
	return skill.min_level + rank * skill.step if rank < skill.mp.size() else 0


static func stats(id: String, level: int, points: Array, scepter := false, bonus := 0) -> Dictionary:
	var entry: Dictionary = HEROES[id]
	var base: Dictionary = entry.stats
	var extra := bonus * 2 + (10 if scepter else 0)
	var attributes := {}
	for i in 3:
		var pair: Array = [["ustr", "ustp"], ["uagi", "uagp"], ["uint", "uinp"]][i]
		var value := floori(base[pair[0]] + (level - 1) * base[pair[1]] + 0.00001) + extra
		if id == "H00U": value += 2 * points[i]
		attributes[["力量", "敏捷", "智力"][i]] = value
	var damage: int = base.ua1b + attributes[entry.attribute]
	return {
		"str":attributes["力量"], "agi":attributes["敏捷"], "int":attributes["智力"],
		"hp":base.uhpm + 19 * attributes["力量"] + (200 if scepter else 0),
		"mp":base.umpm + 13 * attributes["智力"] + (150 if scepter else 0),
		"hp_regen":base.uhpr + 0.03 * attributes["力量"], "mp_regen":base.umpr + 0.04 * attributes["智力"],
		"armor":base.udef - 1 + 0.14 * attributes["敏捷"], "speed":base.umvs, "reach":base.ua1r,
		"low":damage + base.ua1d, "high":damage + base.ua1s * base.ua1d,
		"bat":base.ua1c, "hit":base.udp1, "cast":base.ucpt, "attack_back":base.ubs1, "cast_back":base.ucbs,
	}
