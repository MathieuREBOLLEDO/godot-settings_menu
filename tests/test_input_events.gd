extends TestCase

## Unitaires : InputEvents (place d'une touche, fichier, noms et icônes).

const InputEvents = preload("res://addons/settings_menu/input_events.gd")


func _key(physical: Key) -> InputEventKey:
	var key: InputEventKey = InputEventKey.new()
	key.physical_keycode = physical
	key.pressed = true
	return key


func _pad(button: JoyButton) -> InputEventJoypadButton:
	var event: InputEventJoypadButton = InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = true
	return event


func _axis(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var event: InputEventJoypadMotion = InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	return event


func test_slot_of_each_device() -> void:
	assert_eq(InputEvents.slot_of(_key(KEY_A)), InputEvents.KEYBOARD)
	var mouse: InputEventMouseButton = InputEventMouseButton.new()
	assert_eq(InputEvents.slot_of(mouse), InputEvents.KEYBOARD, "mouse goes with the keyboard")
	assert_eq(InputEvents.slot_of(_pad(JOY_BUTTON_A)), InputEvents.PAD)
	assert_eq(InputEvents.slot_of(_axis(JOY_AXIS_LEFT_X, 1.0)), InputEvents.PAD)
	assert_eq(InputEvents.slot_of(InputEventMouseMotion.new()), "", "motion is not a binding")


func test_dict_round_trip() -> void:
	var mouse: InputEventMouseButton = InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_RIGHT
	for event: InputEvent in [_key(KEY_SPACE), mouse, _pad(JOY_BUTTON_Y), _axis(JOY_AXIS_TRIGGER_RIGHT, 1.0), _axis(JOY_AXIS_LEFT_X, -1.0)]:
		var back: InputEvent = InputEvents.from_dict(InputEvents.to_dict(event))
		if not assert_not_null(back, "read back: %s" % event):
			continue
		assert_true(InputEvents.same(event, back), "same binding: %s" % event)
		if not back is InputEventJoypadMotion: # un axe poussé compte comme appuyé
			assert_false(back.is_pressed(), "stored without pressed state")


func test_key_kept_by_physical_position() -> void:
	var key: InputEventKey = InputEventKey.new()
	key.keycode = KEY_Q
	key.physical_keycode = KEY_A
	assert_eq(InputEvents.to_dict(key)["physical"], int(KEY_A), "physical wins")
	var only_keycode: InputEventKey = InputEventKey.new()
	only_keycode.keycode = KEY_W
	assert_eq(InputEvents.to_dict(only_keycode)["physical"], int(KEY_W), "keycode when no physical")


func test_joypad_events_listen_to_every_device() -> void:
	var event: InputEvent = InputEvents.clean(_pad(JOY_BUTTON_B))
	assert_eq(event.device, -1)


func test_from_dict_rejects_bad_data() -> void:
	assert_null(InputEvents.from_dict({}))
	assert_null(InputEvents.from_dict({"type": "key", "physical": 0}))
	assert_null(InputEvents.from_dict({"type": "joy_button", "button": 999}))
	assert_null(InputEvents.from_dict({"type": "joy_axis", "axis": -1}))
	assert_null(InputEvents.from_dict({"type": "mouse"}))
	assert_null(InputEvents.from_dict({"type": "unknown"}))


func test_same_needs_two_events() -> void:
	assert_false(InputEvents.same(null, _key(KEY_A)))
	assert_false(InputEvents.same(_key(KEY_A), _key(KEY_B)))
	assert_false(InputEvents.same(_axis(JOY_AXIS_LEFT_X, 1.0), _axis(JOY_AXIS_LEFT_X, -1.0)), "direction counts")


func test_labels_follow_pad_style() -> void:
	assert_eq(InputEvents.label(_pad(JOY_BUTTON_A), InputEvents.XBOX), "A")
	assert_eq(InputEvents.label(_pad(JOY_BUTTON_A), InputEvents.PS), "Cross")
	assert_eq(InputEvents.label(_axis(JOY_AXIS_TRIGGER_LEFT, 1.0), InputEvents.XBOX), "LT")
	assert_eq(InputEvents.label(_axis(JOY_AXIS_TRIGGER_LEFT, 1.0), InputEvents.PS), "L2")
	assert_eq(InputEvents.label(_axis(JOY_AXIS_LEFT_X, -1.0)), "L stick ←")
	assert_eq(InputEvents.label(_key(KEY_LEFT)), "←", "short name")


func test_icon_names() -> void:
	assert_eq(InputEvents.icon_name(_pad(JOY_BUTTON_B), InputEvents.XBOX), "xbox_b")
	assert_eq(InputEvents.icon_name(_pad(JOY_BUTTON_B), InputEvents.PS), "ps_circle")
	assert_eq(InputEvents.icon_name(_pad(JOY_BUTTON_DPAD_UP)), "pad_dpad_up")
	assert_eq(InputEvents.icon_name(_axis(JOY_AXIS_RIGHT_Y, 1.0)), "pad_right_stick")
	assert_eq(InputEvents.icon_name(_key(KEY_SPACE)), "key_Space")
	var wheel: InputEventMouseButton = InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	assert_eq(InputEvents.icon_name(wheel), "mouse_wheel")


func test_pad_style_from_name() -> void:
	assert_eq(InputEvents.pad_style_of("Xbox Series Controller"), InputEvents.XBOX)
	assert_eq(InputEvents.pad_style_of("DualSense Wireless Controller"), InputEvents.PS)
	assert_eq(InputEvents.pad_style_of("PS4 Controller"), InputEvents.PS)
	assert_eq(InputEvents.pad_style_of("", InputEvents.PS), InputEvents.PS, "fallback without a pad")


func test_capturable_inputs() -> void:
	assert_true(InputEvents.is_capturable(_key(KEY_K), InputEvents.KEYBOARD))
	assert_false(InputEvents.is_capturable(_key(KEY_K), InputEvents.PAD), "wrong slot")
	var echo: InputEventKey = _key(KEY_K)
	echo.echo = true
	assert_false(InputEvents.is_capturable(echo, InputEvents.KEYBOARD), "echo")
	var released: InputEventKey = _key(KEY_K)
	released.pressed = false
	assert_false(InputEvents.is_capturable(released, InputEvents.KEYBOARD), "release")
	assert_false(InputEvents.is_capturable(_axis(JOY_AXIS_LEFT_X, 0.2), InputEvents.PAD), "stick drift")
	assert_true(InputEvents.is_capturable(_axis(JOY_AXIS_LEFT_X, -0.9), InputEvents.PAD), "stick pushed")


func test_binding_reads_first_event_of_the_slot() -> void:
	var action: StringName = &"test_input_events_action"
	InputMap.add_action(action)
	InputMap.action_add_event(action, _pad(JOY_BUTTON_X))
	InputMap.action_add_event(action, _key(KEY_J))
	InputMap.action_add_event(action, _key(KEY_K))
	assert_true(InputEvents.same(InputEvents.binding(action, InputEvents.KEYBOARD), _key(KEY_J)))
	assert_true(InputEvents.same(InputEvents.binding(action, InputEvents.PAD), _pad(JOY_BUTTON_X)))
	assert_null(InputEvents.binding(&"test_missing_action", InputEvents.PAD))
	InputMap.erase_action(action)
