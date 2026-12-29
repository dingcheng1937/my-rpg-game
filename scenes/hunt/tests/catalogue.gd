extends SceneTree
## The release script runs this in the same isolated project as the exported game.
const Items = preload("res://scenes/hunt/items.gd")


func _initialize() -> void:
	var rows := []
	for i in Items.CATEGORIES.size()+1: rows.append(PackedStringArray())
	var active := 0
	var recipes := 0
	var sales := 0
	for id in Items.IDS:
		var reference: bool = id in Items.REFERENCE
		var category := Items.CATEGORIES.size() if reference else Items.category(id)
		var price := "仅查阅" if reference else "首领宝箱"
		if Items.price(id)>0:
			price = str(Items.price(id))
			if id in Items.SECRET_STOCK: price += "（神秘商店）"
			elif Items.secret(id): price += "（含神秘材料）"
			sales += 1
		var casting := "—"
		if Items.active(id):
			active += 1
			var aim: String = {"self":"直接","enemy":"对敌","point":"点地"}[Items.target(id)]
			if Items.Effects.can_self_cast(id): aim = "单位或方向" if id==169 else "敌或己"
			casting = "%s，%d 蓝，%d 秒" % [aim,Items.cost(id),Items.cooldown(id)]
		var components := PackedStringArray()
		for child in Items.parts(id): components.append(Items.title(child))
		if not components.is_empty() and not reference: recipes += 1
		var formula := " ＋ ".join(components) if components.size() else "—"
		rows[category].append("| %s | %s | %s | %s | %s |" % [Items.title(id),price,formula,casting,Items.desc(id)])
	print("# 烬林 · 荒野追猎 v3 装备与配方\n")
	print("图鉴共 %d 项，其中 %d 项可购买，2 项来自首领宝箱，%d 项仅供查阅。可合成 %d 种成品，%d 项可主动使用，含消耗品和切换形态。\n" % [
		Items.IDS.size(),sales,Items.REFERENCE.size(),recipes,active])
	print("按 **C** 搜索物品。配方列给出直接材料，同名材料需要多份。价格为没有任何材料时的总价。主动栏列出施放方式、法力消耗和初始冷却时间。装备格按从左至右依次使用 **1、2、Z、X、V、N**。\n")
	print("标有“神秘商店”的物品只在东境遗迹出售。标有“含神秘材料”的配方，若已经集齐其中的神秘材料，可以在任意位置补购其余普通材料并合成。\n")
	print("本表从对局数据生成。近战与远程指持有者的攻击方式。不同英雄、充能和临时状态可能改变实际冷却或收益。单人模式的特殊规则见《试玩说明》。")
	for i in rows.size():
		if rows[i].is_empty(): continue
		var heading: String = Items.CATEGORIES[i] if i<Items.CATEGORIES.size() else "仅供查阅"
		print("\n## %s（%d）\n" % [heading,rows[i].size()])
		print("| 物品 | 金币或来源 | 合成材料 | 主动使用 | 属性与效果 |")
		print("| --- | --- | --- | --- | --- |")
		print("\n".join(rows[i]))
	quit()
