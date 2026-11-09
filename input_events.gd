extends RefCounted

## Outils sur les touches : place d'une touche (clavier ou manette), passage
## en dictionnaire pour le fichier des réglages, nom affiché et nom d'icône.
## Tout est statique (const InputEvents = preload(...)).

const KEYBOARD: String = "keyboard"
const PAD: String = "pad"
const XBOX: String = "xbox"
const PS: String = "ps"

## Manette : nom affiché et nom d'icône selon le style ([xbox, ps]).
const PAD_BUTTONS: Dictionary = {
	JOY_BUTTON_A: [["A", "xbox_a"], ["Cross", "ps_cross"]],
	JOY_BUTTON_B: [["B", "xbox_b"], ["Circle", "ps_circle"]],
	JOY_BUTTON_X: [["X", "xbox_x"], ["Square", "ps_square"]],
	JOY_BUTTON_Y: [["Y", "xbox_y"], ["Triangle", "ps_triangle"]],
	JOY_BUTTON_LEFT_SHOULDER: [["LB", "xbox_lb"], ["L1", "ps_l1"]],
	JOY_BUTTON_RIGHT_SHOULDER: [["RB", "xbox_rb"], ["R1", "ps_r1"]],
	JOY_BUTTON_LEFT_STICK: [["LS", "pad_l3"], ["L3", "pad_l3"]],
	JOY_BUTTON_RIGHT_STICK: [["RS", "pad_r3"], ["R3", "pad_r3"]],
	JOY_BUTTON_BACK: [["View", "xbox_view"], ["Share", "ps_share"]],
	JOY_BUTTON_START: [["Menu", "xbox_menu"], ["Options", "ps_options"]],
	JOY_BUTTON_GUIDE: [["Guide", "xbox_guide"], ["PS", "ps_home"]],
	JOY_BUTTON_DPAD_UP: [["D-pad ↑", "pad_dpad_up"], ["D-pad ↑", "pad_dpad_up"]],
	JOY_BUTTON_DPAD_DOWN: [["D-pad ↓", "pad_dpad_down"], ["D-pad ↓", "pad_dpad_down"]],
	JOY_BUTTON_DPAD_LEFT: [["D-pad ←", "pad_dpad_left"], ["D-pad ←", "pad_dpad_left"]],
	JOY_BUTTON_DPAD_RIGHT: [["D-pad →", "pad_dpad_right"], ["D-pad →", "pad_dpad_right"]],
}
## Axes : nom affiché (sens -, sens +) et nom d'icône selon le style.
const PAD_AXES: Dictionary = {
	JOY_AXIS_LEFT_X: [["L stick ←", "L stick →"], ["pad_left_stick", "pad_left_stick"]],
	JOY_AXIS_LEFT_Y: [["L stick ↑", "L stick ↓"], ["pad_left_stick", "pad_left_stick"]],
	JOY_AXIS_RIGHT_X: [["R stick ←", "R stick →"], ["pad_right_stick", "pad_right_stick"]],
	JOY_AXIS_RIGHT_Y: [["R stick ↑", "R stick ↓"], ["pad_right_stick", "pad_right_stick"]],
	JOY_AXIS_TRIGGER_LEFT: [["LT", "L2"], ["xbox_lt", "ps_l2"]],
	JOY_AXIS_TRIGGER_RIGHT: [["RT", "R2"], ["xbox_rt", "ps_r2"]],
}
const MOUSE_BUTTONS: Dictionary = {
	MOUSE_BUTTON_LEFT: ["LMB", "mouse_left"],
	MOUSE_BUTTON_RIGHT: ["RMB", "mouse_right"],
	MOUSE_BUTTON_MIDDLE: ["MMB", "mouse_middle"],
	MOUSE_BUTTON_WHEEL_UP: ["Wheel ↑", "mouse_wheel"],
	MOUSE_BUTTON_WHEEL_DOWN: ["Wheel ↓", "mouse_wheel"],
}
## Noms de touches plus courts que OS.get_keycode_string.
const KEY_SHORT: Dictionary = {
	"Left": "←", "Right": "→", "Up": "↑", "Down": "↓", "Escape": "Esc",
}
## Axe poussé au moins de cette valeur pour compter pendant un changement.
const AXIS_THRESHOLD: float = 0.6


## Place de [param event] : KEYBOARD (touche, souris), PAD (manette) ou "".
static func slot_of(event: InputEvent) -> String:
	if event is InputEventKey or event is InputEventMouseButton:
		return KEYBOARD
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		return PAD
	return ""


## Première touche de [param action] à la place [param slot], ou null.
static func binding(action: StringName, slot: String) -> InputEvent:
	if not InputMap.has_action(action):
		return null
	for event: InputEvent in InputMap.action_get_events(action):
		if slot_of(event) == slot:
			return event
	return null


## Vrai si [param event] est un appui qu'on peut prendre comme nouvelle
## touche à la place [param slot] (pendant un changement de touche).
static func is_capturable(event: InputEvent, slot: String) -> bool:
	if slot_of(event) != slot or event.is_echo():
		return false
	if event is InputEventJoypadMotion:
		return absf((event as InputEventJoypadMotion).axis_value) >= AXIS_THRESHOLD
	return event.is_pressed()


## Copie propre de [param event] pour l'InputMap : sans état d'appui, toutes
## les manettes, et une touche du clavier gardée par sa position physique.
static func clean(event: InputEvent) -> InputEvent:
	return from_dict(to_dict(event))


## [param event] en dictionnaire (fichier des réglages) ; {} si non géré.
static func to_dict(event: InputEvent) -> Dictionary:
	if event is InputEventKey:
		var key: InputEventKey = event
		var physical: Key = key.physical_keycode
		if physical == KEY_NONE:
			physical = key.keycode
		return {"type": "key", "physical": int(physical)}
	if event is InputEventMouseButton:
		return {"type": "mouse", "button": int((event as InputEventMouseButton).button_index)}
	if event is InputEventJoypadButton:
		return {"type": "joy_button", "button": int((event as InputEventJoypadButton).button_index)}
	if event is InputEventJoypadMotion:
		var motion: InputEventJoypadMotion = event
		return {"type": "joy_axis", "axis": int(motion.axis), "sign": 1 if motion.axis_value >= 0.0 else -1}
	return {}


## Touche lue dans le fichier des réglages ; null si le dictionnaire est faux.
static func from_dict(data: Dictionary) -> InputEvent:
	match str(data.get("type", "")):
		"key":
			var physical: int = int(data.get("physical", 0))
			if physical <= 0:
				return null
			var key: InputEventKey = InputEventKey.new()
			key.physical_keycode = physical as Key
			return key
		"mouse":
			var button: int = int(data.get("button", 0))
			if button <= 0:
				return null
			var mouse: InputEventMouseButton = InputEventMouseButton.new()
			mouse.button_index = button as MouseButton
			return mouse
		"joy_button":
			var index: int = int(data.get("button", -1))
			if index < 0 or index >= JOY_BUTTON_MAX:
				return null
			var pad: InputEventJoypadButton = InputEventJoypadButton.new()
			pad.button_index = index as JoyButton
			pad.device = -1
			return pad
		"joy_axis":
			var axis: int = int(data.get("axis", -1))
			if axis < 0 or axis >= JOY_AXIS_MAX:
				return null
			var motion: InputEventJoypadMotion = InputEventJoypadMotion.new()
			motion.axis = axis as JoyAxis
			motion.axis_value = 1.0 if int(data.get("sign", 1)) >= 0 else -1.0
			motion.device = -1
			return motion
	return null


## Vrai si [param a] et [param b] sont la même touche (même dictionnaire).
static func same(a: InputEvent, b: InputEvent) -> bool:
	if a == null or b == null:
		return false
	return to_dict(a) == to_dict(b)


## Nom affiché de [param event] ([param style] : XBOX ou PS pour la manette).
static func label(event: InputEvent, style: String = XBOX) -> String:
	var column: int = 1 if style == PS else 0
	if event is InputEventKey:
		var text: String = OS.get_keycode_string(_layout_keycode(event as InputEventKey))
		return KEY_SHORT.get(text, text)
	if event is InputEventMouseButton:
		var mouse: Array = MOUSE_BUTTONS.get((event as InputEventMouseButton).button_index, [])
		return mouse[0] if not mouse.is_empty() else "Mouse %d" % (event as InputEventMouseButton).button_index
	if event is InputEventJoypadButton:
		var index: int = (event as InputEventJoypadButton).button_index
		var names: Array = PAD_BUTTONS.get(index, [])
		return names[column][0] if not names.is_empty() else "Button %d" % index
	if event is InputEventJoypadMotion:
		var motion: InputEventJoypadMotion = event
		var axes: Array = PAD_AXES.get(motion.axis, [])
		if axes.is_empty():
			return "Axis %d" % motion.axis
		if motion.axis == JOY_AXIS_TRIGGER_LEFT or motion.axis == JOY_AXIS_TRIGGER_RIGHT:
			return axes[0][column]
		return axes[0][1 if motion.axis_value >= 0.0 else 0]
	return ""


## Nom d'icône de [param event] dans une planche InputIcons ("" si aucun).
static func icon_name(event: InputEvent, style: String = XBOX) -> String:
	var column: int = 1 if style == PS else 0
	if event is InputEventKey:
		return "key_" + OS.get_keycode_string(_layout_keycode(event as InputEventKey))
	if event is InputEventMouseButton:
		var mouse: Array = MOUSE_BUTTONS.get((event as InputEventMouseButton).button_index, [])
		return mouse[1] if not mouse.is_empty() else ""
	if event is InputEventJoypadButton:
		var names: Array = PAD_BUTTONS.get((event as InputEventJoypadButton).button_index, [])
		return names[column][1] if not names.is_empty() else ""
	if event is InputEventJoypadMotion:
		var axes: Array = PAD_AXES.get((event as InputEventJoypadMotion).axis, [])
		return axes[1][column] if not axes.is_empty() else ""
	return ""


## Style de la manette [param device] d'après son nom (PS pour Sony).
static func pad_style_of(device_name: String, fallback: String = XBOX) -> String:
	var lower: String = device_name.to_lower()
	if lower.is_empty():
		return fallback
	for word: String in ["playstation", "dualshock", "dualsense", "sony", "ps3", "ps4", "ps5"]:
		if lower.contains(word):
			return PS
	return XBOX


# Touche vue dans la disposition du clavier du joueur (Q en AZERTY pour la
# position du A en QWERTY). En headless, la disposition n'existe pas.
static func _layout_keycode(key: InputEventKey) -> Key:
	if key.physical_keycode == KEY_NONE:
		return key.keycode
	if DisplayServer.get_name() == "headless":
		return key.physical_keycode
	var keycode: Key = DisplayServer.keyboard_get_keycode_from_physical(key.physical_keycode)
	return keycode if keycode != KEY_NONE else key.physical_keycode
