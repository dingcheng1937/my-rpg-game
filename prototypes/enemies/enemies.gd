extends "res://prototypes/skills/skills.gd"

const Field = preload("res://prototypes/enemies/encounter.gd")


func _init() -> void:
	arena = Field.new()


func _ready() -> void:
	super._ready()
	get_window().title = "烬林 · 松风演武场 | 攻防试炼"
	print_verbose("EnemiesLab ready ", arena.units[0].name, " ", arena.units[1].name)


func _launch(drill: int) -> void:
	super._launch(drill)
	# Keep the northern telegraphs below the skill hints at the opening zoom.
	if drill == Field.Lesson.PINCER: _pan(camera - Vector2(0, 44))


# Each pair of lessons shares a drill. Restart the actual lesson.
func _key(event: InputEventKey) -> void:
	if event.pressed and not event.echo:
		if event.keycode == KEY_F4:
			_launch(Field.Lesson.PINCER)
			return
		if event.keycode == KEY_R:
			_button_action("reset")
			return
	super._key(event)


func _button_action(button: String) -> void:
	if button == "reset":
		_launch((arena as Field).lesson)
		return
	super._button_action(button)
