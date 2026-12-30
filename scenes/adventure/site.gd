@tool
extends Marker2D
## 依次为营地、出生点、最终首领、神秘商店、遗迹、树丛和山石。
@export_enum("camp", "spawn", "boss", "shop", "ruin", "tree", "rock") var kind := "camp"
## 编辑器内的地名。首领点的地名也用作首领名称。
@export var title := ""
## 填写相连地点的节点名，每条道路只需在一端设置。拖动地点时道路跟着移动。
@export var roads: PackedStringArray = []
@export_group("Camp and boss")
@export_range(1, 25) var level := 1
## 首位是队长。G 盾卫、S 狙击手、C 咒术师、H 治疗者、B 最终首领。首领点必须以 B 开头。
@export var lineup := "GGG"
@export_group("Ruin or obstacle")
## 遗迹进入半径或障碍物碰撞半径，单位为像素。
@export_range(24.0, 180.0) var radius := 56.0

const COLORS := {
	"spawn":Color("80ffce"), "camp":Color("ffae78"), "boss":Color("ff585d"),
	"shop":Color("ffda5f"), "ruin":Color("c597ff"), "tree":Color("408865"), "rock":Color("8b9ca7"),
}


func _ready() -> void:
	set_process(Engine.is_editor_hint())


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if not Engine.is_editor_hint(): return
	var tint: Color = COLORS.get(kind,Color.WHITE)
	var r := radius if kind in ["rock","tree","ruin"] else (90.0 if kind in ["camp","boss"] else 42.0)
	draw_circle(Vector2.ZERO,r,Color(tint,0.28))
	draw_circle(Vector2.ZERO,r,tint,false,3)
	if kind in ["tree","rock"]: return
	var caption := title if title else str(name)
	if kind in ["camp","boss"]: caption += "  Lv.%d" % level
	draw_string(ThemeDB.fallback_font,Vector2(-155,-r-12),caption,HORIZONTAL_ALIGNMENT_CENTER,310,24,tint)
