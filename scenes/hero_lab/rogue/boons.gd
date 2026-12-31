extends RefCounted

## Lightweight run blessings for Roguelike Trial.
## Blessings improve run survivability and economy without distorting 6.83d spell formulas.
const POOL := {
	"aegis": {
		"name": "不朽之守护", "desc": "阵亡时原地半血半蓝复活一次，震退周围敌人（消耗 1 次）。",
		"unique": true, "color": "ffd671",
	},
	"fountain": {
		"name": "泉水祝福", "desc": "每关结束后生命与魔法回满（常规仅恢复 55%）。",
		"unique": true, "color": "72e5aa",
	},
	"bounty": {
		"name": "赏金符文", "desc": "后续击杀与过关金币收益提高 35%。",
		"unique": true, "color": "ffd671",
	},
	"wisdom": {
		"name": "知识之书", "desc": "立即获得 600 点经验值，加速解锁高阶技能。",
		"unique": false, "color": "73dbff",
	},
	"midas": {
		"name": "炼金之手", "desc": "立即获得 750 金币，用于商店合成大件。",
		"unique": false, "color": "ffd671",
	},
	"vitality": {
		"name": "活力护符", "desc": "本局永久提升 250 点生命上限并恢复等量生命。",
		"unique": false, "color": "72e5aa",
	},
	"clarity": {
		"name": "澄明法印", "desc": "本局永久提升 220 点魔法上限并 +3.0/秒回蓝。",
		"unique": false, "color": "73dbff",
	},
	"alacrity": {
		"name": "疾风纹章", "desc": "本局永久提升 25 攻击速度与 25 移动速度。",
		"unique": false, "color": "e8b870",
	},
	"iron_skin": {
		"name": "铁壁护符", "desc": "本局永久提升 5 点护甲。",
		"unique": false, "color": "c7a0ff",
	},
	"focus": {
		"name": "专注之印", "desc": "本局永久提升 22 点基础攻击力。",
		"unique": false, "color": "ff9279",
	},
}

const ORDER := ["aegis", "fountain", "bounty", "wisdom", "midas", "vitality", "clarity", "alacrity", "iron_skin", "focus"]


static func pick_choices(owned: Array, rng: RandomNumberGenerator, count := 3) -> Array:
	var candidates := []
	for id in ORDER:
		if POOL[id].unique and id in owned: continue
		candidates.append(id)
	var out := []
	while out.size() < count and not candidates.is_empty():
		var idx := rng.randi() % candidates.size()
		out.append(candidates[idx])
		candidates.remove_at(idx)
	return out
