extends Node

## Réglages du joueur (autoload Settings) : volumes, affichage, image, touches
## et options du jeu. Lus dans user://settings.cfg au lancement et appliqués
## tout de suite, menu ouvert ou non ; enregistrés à la fermeture du menu et
## du jeu (save() pour forcer).
## Le jeu règle l'addon par un SettingsConfig (paramètre du projet
## settings_menu/config) et lit ses propres options avec get_value().
## Menu : open_menu() (Start, Pause) ; signal menu_closed à sa fermeture.
## Valeurs publiées pour d'autres addons (métadonnées d'Engine) :
## settings_screen_shake (0 à 1) et settings_reduce_flashes (bool), lues par
## game_feel.

signal changed(key: String, value: Variant)
signal bindings_changed
signal menu_opened
signal menu_closed

const InputEvents = preload("res://addons/settings_menu/input_events.gd")
const Texts = preload("res://addons/settings_menu/settings_texts.gd")
const MENU_SCENE: String = "res://addons/settings_menu/menu/settings_menu.tscn"
const FILTER_SHADER: Shader = preload("res://addons/settings_menu/screen/screen_filter.gdshader")
const CONFIG_SETTING: String = "settings_menu/config"
const DEFAULT_FILE: String = "user://settings.cfg"
const BINDINGS_SECTION: String = "bindings"
## Couche du filtre de luminosité et de contraste (au-dessus de tout).
const FILTER_LAYER: int = 128

const WINDOWED: String = "windowed"
const BORDERLESS: String = "borderless"
const FULLSCREEN: String = "fullscreen"
const FPS_CHOICES: Array[int] = [0, 30, 60, 120, 144, 240]
## Réglage qui n'est pas gardé ici mais dans l'addon QA (consentement).
const SHARE_STATS: String = "game/share_stats"
const META_SCREEN_SHAKE: StringName = &"settings_screen_shake"
const META_REDUCE_FLASHES: StringName = &"settings_reduce_flashes"

var config: SettingsConfig
## Fichier des réglages (les tests en prennent un autre).
var file_path: String = DEFAULT_FILE

var _options: Array[Dictionary] = []
var _option_by_key: Dictionary = {}
var _values: Dictionary = {}
## Clés lues dans le fichier (l'affichage n'est changé au lancement que si le
## joueur l'avait réglé).
var _stored: Dictionary = {}
var _default_events: Dictionary = {} # action -> Array[InputEvent]
var _dirty: bool = false
var _filter: ColorRect = null
var _menu: Node = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if config == null:
		config = _load_config()
	_remember_default_bindings()
	_build_options()
	_create_filter()
	load_file()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		if _dirty:
			save()


# --- Valeurs ---

## Valeur du réglage [param key] (ex. "audio/music"), ou [param fallback] s'il
## n'existe pas.
func get_value(key: String, fallback: Variant = null) -> Variant:
	if key == SHARE_STATS:
		return _share_stats()
	return _values.get(key, fallback)


## Change le réglage [param key], l'applique et prévient (signal changed).
## Valeur ramenée dans ses bornes ; type faux ou clé inconnue : ignoré.
func set_value(key: String, value: Variant) -> void:
	if not _option_by_key.has(key):
		push_warning("Settings: unknown setting '%s'." % key)
		return
	var option: Dictionary = _option_by_key[key]
	var clean: Variant = _sanitize(option, value)
	if clean == null:
		push_warning("Settings: bad value for '%s' (%s)." % [key, value])
		return
	if key == SHARE_STATS:
		_set_share_stats(bool(clean))
		changed.emit(key, clean)
		return
	if _values.has(key) and _values[key] == clean:
		return
	_values[key] = clean
	_stored[key] = true
	_dirty = true
	_apply(key, clean)
	changed.emit(key, clean)


func get_default(key: String) -> Variant:
	return _option_by_key[key]["default"] if _option_by_key.has(key) else null


## Réglages de l'onglet [param tab] (controls, audio, graphics, game), dans
## l'ordre d'affichage. Chaque réglage : {key, tab, kind (slider, toggle,
## choice), default, min, max, step, choices ([[valeur, clé du texte]])}.
func options_for_tab(tab: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for option: Dictionary in _options:
		if option["tab"] == tab and _is_available(option):
			result.append(option)
	return result


## Remet l'onglet [param tab] à ses valeurs par défaut (touches comprises).
func reset_tab(tab: String) -> void:
	if tab == "controls":
		reset_bindings()
		return
	for option: Dictionary in options_for_tab(tab):
		if option["key"] != SHARE_STATS:
			set_value(option["key"], option["default"])


# --- Fichier ---

## Lit le fichier des réglages et applique tout. Fichier absent ou illisible :
## valeurs par défaut.
func load_file() -> void:
	_values.clear()
	_stored.clear()
	_reset_bindings_silently()
	var file: ConfigFile = ConfigFile.new()
	var loaded: bool = FileAccess.file_exists(file_path) and file.load(file_path) == OK
	for option: Dictionary in _options:
		var key: String = option["key"]
		if key == SHARE_STATS:
			continue
		var value: Variant = option["default"]
		var section: String = key.get_slice("/", 0)
		var name: String = key.substr(section.length() + 1)
		if loaded and file.has_section_key(section, name):
			var stored: Variant = _sanitize(option, file.get_value(section, name))
			if stored != null:
				value = stored
				_stored[key] = true
		_values[key] = value
	if loaded and file.has_section(BINDINGS_SECTION):
		_load_bindings(file)
	for key: String in _values:
		_apply(key, _values[key], true)
	_dirty = false
	bindings_changed.emit()


## Enregistre les réglages : seulement ceux que le joueur a changés, et les
## touches qui diffèrent de celles du projet.
func save() -> void:
	var file: ConfigFile = ConfigFile.new()
	for key: String in _values:
		if _stored.has(key):
			var section: String = key.get_slice("/", 0)
			file.set_value(section, key.substr(section.length() + 1), _values[key])
	for action: StringName in _default_events:
		var entry: Dictionary = {}
		for slot: String in [InputEvents.KEYBOARD, InputEvents.PAD]:
			var now: InputEvent = InputEvents.binding(action, slot)
			if not InputEvents.same(now, _default_slot(action, slot)):
				entry[slot] = InputEvents.to_dict(now) if now != null else {}
		if not entry.is_empty():
			file.set_value(BINDINGS_SECTION, String(action), entry)
	var error: Error = file.save(file_path)
	if error != OK:
		push_warning("Settings: cannot save %s (%s)." % [file_path, error_string(error)])
		return
	_dirty = false


# --- Touches ---

## Actions qu'on peut changer (SettingsConfig.actions présentes dans l'InputMap).
func actions() -> Array[StringName]:
	var result: Array[StringName] = []
	for action: StringName in config.actions:
		if InputMap.has_action(action):
			result.append(action)
	return result


## Touche de [param action] à la place [param slot] (InputEvents.KEYBOARD ou PAD).
func binding(action: StringName, slot: String) -> InputEvent:
	return InputEvents.binding(action, slot)


## Met [param event] à la place [param slot] de [param action]. Si une autre
## action avait déjà cette touche, elle prend l'ancienne touche de
## [param action] (échange) : rend son nom, sinon &"".
func rebind(action: StringName, slot: String, event: InputEvent) -> StringName:
	if not InputMap.has_action(action) or InputEvents.slot_of(event) != slot:
		return &""
	var new_event: InputEvent = InputEvents.clean(event)
	if new_event == null:
		return &""
	var old: InputEvent = InputEvents.binding(action, slot)
	if InputEvents.same(old, new_event):
		return &""
	var swapped: StringName = &""
	for other: StringName in actions():
		if other != action and InputEvents.same(InputEvents.binding(other, slot), new_event):
			_set_slot(other, slot, old)
			swapped = other
			break
	_set_slot(action, slot, new_event)
	_dirty = true
	bindings_changed.emit()
	return swapped


## Remet les touches du projet.
func reset_bindings() -> void:
	_reset_bindings_silently()
	_dirty = true
	bindings_changed.emit()


## Style des boutons de la manette branchée (InputEvents.XBOX ou PS).
func pad_style() -> String:
	var pads: Array[int] = Input.get_connected_joypads()
	if pads.is_empty():
		return config.default_pad_style
	return InputEvents.pad_style_of(Input.get_joy_name(pads[0]), config.default_pad_style)


## Vibration de la manette, réglée par game/vibration (0 : rien).
func vibrate(device: int, weak: float, strong: float, duration: float) -> void:
	var strength: float = float(get_value("game/vibration", 1.0))
	if strength <= 0.0:
		return
	Input.start_joy_vibration(device, clampf(weak * strength, 0.0, 1.0), clampf(strong * strength, 0.0, 1.0), duration)


# --- Textes ---

## Texte [param key] dans la langue en cours ; {nom} remplacés par
## [param args]. Introuvable : [param fallback], sinon la clé.
func text(key: String, args: Dictionary = {}, fallback: String = "") -> String:
	var translated: String = tr(key)
	if translated != key:
		return translated.format(args)
	var language: String = TranslationServer.get_locale().get_slice("_", 0)
	var tables: Array = [
		config.texts.get(language, {}), Texts.TEXTS.get(language, {}),
		config.texts.get(Texts.SOURCE, {}), Texts.TEXTS[Texts.SOURCE],
	]
	for table: Variant in tables:
		if table is Dictionary and (table as Dictionary).has(key):
			return str(table[key]).format(args)
	return (fallback if not fallback.is_empty() else key).format(args)


## Nom affiché de [param action] (texte SETTINGS_ACTION_<ACTION>).
func action_label(action: StringName) -> String:
	return text("SETTINGS_ACTION_" + String(action).to_upper(), {}, String(action).capitalize())


## Nom affiché du réglage [param key] (texte SETTINGS_<KEY>).
func option_label(key: String) -> String:
	return text(text_key(key), {}, key.get_slice("/", key.get_slice_count("/") - 1).capitalize())


## Aide du réglage [param key] (texte SETTINGS_<KEY>_HELP, "" si aucune).
func option_help(key: String) -> String:
	var help_key: String = text_key(key) + "_HELP"
	var help: String = text(help_key)
	return "" if help == help_key else help


static func text_key(key: String) -> String:
	return "SETTINGS_" + key.replace("/", "_").to_upper()


# --- Menu ---

## Ouvre le menu (un seul à la fois) et le rend.
func open_menu() -> Node:
	if is_instance_valid(_menu):
		return _menu
	_menu = (load(MENU_SCENE) as PackedScene).instantiate()
	_menu.set("settings", self)
	_menu.tree_exited.connect(_on_menu_closed)
	get_tree().root.add_child(_menu)
	menu_opened.emit()
	return _menu


func is_menu_open() -> bool:
	return is_instance_valid(_menu) and _menu.is_inside_tree()


func _on_menu_closed() -> void:
	_menu = null
	if _dirty:
		save()
	menu_closed.emit()


# --- Réglages proposés ---

func _build_options() -> void:
	_options.clear()
	_option_by_key.clear()
	for bus: String in ["master", "music", "sfx", "voice"]:
		_add_slider("audio/" + bus, "audio", 1.0, 0.0, 1.0, 0.05)
	_add_choice("display/window_mode", "graphics", _default_window_mode(), [
		[WINDOWED, "SETTINGS_WINDOWED"], [BORDERLESS, "SETTINGS_BORDERLESS"],
		[FULLSCREEN, "SETTINGS_FULLSCREEN"],
	])
	_add_choice("display/resolution", "graphics", _default_resolution(), _resolution_choices())
	_add_toggle("display/pixel_perfect", "graphics",
		str(ProjectSettings.get_setting("display/window/stretch/scale_mode", "fractional")) == "integer")
	_add_toggle("display/vsync", "graphics", int(ProjectSettings.get_setting("display/window/vsync/vsync_mode", 1)) != 0)
	var fps_choices: Array = []
	for fps: int in FPS_CHOICES:
		fps_choices.append([fps, "SETTINGS_UNLIMITED" if fps == 0 else str(fps)])
	_add_choice("display/max_fps", "graphics", int(ProjectSettings.get_setting("application/run/max_fps", 0)), fps_choices)
	_add_slider("display/brightness", "graphics", 1.0, 0.5, 1.5, 0.05)
	_add_slider("display/contrast", "graphics", 1.0, 0.5, 1.5, 0.05)
	var languages: Array = [["", "SETTINGS_LANGUAGE_AUTO"]]
	for language: String in config.languages:
		languages.append([language, "SETTINGS_LANGUAGE_" + language])
	_add_choice("game/language", "game", "", languages)
	_add_slider("game/screen_shake", "game", 1.0, 0.0, 1.0, 0.05)
	_add_toggle("game/reduce_flashes", "game", false)
	_add_slider("game/vibration", "game", 1.0, 0.0, 1.0, 0.05)
	_add_slider("game/deadzone", "game", _default_deadzone(), 0.05, 0.9, 0.05)
	_add_toggle(SHARE_STATS, "game", false)
	for key: Variant in config.custom_options:
		var default: Variant = config.custom_options[key]
		if default is bool:
			_add_toggle(str(key), "game", default)
		elif default is float or default is int:
			_add_slider(str(key), "game", clampf(float(default), 0.0, 1.0), 0.0, 1.0, 0.05)
		else:
			push_warning("Settings: custom option '%s' must be a bool or a number." % key)


func _add_slider(key: String, tab: String, default: float, min_value: float, max_value: float, step: float) -> void:
	_add({"key": key, "tab": tab, "kind": "slider", "default": default,
		"min": min_value, "max": max_value, "step": step})


func _add_toggle(key: String, tab: String, default: bool) -> void:
	_add({"key": key, "tab": tab, "kind": "toggle", "default": default})


func _add_choice(key: String, tab: String, default: Variant, choices: Array) -> void:
	_add({"key": key, "tab": tab, "kind": "choice", "default": default, "choices": choices})


func _add(option: Dictionary) -> void:
	_options.append(option)
	_option_by_key[option["key"]] = option


# Réglages cachés quand ils ne servent à rien ici.
func _is_available(option: Dictionary) -> bool:
	var key: String = option["key"]
	if key.begins_with("audio/"):
		return AudioServer.get_bus_index(_bus_name(key)) >= 0
	if key == "game/language":
		return not config.languages.is_empty()
	if key == SHARE_STATS:
		return _stats() != null
	if key == "display/resolution":
		return (option["choices"] as Array).size() > 1
	return true


# Valeur ramenée au type et aux bornes du réglage ; null si impossible.
func _sanitize(option: Dictionary, value: Variant) -> Variant:
	match option["kind"]:
		"slider":
			if not (value is float or value is int):
				return null
			return clampf(float(value), option["min"], option["max"])
		"toggle":
			return bool(value) if value is bool else null
		"choice":
			for choice: Array in option["choices"]:
				if typeof(choice[0]) == typeof(value) and choice[0] == value:
					return value
			return null
	return null


func _default_window_mode() -> String:
	match int(ProjectSettings.get_setting("display/window/size/mode", 0)):
		DisplayServer.WINDOW_MODE_FULLSCREEN:
			return BORDERLESS
		DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
			return FULLSCREEN
	return WINDOWED


func _project_window_size() -> Vector2i:
	var width: int = int(ProjectSettings.get_setting("display/window/size/window_width_override", 0))
	var height: int = int(ProjectSettings.get_setting("display/window/size/window_height_override", 0))
	if width <= 0 or height <= 0:
		width = int(ProjectSettings.get_setting("display/window/size/viewport_width", 1152))
		height = int(ProjectSettings.get_setting("display/window/size/viewport_height", 648))
	return Vector2i(width, height)


func _default_resolution() -> String:
	return _resolution_text(_project_window_size())


func _resolution_choices() -> Array:
	var sizes: Array[Vector2i] = config.resolutions.duplicate()
	var project_size: Vector2i = _project_window_size()
	if not sizes.has(project_size):
		sizes.append(project_size)
	var screen: Vector2i = Vector2i.ZERO
	if DisplayServer.get_name() != "headless":
		screen = DisplayServer.screen_get_size()
	sizes.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x * a.y < b.x * b.y)
	var choices: Array = []
	for size: Vector2i in sizes:
		var fits: bool = screen == Vector2i.ZERO or (size.x <= screen.x and size.y <= screen.y)
		if fits or size == project_size:
			var text: String = _resolution_text(size)
			choices.append([text, text])
	return choices


static func _resolution_text(size: Vector2i) -> String:
	return "%dx%d" % [size.x, size.y]


func _default_deadzone() -> float:
	for action: StringName in actions():
		return snappedf(InputMap.action_get_deadzone(action), 0.05)
	return 0.5


func _bus_name(key: String) -> String:
	return str(config.buses.get(key.get_slice("/", 1), ""))


# --- Appliquer ---

# [param at_start] : au lancement, l'affichage n'est changé que si le joueur
# l'avait réglé (sinon la fenêtre reste celle du projet).
func _apply(key: String, value: Variant, at_start: bool = false) -> void:
	if key.begins_with("audio/"):
		_apply_volume(_bus_name(key), float(value))
		return
	match key:
		"display/window_mode", "display/resolution":
			if not at_start or _stored.has(key):
				_apply_window()
		"display/pixel_perfect":
			get_tree().root.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_INTEGER if value else Window.CONTENT_SCALE_STRETCH_FRACTIONAL
		"display/vsync":
			if _has_window() and (not at_start or _stored.has(key)):
				DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if value else DisplayServer.VSYNC_DISABLED)
		"display/max_fps":
			Engine.max_fps = int(value)
		"display/brightness", "display/contrast":
			_apply_filter()
		"game/language":
			var locale: String = str(value)
			TranslationServer.set_locale(locale if not locale.is_empty() else OS.get_locale())
		"game/screen_shake":
			Engine.set_meta(META_SCREEN_SHAKE, float(value))
		"game/reduce_flashes":
			Engine.set_meta(META_REDUCE_FLASHES, bool(value))
		"game/deadzone":
			for action: StringName in actions():
				InputMap.action_set_deadzone(action, float(value))


func _apply_volume(bus_name: String, volume: float) -> void:
	var index: int = AudioServer.get_bus_index(bus_name)
	if index < 0:
		return
	AudioServer.set_bus_mute(index, volume <= 0.0)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(volume, 0.0001)))


func _has_window() -> bool:
	return DisplayServer.get_name() != "headless"


func _apply_window() -> void:
	if not _has_window():
		return
	match str(_values.get("display/window_mode", WINDOWED)):
		BORDERLESS:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		_:
			if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			var parts: PackedStringArray = str(_values.get("display/resolution", "")).split("x")
			if parts.size() == 2:
				var size: Vector2i = Vector2i(int(parts[0]), int(parts[1]))
				DisplayServer.window_set_size(size)
				var screen: Rect2i = DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
				DisplayServer.window_set_position(screen.position + (screen.size - size) / 2)


func _create_filter() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "ScreenFilter"
	layer.layer = FILTER_LAYER
	_filter = ColorRect.new()
	_filter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_filter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = FILTER_SHADER
	_filter.material = material
	_filter.visible = false
	layer.add_child(_filter)
	add_child(layer)


## Filtre plein écran, caché quand luminosité et contraste sont neutres.
func _apply_filter() -> void:
	if _filter == null:
		return
	var brightness: float = float(_values.get("display/brightness", 1.0))
	var contrast: float = float(_values.get("display/contrast", 1.0))
	var material: ShaderMaterial = _filter.material
	material.set_shader_parameter("brightness", brightness)
	material.set_shader_parameter("contrast", contrast)
	_filter.visible = not (is_equal_approx(brightness, 1.0) and is_equal_approx(contrast, 1.0))


## Vrai si le filtre de luminosité et de contraste est affiché.
func is_filter_active() -> bool:
	return _filter != null and _filter.visible


# --- Touches (interne) ---

func _remember_default_bindings() -> void:
	_default_events.clear()
	for action: StringName in actions():
		var events: Array[InputEvent] = []
		for event: InputEvent in InputMap.action_get_events(action):
			events.append(event.duplicate())
		_default_events[action] = events


func _default_slot(action: StringName, slot: String) -> InputEvent:
	for event: InputEvent in _default_events.get(action, []):
		if InputEvents.slot_of(event) == slot:
			return event
	return null


func _reset_bindings_silently() -> void:
	for action: StringName in _default_events:
		InputMap.action_erase_events(action)
		for event: InputEvent in _default_events[action]:
			InputMap.action_add_event(action, event.duplicate())


# Remplace la première touche de la place [param slot] (ordre gardé) ;
# [param event] null l'enlève, absente : ajoutée à la fin.
func _set_slot(action: StringName, slot: String, event: InputEvent) -> void:
	var events: Array[InputEvent] = InputMap.action_get_events(action)
	var replaced: bool = false
	var result: Array[InputEvent] = []
	for existing: InputEvent in events:
		if not replaced and InputEvents.slot_of(existing) == slot:
			replaced = true
			if event != null:
				result.append(event)
			continue
		result.append(existing)
	if not replaced and event != null:
		result.append(event)
	InputMap.action_erase_events(action)
	for item: InputEvent in result:
		InputMap.action_add_event(action, item)


func _load_bindings(file: ConfigFile) -> void:
	for name: String in file.get_section_keys(BINDINGS_SECTION):
		var action: StringName = StringName(name)
		if not _default_events.has(action):
			continue
		var entry: Variant = file.get_value(BINDINGS_SECTION, name)
		if not entry is Dictionary:
			continue
		for slot: String in [InputEvents.KEYBOARD, InputEvents.PAD]:
			if not (entry as Dictionary).has(slot):
				continue
			var data: Variant = entry[slot]
			if not data is Dictionary:
				continue
			if (data as Dictionary).is_empty():
				_set_slot(action, slot, null)
				continue
			var event: InputEvent = InputEvents.from_dict(data)
			if event != null and InputEvents.slot_of(event) == slot:
				_set_slot(action, slot, event)


# --- Stats (addon QA) ---

func _stats() -> Object:
	var qa: Node = get_node_or_null("/root/QA")
	if qa == null or not ("stats" in qa):
		return null
	var stats: Object = qa.get("stats")
	return stats if stats != null and stats.has_method("set_consent") else null


func _share_stats() -> bool:
	var stats: Object = _stats()
	return stats != null and int(stats.get("consent")) == 1


func _set_share_stats(accepted: bool) -> void:
	var stats: Object = _stats()
	if stats != null:
		stats.call("set_consent", accepted)


func _load_config() -> SettingsConfig:
	var path: String = str(ProjectSettings.get_setting(CONFIG_SETTING, ""))
	if not path.is_empty() and ResourceLoader.exists(path):
		var loaded: SettingsConfig = load(path) as SettingsConfig
		if loaded != null:
			return loaded
		push_warning("Settings: %s is not a SettingsConfig." % path)
	return SettingsConfig.new()
