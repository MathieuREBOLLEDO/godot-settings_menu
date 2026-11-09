extends Button

## Touche d'une action à une place (clavier ou manette) : icône de la planche
## du jeu, sinon le nom de la touche. Appuyer lance le changement (le menu
## attend la touche suivante).

const InputEvents = preload("res://addons/settings_menu/input_events.gd")

var action: StringName = &""
var slot: String = InputEvents.KEYBOARD
var listening: bool = false:
	set(value):
		listening = value
		_pulse()


## Affiche la touche actuelle avec [param icons] (peut être null).
func refresh(icons: InputIcons, pad_style: String, unbound_text: String) -> void:
	var event: InputEvent = InputEvents.binding(action, slot)
	icon = null
	if event == null:
		text = unbound_text
		tooltip_text = ""
		return
	var label: String = InputEvents.label(event, pad_style)
	tooltip_text = label
	if icons != null:
		var texture: Texture2D = icons.get_icon(InputEvents.icon_name(event, pad_style))
		if texture != null:
			icon = texture
			text = _direction(event)
			# Seule, l'icône est centrée ; avec un sens, le sens la suit.
			icon_alignment = HORIZONTAL_ALIGNMENT_CENTER if text.is_empty() else HORIZONTAL_ALIGNMENT_LEFT
			return
	text = label


func _ready() -> void:
	# Toutes les icônes à la même hauteur (celle du bouton), proportions gardées.
	add_theme_constant_override("icon_max_width", 0)
	expand_icon = true
	icon_alignment = HORIZONTAL_ALIGNMENT_CENTER


# Sens d'un stick (la même icône sert aux quatre directions).
static func _direction(event: InputEvent) -> String:
	var motion: InputEventJoypadMotion = event as InputEventJoypadMotion
	if motion == null or motion.axis == JOY_AXIS_TRIGGER_LEFT or motion.axis == JOY_AXIS_TRIGGER_RIGHT:
		return ""
	var horizontal: bool = motion.axis == JOY_AXIS_LEFT_X or motion.axis == JOY_AXIS_RIGHT_X
	if horizontal:
		return "→" if motion.axis_value > 0.0 else "←"
	return "↓" if motion.axis_value > 0.0 else "↑"


func _pulse() -> void:
	if not is_inside_tree():
		return
	if listening:
		text = "…"
		icon = null
		var tween: Tween = create_tween().set_loops()
		tween.tween_property(self, "modulate:a", 0.45, 0.4)
		tween.tween_property(self, "modulate:a", 1.0, 0.4)
		set_meta("pulse", tween)
	else:
		if has_meta("pulse"):
			(get_meta("pulse") as Tween).kill()
			remove_meta("pulse")
		modulate.a = 1.0
