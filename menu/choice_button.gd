extends Button

## Choix parmi une liste : « ‹ valeur › ». Clic ou validation : suivant ;
## gauche et droite (clavier, manette) quand il a le focus : précédent,
## suivant.

signal value_changed(value: Variant)

## [[valeur, texte affiché]]
var choices: Array = []
var index: int = 0


func _ready() -> void:
	pressed.connect(step.bind(1))


func set_value(value: Variant) -> void:
	for position: int in choices.size():
		if typeof(choices[position][0]) == typeof(value) and choices[position][0] == value:
			index = position
			break
	_refresh()


func get_value() -> Variant:
	return choices[index][0] if index < choices.size() else null


## Avance de [param direction] choix (en boucle).
func step(direction: int) -> void:
	if choices.is_empty():
		return
	index = posmod(index + direction, choices.size())
	_refresh()
	value_changed.emit(get_value())


func _gui_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_left", true):
		step(-1)
		accept_event()
	elif event.is_action_pressed("ui_right", true):
		step(1)
		accept_event()


func _refresh() -> void:
	if index < choices.size():
		text = "‹   %s   ›" % choices[index][1]
