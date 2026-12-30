extends "res://scenes/hunt/loadout.gd"
## Only the 6.83d mode changes the four Lina rows. 34 learning groups,
## 36 equipable actions. Near is also the representative ID of Shadowraze.
const Art = preload("res://scenes/frontline/opening_art.gd")
const OPEN := Lane.OPENING
const SHADOW := Profiles.SHADOW
const FIRE := Profiles.FIRE
const RAZE := Book.RAZE
const SOUL := Book.SOUL
const AURA := Book.AURA
const NOVA := Book.NOVA
const MIDDLE := Book.MIDDLE
const FAR := Book.FAR
const RAZES := Book.RAZES
const MAGE_GROUPS := Book.MAGE_GROUPS
const SHADOW_GROUPS := Book.SHADOW_GROUPS

var preview_draft := false


func _init() -> void:
	super()
	group_count = NOVA+1


func roster() -> Array:
	return Profiles.HUNT


func _rows_for(definition: Dictionary) -> Array:
	var rows := _rows()
	for id in definition.get("variants",[]): rows[id] = Book.ALL[id]
	return rows


static func _rows() -> Array:
	var rows := Book.ALL.duplicate()
	var lina := Skills.opening_book(FIRE)
	for i in 4:
		rows[i] = lina[i]
		rows[i].icon = Art.skill_icon(FIRE,i)
	rows[Book.THUNDER].ultimate = true
	rows[Book.EMBERS].desc = "每次施法出手叠加攻速和移速，持续 10 秒，最多 3 层。未命中也能叠加。"
	var shadow := Skills.opening_book(SHADOW)
	for i in 4: shadow[i].icon = Art.skill_icon(SHADOW,i)
	shadow[3].ultimate = true
	shadow[3].desc = "蓄力 1.67 秒，释放魂线并削弱周围敌人。装备支配死灵可收魂，空魂时只有削弱。"
	shadow[0].group_name = "影压 · 三段"
	shadow[0].learning = "沿朝向在 200、450、700 距离引爆。学一次解锁三段，共享等级，分开装配和冷却。"
	rows.append(shadow[0])
	rows.append(_passive("支配死灵",_emblem(SOUL),Skills.CHARGE_LIMIT,
		"每魂加 2 攻。击杀普通敌人收 1 魂，英雄收 12 魂。魂飞回后生效，卸下清空。"))
	rows.append(_passive("魔王降临",_emblem(AURA),Skills.AURA_REDUCTION,
		"降低 900 范围内敌人的护甲。离开后英雄保留 2 秒，其他敌人保留 4 秒。"))
	rows.append(shadow[3])
	rows.append(shadow[1])
	rows.append(shadow[2])
	for i in 3:
		shadow[i].desc = "沿当前朝向在 %d 距离爆发。三段共享等级，各自冷却 10 秒。按住空格预览。" % roundi(Skills.RANGES[i]/Skills.SCALE)
	return rows


# Pixel glyphs for the two passive slots. The active strikes use the
# first-wave atlas. The book's existing armor-break icon stays unique.
static var _icons := {}
static func _emblem(id: int) -> Texture2D:
	if _icons.has(id): return _icons[id]
	var soul := id==SOUL
	var glyph := [
		"          +     ", "       +  +*    ", "     +   +*+    ", "    ++  +**+ +  ",
		"   +*+ +*##*+*+ ", "   +**+*###**+  ", "  +***######*+  ", "  +**########*+ ",
		"  +*##@@##@@#*+ ", "  +*##@@##@@#*+ ", "   +*###++##*+  ", "    +*######+   ",
		"     +*#*#*+    ", "      +***+     ", "     +**+       ", "     ++         "
	] if soul else [
		"      ++++      ", "    +**##**+    ", "   +*+ ## +*+   ", "  +*  +**+  *+  ",
		" +*  +*##*+  *+ ", " +  +*####*+  + ", "   +##*##*##+   ", " ++*#@@##@@#*++ ",
		" *#*#@@##@@#*#* ", "  +*########*+  ", " +  +*#++#*+  + ", " +*  +#**#+  *+ ",
		"  +*  ****  *+  ", "   +*+ ## +*+   ", "    +**##**+    ", "      ++++      "
	]
	var colors := [Color("661536"),Color("d83250"),Color("ff9553"),Color("2c1224")] if soul else \
		[Color("4f2471"),Color("a351c6"),Color("ffc5f5"),Color("290f32")]
	var img := Image.create_empty(18,18,false,Image.FORMAT_RGBA8)
	img.fill(Color("260f24" if soul else "211331"))
	for y in 16:
		for x in 16:
			var tint := "+*#@".find(glyph[y][x])
			if tint>=0: img.set_pixel(x+1,y+1,colors[tint])
	_icons[id] = ImageTexture.create_from_image(img)
	return _icons[id]


static func _passive(title: String, icon: Texture2D, values: Array, desc: String) -> Dictionary:
	return {"name":title,"icon":icon,"target":"passive","reach":0.0,"radius":0.0,
		"power":values,"windup":0.0,"cost":[0,0,0,0],"cd":[0.0,0.0,0.0,0.0],"desc":desc}


static func origin(id: int) -> String:
	if id in MAGE_GROUPS: return "火女"
	if id >= RAZE: return "影魔"
	return "烬林"


static func classic(id: int) -> bool:
	return id in MAGE_GROUPS or id >= RAZE


static func portrait_for(definition: Dictionary) -> Texture2D:
	return Art.sprite(definition.sprite) if definition.has("sprite") else definition.portrait


func portrait_override() -> Texture2D:
	return portrait_for(profile)


func _first_offer(unlearned: Array[int], upgrades: Array[int], stored: Array[int]) -> void:
	# Reserve a foreign skill on level 2. Other levels still guarantee both
	# categories if a new move and a worn upgrade are available.
	var candidates: Array[int] = []
	var second := pending_levels[0] == 2
	var foreign: Array = profile.offer
	for actions in [unlearned,upgrades]:
		for id: int in actions:
			if classic(id) and (not second or id in foreign): candidates.append(id)
	if candidates.is_empty() and not second:
		for id: int in stored:
			if classic(id): candidates.append(id)
	if candidates.is_empty(): return
	var pick := candidates[_choice_rng.randi_range(0,candidates.size()-1)]
	if second and preview_draft:
		pick = profile.trial
	choices.append(pick)
	unlearned.erase(pick)
	upgrades.erase(pick)
	stored.erase(pick)


func _reroll_pool(index := -1) -> Array[int]:
	var available := super(index)
	if index<0 or pending_levels.is_empty() or not classic(choices[index]): return available
	var second := pending_levels[0] == 2
	var foreign: Array = profile.offer
	if not second:
		for i in choices.size():
			if i!=index and classic(choices[i]): return available
	# Redrawing the guaranteed card should preserve the same opportunity
	# when there is another unlearned candidate of the required origin.
	var alternatives: Array[int] = []
	for id: int in available:
		if (id in foreign if second else classic(id)): alternatives.append(id)
	return available if alternatives.is_empty() else alternatives
