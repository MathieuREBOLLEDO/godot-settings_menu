extends TestCase

## Intégration du menu Settings : onglets, réglages modifiés depuis les
## contrôles, changement de touche au clavier, fermeture par ui_cancel sans
## que l'appui passe au menu en dessous.

const Fixture = preload("res://addons/settings_menu/tests/settings_fixture.gd")
const InputEvents = preload("res://addons/settings_menu/input_events.gd")

var _fixture: Fixture
var _settings: Node
var _menu: Node


func before_each() -> void:
	_fixture = Fixture.new()
	_fixture.setup(get_tree())
	TranslationServer.set_locale("en")
	_settings = add_test_node(Fixture.settings())
	_menu = _settings.open_menu()
	await frames(2)


func after_each() -> void:
	if is_instance_valid(_menu):
		_menu.free()
	_fixture.teardown(get_tree())


func _press(event: InputEvent) -> void:
	get_viewport().push_input(event)


func _cancel() -> InputEventAction:
	var event: InputEventAction = InputEventAction.new()
	event.action = &"ui_cancel"
	event.pressed = true
	return event


func test_opens_on_controls_tab() -> void:
	assert_true(_settings.is_menu_open())
	assert_eq(_menu.current_tab, "controls", "first tab")
	assert_not_null(_menu.get_binding_button(Fixture.JUMP, InputEvents.KEYBOARD))
	assert_not_null(_menu.get_binding_button(Fixture.RUN, InputEvents.PAD))
	var focused: Control = get_viewport().gui_get_focus_owner()
	assert_not_null(focused, "something has the focus (pad navigation)")


func test_only_one_menu() -> void:
	assert_eq(_settings.open_menu(), _menu)


func test_slider_changes_setting() -> void:
	_menu.show_tab("audio")
	var slider: HSlider = _menu.get_option_control("audio/music") as HSlider
	if not assert_not_null(slider):
		return
	slider.value = 0.3
	assert_almost(float(_settings.get_value("audio/music")), 0.3, 0.0001)
	assert_null(_menu.get_option_control("audio/voice"), "no voice bus: no slider")


func test_toggle_and_choice_change_settings() -> void:
	_menu.show_tab("graphics")
	var toggle: Button = _menu.get_option_control("display/pixel_perfect") as Button
	var choice: Button = _menu.get_option_control("display/max_fps") as Button
	if not assert_not_null(toggle) or not assert_not_null(choice):
		return
	var before: bool = bool(_settings.get_value("display/pixel_perfect"))
	toggle.button_pressed = not before
	assert_eq(_settings.get_value("display/pixel_perfect"), not before)
	var fps: int = int(_settings.get_value("display/max_fps"))
	choice.step(1)
	assert_ne(int(_settings.get_value("display/max_fps")), fps, "next choice")


func test_value_changed_elsewhere_updates_the_control() -> void:
	_menu.show_tab("audio")
	_settings.set_value("audio/master", 0.6)
	var slider: HSlider = _menu.get_option_control("audio/master") as HSlider
	assert_almost(slider.value, 0.6, 0.0001)


func test_tab_steps_with_page_keys() -> void:
	var page_down: InputEventKey = InputEventKey.new()
	page_down.keycode = KEY_PAGEDOWN
	page_down.pressed = true
	_press(page_down)
	assert_eq(_menu.current_tab, "audio")
	var page_up: InputEventKey = InputEventKey.new()
	page_up.keycode = KEY_PAGEUP
	page_up.pressed = true
	_press(page_up)
	_press(page_up)
	assert_eq(_menu.current_tab, "game", "wraps around")


func test_rebind_from_the_menu() -> void:
	var button: Button = _menu.get_binding_button(Fixture.JUMP, InputEvents.KEYBOARD)
	button.pressed.emit()
	assert_true(_menu.is_listening())
	_press(Fixture.key(KEY_M))
	assert_false(_menu.is_listening())
	assert_true(InputEvents.same(_settings.binding(Fixture.JUMP, InputEvents.KEYBOARD), Fixture.key(KEY_M)))


func test_rebind_pad_ignores_keyboard() -> void:
	var button: Button = _menu.get_binding_button(Fixture.RUN, InputEvents.PAD)
	button.pressed.emit()
	_press(Fixture.key(KEY_M))
	assert_true(_menu.is_listening(), "still waiting for a pad button")
	_press(Fixture.pad(JOY_BUTTON_X))
	assert_false(_menu.is_listening())
	assert_true(InputEvents.same(_settings.binding(Fixture.RUN, InputEvents.PAD), Fixture.pad(JOY_BUTTON_X)))


func test_escape_cancels_rebind_without_closing() -> void:
	var button: Button = _menu.get_binding_button(Fixture.JUMP, InputEvents.KEYBOARD)
	button.pressed.emit()
	var escape: InputEventKey = InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.physical_keycode = KEY_ESCAPE
	escape.pressed = true
	_press(escape)
	assert_false(_menu.is_listening())
	assert_true(_settings.is_menu_open(), "menu stays open")
	assert_true(InputEvents.same(_settings.binding(Fixture.JUMP, InputEvents.KEYBOARD), Fixture.key(KEY_J)), "unchanged")


func test_ui_cancel_closes_and_is_consumed() -> void:
	var catcher: Node = add_test_node(CancelCatcher.new())
	var closed: Array = [false]
	_settings.menu_closed.connect(func() -> void: closed[0] = true)
	_press(_cancel())
	await frames(1)
	assert_false(_settings.is_menu_open())
	assert_true(closed[0], "menu_closed emitted")
	assert_eq(catcher.cancels, 0, "the menu below did not see ui_cancel")


func test_close_saves_changes() -> void:
	_settings.set_value("audio/music", 0.35)
	_menu.close()
	await frames(1)
	var file: ConfigFile = ConfigFile.new()
	assert_eq(file.load(Fixture.FILE), OK)
	assert_almost(float(file.get_value("audio", "music", 0.0)), 0.35, 0.0001)


func test_reset_button_resets_current_tab() -> void:
	_menu.show_tab("audio")
	_settings.set_value("audio/master", 0.1)
	(_menu.find_child("ResetButton", true, false) as Button).pressed.emit()
	assert_eq(_settings.get_value("audio/master"), 1.0)


func test_language_change_rebuilds_texts() -> void:
	_menu.show_tab("game")
	_settings.set_value("game/language", "fr")
	var back: Button = _menu.find_child("BackButton", true, false) as Button
	assert_eq(back.text, "Retour")
	assert_eq(_menu.current_tab, "game", "stays on the tab")


func test_empty_controls_tab_guides() -> void:
	_menu.free()
	var config: SettingsConfig = Fixture.config()
	config.actions = []
	var other: Node = add_test_node(Fixture.settings(config))
	_menu = other.open_menu()
	await frames(1)
	assert_eq(_menu.current_tab, "controls")
	assert_null(_menu.get_binding_button(Fixture.JUMP, InputEvents.KEYBOARD))


## Menu en dessous (comme la pause) : compte les ui_cancel qui lui arrivent.
class CancelCatcher:
	extends Node
	var cancels: int = 0

	func _unhandled_input(event: InputEvent) -> void:
		if event.is_action_pressed("ui_cancel"):
			cancels += 1
