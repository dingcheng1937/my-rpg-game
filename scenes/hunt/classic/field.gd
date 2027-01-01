extends "res://scenes/hunt/field.gd"
const Art = preload("res://scenes/hunt/classic/battle_art.gd")
const ROUGE := Art.ROUGE
var art := Art.new()


func _ready() -> void:
	super()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	art.prepare()


func bind(battle) -> void:
	art.clear()
	super(battle)


func advance(dt: float) -> void:
	super(dt)
	art.advance(b)


func _on_cue(kind: String, pos: Vector2, to: Vector2, value: float) -> void:
	if not art.cue(b,kind,pos,to,value): super(kind,pos,to,value)


func _character(u: Dictionary) -> void:
	var p: Vector2 = _ground_pos(u)
	var marked: bool = u.id>0 and (u.id==b.target_id or u.id==hover_id)
	if not art.character(self,u,p,marked):
		super(u)
		if u.has("hero_id"): _facing(u,p)
		return
	if u.has("hero_id"):
		_facing(u,p)
		if u.id==0 and b.loadout.skill_rank(Book.VOLLEY)>0:
			for i in 2: _gem(p+Vector2(-5+10*i,10),4,GOLD if u.plumes>i else DARK)


func _facing(u: Dictionary, p: Vector2) -> void:
	var forward: Vector2 = u.dir
	var tip := p+forward*35
	var edge := PackedVector2Array([tip-forward.rotated(0.55)*10,tip,tip-forward.rotated(-0.55)*10])
	draw_polyline(edge,DARK,6)
	draw_polyline(edge,AQUA if u.id==0 else ROUGE,3)


func _hunt_bolt(bolt: Dictionary) -> void:
	if bolt.has("style"): art.bolt(self,bolt)
	else: super(bolt)


func _ground_markers() -> void:
	super()
	art.ground(self,b.preview)
	art.souls(self,b.magic.flights)


func _skill(e: Dictionary) -> void:
	# Classic indicators are drawn under actors in _ground_markers.
	if e.action in [Book.HAIL,Book.METEOR]: super(e)


func _cast_bar(u: Dictionary, box: Rect2) -> void:
	if u.cast in THREATS: super(u,box)
	else: art.cast_bar(self,u,box)
