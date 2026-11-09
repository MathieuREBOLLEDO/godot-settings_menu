extends TestCase

## Unitaires et intégration de Settings : valeurs, bornes, fichier, effets
## (bus audio, filtre d'image, images par seconde, métadonnées pour
## game_feel, zone morte), touches (changement, échange, retour, fichier),
## textes. Instance à part sur un fichier de test (settings_fixture.gd).

const Fixture = preload("res://addons/settings_menu/tests/settings_fixture.gd")
const InputEvents = preload("res://addons/settings_menu/input_events.gd")

var _fixture: Fixture


func before_each() -> void:
	_fixture = Fixture.new()
	_fixture.setup(get_tree())


func after_each() -> void:
	_fixture.teardown(get_tree())


func _settings(config: SettingsConfig = null) -> Node:
	return add_test_node(Fixture.settings(config))


# --- Valeurs ---

func test_defaults_without_file() -> void:
	var settings: Node = _settings()
	assert_eq(settings.get_value("audio/master"), 1.0)
	assert_eq(settings.get_value("display/brightness"), 1.0)
	assert_eq(settings.get_value("game/language"), "")
	assert_eq(settings.get_value("test/flag"), true, "custom bool option")
	assert_eq(settings.get_value("test/amount"), 0.5, "custom number option")
	assert_eq(settings.get_value("nothing/here", 7), 7, "fallback")


func test_set_value_clamps_and_signals() -> void:
	var settings: Node = _settings()
	var seen: Array = []
	settings.changed.connect(func(key: String, value: Variant) -> void: seen.append([key, value]))
	settings.set_value("audio/music", 3.0)
	assert_eq(settings.get_value("audio/music"), 1.0, "clamped to max")
	settings.set_value("audio/music", 0.4)
	assert_almost(float(settings.get_value("audio/music")), 0.4, 0.0001)
	assert_eq(seen.size(), 1, "no signal when the value does not change")
	settings.set_value("display/brightness", 0.1)
	assert_eq(settings.get_value("display/brightness"), 0.5, "clamped to min")


func test_bad_values_are_ignored() -> void:
	var settings: Node = _settings()
	settings.set_value("display/vsync", "yes")
	assert_eq(settings.get_value("display/vsync"), settings.get_default("display/vsync"), "wrong type")
	settings.set_value("display/window_mode", "maximized")
	assert_eq(settings.get_value("display/window_mode"), settings.get_default("display/window_mode"), "unknown choice")
	settings.set_value("nothing/here", 1.0)
	assert_null(settings.get_value("nothing/here"), "unknown key")


func test_reset_tab_restores_defaults() -> void:
	var settings: Node = _settings()
	settings.set_value("audio/master", 0.2)
	settings.set_value("display/contrast", 1.4)
	settings.reset_tab("audio")
	assert_eq(settings.get_value("audio/master"), 1.0)
	assert_eq(settings.get_value("display/contrast"), 1.4, "other tab untouched")


# --- Fichier ---

func test_save_and_load_round_trip() -> void:
	var settings: Node = _settings()
	settings.set_value("audio/music", 0.25)
	settings.set_value("display/max_fps", 60)
	settings.set_value("game/reduce_flashes", true)
	settings.save()
	var file: ConfigFile = ConfigFile.new()
	assert_eq(file.load(Fixture.FILE), OK, "file written")
	assert_false(file.has_section_key("audio", "master"), "untouched settings are not written")
	var reloaded: Node = _settings()
	assert_almost(float(reloaded.get_value("audio/music")), 0.25, 0.0001)
	assert_eq(reloaded.get_value("display/max_fps"), 60)
	assert_eq(reloaded.get_value("game/reduce_flashes"), true)


func test_unsaved_changes_saved_when_freed() -> void:
	var settings: Node = Fixture.settings()
	add_child(settings)
	settings.set_value("audio/music", 0.6)
	settings.free()
	assert_true(FileAccess.file_exists(Fixture.FILE), "saved on the way out (game closed)")


# Non-régression : les tests du jeu écrivaient le fichier du joueur en
# quittant (changements non enregistrés). load_file() efface les changements.
func test_load_file_drops_pending_changes() -> void:
	var settings: Node = Fixture.settings()
	add_child(settings)
	settings.set_value("audio/music", 0.6)
	settings.load_file()
	settings.free()
	assert_false(FileAccess.file_exists(Fixture.FILE), "nothing left to write")


func test_broken_file_gives_defaults() -> void:
	var file: FileAccess = FileAccess.open(Fixture.FILE, FileAccess.WRITE)
	file.store_string("[audio\nmusic = ???\n")
	file.close()
	expect_error("ConfigFile parse error")
	var settings: Node = _settings()
	assert_eq(settings.get_value("audio/music"), 1.0)


func test_out_of_range_file_values_are_fixed() -> void:
	var file: ConfigFile = ConfigFile.new()
	file.set_value("audio", "music", 9.0)
	file.set_value("display", "max_fps", 77)
	file.set_value("display", "vsync", "no")
	file.save(Fixture.FILE)
	var settings: Node = _settings()
	assert_eq(settings.get_value("audio/music"), 1.0, "clamped")
	assert_eq(settings.get_value("display/max_fps"), settings.get_default("display/max_fps"), "unknown choice")
	assert_eq(settings.get_value("display/vsync"), settings.get_default("display/vsync"), "wrong type")


# --- Effets ---

func test_volume_goes_to_the_bus() -> void:
	var settings: Node = _settings()
	var bus: int = AudioServer.get_bus_index(Fixture.BUS)
	settings.set_value("audio/music", 0.5)
	assert_almost(AudioServer.get_bus_volume_db(bus), linear_to_db(0.5), 0.01)
	assert_false(AudioServer.is_bus_mute(bus))
	settings.set_value("audio/music", 0.0)
	assert_true(AudioServer.is_bus_mute(bus), "0 mutes the bus")


func test_missing_bus_hides_its_slider() -> void:
	var settings: Node = _settings()
	var keys: Array = settings.options_for_tab("audio").map(func(option: Dictionary) -> String: return option["key"])
	assert_has(keys, "audio/music")
	assert_false(keys.has("audio/voice"), "no SettingsTestNoBus bus")
	assert_false(keys.has("audio/sfx"), "no bus named for sfx")


func test_brightness_filter_only_when_needed() -> void:
	var settings: Node = _settings()
	assert_false(settings.is_filter_active(), "neutral: no filter")
	settings.set_value("display/brightness", 1.2)
	assert_true(settings.is_filter_active())
	settings.set_value("display/brightness", 1.0)
	assert_false(settings.is_filter_active())
	settings.set_value("display/contrast", 0.8)
	assert_true(settings.is_filter_active(), "contrast alone")


func test_engine_settings_applied() -> void:
	var settings: Node = _settings()
	settings.set_value("display/max_fps", 30)
	assert_eq(Engine.max_fps, 30)
	settings.set_value("display/pixel_perfect", true)
	assert_eq(get_tree().root.content_scale_stretch, Window.CONTENT_SCALE_STRETCH_INTEGER)
	settings.set_value("game/screen_shake", 0.3)
	assert_almost(float(Engine.get_meta(&"settings_screen_shake")), 0.3, 0.0001, "read by game_feel")
	settings.set_value("game/reduce_flashes", true)
	assert_true(bool(Engine.get_meta(&"settings_reduce_flashes")))
	settings.set_value("game/language", "fr")
	assert_eq(TranslationServer.get_locale().get_slice("_", 0), "fr")


func test_deadzone_on_configured_actions() -> void:
	var settings: Node = _settings()
	assert_almost(float(settings.get_value("game/deadzone")), 0.5, 0.0001, "default read from the actions")
	settings.set_value("game/deadzone", 0.2)
	assert_almost(InputMap.action_get_deadzone(Fixture.JUMP), 0.2, 0.0001)
	assert_almost(InputMap.action_get_deadzone(Fixture.RUN), 0.2, 0.0001)


# --- Touches ---

func test_actions_skip_missing_ones() -> void:
	var settings: Node = _settings()
	assert_eq(settings.actions(), [Fixture.JUMP, Fixture.RUN] as Array[StringName])


func test_rebind_keyboard_keeps_pad() -> void:
	var settings: Node = _settings()
	var swapped: StringName = settings.rebind(Fixture.JUMP, InputEvents.KEYBOARD, Fixture.key(KEY_SPACE))
	assert_eq(swapped, &"")
	assert_true(InputEvents.same(settings.binding(Fixture.JUMP, InputEvents.KEYBOARD), Fixture.key(KEY_SPACE)))
	assert_true(InputEvents.same(settings.binding(Fixture.JUMP, InputEvents.PAD), Fixture.pad(JOY_BUTTON_A)), "pad untouched")
	assert_eq(InputMap.action_get_events(Fixture.JUMP).size(), 2, "replaced, not added")


func test_rebind_to_used_key_swaps() -> void:
	var settings: Node = _settings()
	var swapped: StringName = settings.rebind(Fixture.JUMP, InputEvents.KEYBOARD, Fixture.key(KEY_K))
	assert_eq(swapped, Fixture.RUN)
	assert_true(InputEvents.same(settings.binding(Fixture.JUMP, InputEvents.KEYBOARD), Fixture.key(KEY_K)))
	assert_true(InputEvents.same(settings.binding(Fixture.RUN, InputEvents.KEYBOARD), Fixture.key(KEY_J)), "run took the old key")


func test_rebind_rejects_wrong_slot() -> void:
	var settings: Node = _settings()
	settings.rebind(Fixture.JUMP, InputEvents.PAD, Fixture.key(KEY_L))
	assert_true(InputEvents.same(settings.binding(Fixture.JUMP, InputEvents.PAD), Fixture.pad(JOY_BUTTON_A)))


func test_rebind_is_seen_by_input() -> void:
	var settings: Node = _settings()
	settings.rebind(Fixture.JUMP, InputEvents.KEYBOARD, Fixture.key(KEY_L))
	var press: InputEventKey = InputEventKey.new()
	press.physical_keycode = KEY_L
	press.keycode = KEY_L
	press.pressed = true
	assert_true(press.is_action(Fixture.JUMP), "the new key triggers the action")
	var old: InputEventKey = InputEventKey.new()
	old.physical_keycode = KEY_J
	old.keycode = KEY_J
	old.pressed = true
	assert_false(old.is_action(Fixture.JUMP), "the old key no longer does")


func test_reset_bindings() -> void:
	var settings: Node = _settings()
	settings.rebind(Fixture.JUMP, InputEvents.KEYBOARD, Fixture.key(KEY_L))
	settings.rebind(Fixture.RUN, InputEvents.PAD, Fixture.pad(JOY_BUTTON_X))
	settings.reset_tab("controls")
	assert_true(InputEvents.same(settings.binding(Fixture.JUMP, InputEvents.KEYBOARD), Fixture.key(KEY_J)))
	assert_true(InputEvents.same(settings.binding(Fixture.RUN, InputEvents.PAD), Fixture.pad(JOY_BUTTON_B)))


func test_bindings_saved_and_loaded() -> void:
	var settings: Node = _settings()
	settings.rebind(Fixture.JUMP, InputEvents.PAD, Fixture.pad(JOY_BUTTON_Y))
	settings.save()
	var file: ConfigFile = ConfigFile.new()
	file.load(Fixture.FILE)
	assert_false(file.has_section_key("bindings", String(Fixture.RUN)), "unchanged action not written")
	settings.reset_bindings()
	var reloaded: Node = _settings()
	assert_true(InputEvents.same(reloaded.binding(Fixture.JUMP, InputEvents.PAD), Fixture.pad(JOY_BUTTON_Y)))
	assert_true(InputEvents.same(reloaded.binding(Fixture.JUMP, InputEvents.KEYBOARD), Fixture.key(KEY_J)), "keyboard default")


func test_bad_bindings_in_file_are_ignored() -> void:
	var file: ConfigFile = ConfigFile.new()
	file.set_value("bindings", String(Fixture.JUMP), {"keyboard": {"type": "joy_button", "button": 2}, "pad": "nope"})
	file.set_value("bindings", "unknown_action", {"keyboard": {"type": "key", "physical": int(KEY_Z)}})
	file.save(Fixture.FILE)
	var settings: Node = _settings()
	assert_true(InputEvents.same(settings.binding(Fixture.JUMP, InputEvents.KEYBOARD), Fixture.key(KEY_J)), "pad button refused on keyboard")
	assert_true(InputEvents.same(settings.binding(Fixture.JUMP, InputEvents.PAD), Fixture.pad(JOY_BUTTON_A)))


# --- Textes et options ---

func test_texts_lookup_order() -> void:
	var settings: Node = _settings()
	TranslationServer.set_locale("en")
	assert_eq(settings.text("SETTINGS_BACK"), "Back", "addon table")
	assert_eq(settings.action_label(Fixture.JUMP), "Jump", "game texts")
	assert_eq(settings.action_label(Fixture.RUN), "Test Settings Run", "fallback from the action name")
	assert_eq(settings.option_label("test/flag"), "Test flag")
	assert_eq(settings.option_label("test/amount"), "Amount", "fallback from the key")
	assert_eq(settings.text("SETTINGS_PRESS_KEY", {"action": "Jump"}).contains("Jump"), true, "arguments")
	TranslationServer.set_locale("fr")
	assert_eq(settings.text("SETTINGS_BACK"), "Retour")
	assert_eq(settings.action_label(Fixture.JUMP), "Sauter")
	assert_eq(settings.option_label("test/flag"), "Test flag", "falls back to English")


func test_every_option_has_an_english_text() -> void:
	var settings: Node = _settings()
	TranslationServer.set_locale("en")
	for tab: String in ["audio", "graphics", "game"]:
		for option: Dictionary in settings.options_for_tab(tab):
			var key: String = option["key"]
			if key.begins_with("test/"):
				continue
			assert_ne(settings.text(settings.text_key(key)), settings.text_key(key), "label of " + key)
			assert_ne(settings.option_help(key), "", "help of " + key)


func test_french_table_has_the_same_keys() -> void:
	var texts: Dictionary = preload("res://addons/settings_menu/settings_texts.gd").TEXTS
	for key: String in texts["en"]:
		if key.begins_with("SETTINGS_LANGUAGE_") or key == "SETTINGS_UNBOUND":
			continue
		assert_true((texts["fr"] as Dictionary).has(key), "fr has " + key)


func test_language_hidden_without_languages() -> void:
	var config: SettingsConfig = Fixture.config()
	config.languages = []
	var settings: Node = _settings(config)
	var keys: Array = settings.options_for_tab("game").map(func(option: Dictionary) -> String: return option["key"])
	assert_false(keys.has("game/language"))


func test_vibration_zero_is_silent() -> void:
	var settings: Node = _settings()
	settings.set_value("game/vibration", 0.0)
	settings.vibrate(0, 1.0, 1.0, 0.1)
	assert_eq(Input.get_joy_vibration_strength(0), Vector2.ZERO, "no rumble asked")
