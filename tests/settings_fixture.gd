extends RefCounted

## Monde des tests de l'addon : deux actions et un bus créés pour le test,
## une instance de Settings sur un fichier à part (le fichier du joueur et
## l'autoload du jeu ne sont pas touchés), et l'état global remis après.

const SettingsScript = preload("res://addons/settings_menu/settings.gd")
const InputEvents = preload("res://addons/settings_menu/input_events.gd")

const JUMP: StringName = &"test_settings_jump"
const RUN: StringName = &"test_settings_run"
const BUS: String = "SettingsTestMusic"
const FILE: String = "user://test_settings_menu.cfg"

var _max_fps: int = 0
var _locale: String = ""
var _stretch: Window.ContentScaleStretch = Window.CONTENT_SCALE_STRETCH_FRACTIONAL
var _metas: Dictionary = {}


func setup(tree: SceneTree) -> void:
	_max_fps = Engine.max_fps
	_locale = TranslationServer.get_locale()
	_stretch = tree.root.content_scale_stretch
	for meta: StringName in [SettingsScript.META_SCREEN_SHAKE, SettingsScript.META_REDUCE_FLASHES]:
		if Engine.has_meta(meta):
			_metas[meta] = Engine.get_meta(meta)
	for action: StringName in [JUMP, RUN]:
		if InputMap.has_action(action):
			InputMap.erase_action(action)
		InputMap.add_action(action, 0.5)
	InputMap.action_add_event(JUMP, key(KEY_J))
	InputMap.action_add_event(JUMP, pad(JOY_BUTTON_A))
	InputMap.action_add_event(RUN, key(KEY_K))
	InputMap.action_add_event(RUN, pad(JOY_BUTTON_B))
	if AudioServer.get_bus_index(BUS) < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, BUS)
	delete_file()


func teardown(tree: SceneTree) -> void:
	for action: StringName in [JUMP, RUN]:
		if InputMap.has_action(action):
			InputMap.erase_action(action)
	var bus: int = AudioServer.get_bus_index(BUS)
	if bus >= 0:
		AudioServer.remove_bus(bus)
	delete_file()
	Engine.max_fps = _max_fps
	TranslationServer.set_locale(_locale)
	tree.root.content_scale_stretch = _stretch
	for meta: StringName in [SettingsScript.META_SCREEN_SHAKE, SettingsScript.META_REDUCE_FLASHES]:
		if _metas.has(meta):
			Engine.set_meta(meta, _metas[meta])
		elif Engine.has_meta(meta):
			Engine.remove_meta(meta)


static func delete_file() -> void:
	if FileAccess.file_exists(FILE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(FILE))


static func config() -> SettingsConfig:
	var result: SettingsConfig = SettingsConfig.new()
	result.actions = [JUMP, RUN, &"test_settings_missing"]
	result.buses = {"master": "Master", "music": BUS, "voice": "SettingsTestNoBus"}
	result.custom_options = {"test/flag": true, "test/amount": 0.5}
	result.languages = ["en", "fr"]
	result.texts = {
		"en": {"SETTINGS_ACTION_TEST_SETTINGS_JUMP": "Jump", "SETTINGS_TEST_FLAG": "Test flag"},
		"fr": {"SETTINGS_ACTION_TEST_SETTINGS_JUMP": "Sauter"},
	}
	return result


## Settings non ajouté à l'arbre (add_test_node le fait).
static func settings(with_config: SettingsConfig = null) -> Node:
	var node: Node = SettingsScript.new()
	node.config = with_config if with_config != null else config()
	node.file_path = FILE
	return node


static func key(physical: Key) -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = physical
	event.pressed = true
	return event


static func pad(button: JoyButton) -> InputEventJoypadButton:
	var event: InputEventJoypadButton = InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = true
	event.device = -1
	return event
