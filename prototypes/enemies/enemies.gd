extends "res://prototypes/skills/skills.gd"

const Field = preload("res://prototypes/enemies/encounter.gd")


func _init() -> void:
	arena = Field.new()


func _ready() -> void:
	super._ready()
	get_window().title = "烬林 · 松风演武场 | 攻防试炼"
	print_verbose("EnemiesLab ready ", arena.units[0].name, " ", arena.units[1].name)


# Both solo lessons use the same chase layout. Restart the chosen lesson.
func _key(event: InputEventKey) -> void:
	if event.keycode == KEY_R and event.pressed and not event.echo:
		_button_action("reset")
		return
	super._key(event)


func _button_action(button: String) -> void:
	if button == "reset":
		_launch((arena as Field).lesson)
		return
	super._button_action(button)
