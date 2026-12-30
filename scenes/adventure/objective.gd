extends Node
## 拖到地图根节点下，选择目标地点。每条规则在本局内只计一次。
## 本图内唯一的任务编号，复制后请修改。
@export var objective_id := ""
## 任务栏短标题，建议六个汉字以内。
@export var title := ""
## 依次为击败队长、清空营地、发现商店、进入遗迹。
@export_enum("captain_defeated", "camp_cleared", "shop_discovered", "area_entered") var event := "camp_cleared"
## 选择对应的地点节点。前两种事件都指向 camp。
@export_node_path("Marker2D") var target: NodePath
@export_group("Actions")
## 金币、回复和额外宝箱可以同时生效。数值为零时跳过该项。
@export_range(0, 10000) var gold := 150
## 按生命与法力上限的百分比恢复。
@export_range(0, 100) var restore_percent := 0
## 在目标地点留下一个额外宝箱。
@export var bonus_chest := false
