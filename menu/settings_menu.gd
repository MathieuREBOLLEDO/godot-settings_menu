extends CanvasLayer

## Menu Settings : en-tête (titre, onglets), corps (réglages de l'onglet),
## pied (aide du réglage sous le focus, Réinitialiser, Retour). Construit
## depuis Settings (réglages, textes) et son SettingsConfig (apparence).
## Ouvert par Settings.open_menu() ; se ferme avec Retour ou ui_cancel, sans
## que l'appui atteigne le menu en dessous (pause).
## Onglets : clic, ou LB / RB (L1 / R1) et Page précédente / suivante.
## Changer une touche : la choisir, appuyer sur la nouvelle ; Échap annule.

const InputEvents = preload("res://addons/settings_menu/input_events.gd")
const SettingsTheme = preload("res://addons/settings_menu/menu/settings_theme.gd")
const MenuBackground = preload("res://addons/settings_menu/menu/menu_background.gd")
const ChoiceButton = preload("res://addons/settings_menu/menu/choice_button.gd")
const BindingButton = preload("res://addons/settings_menu/menu/binding_button.gd")

const PANEL_SIZE: Vector2 = Vector2(860.0, 580.0)
const LABEL_WIDTH: float = 300.0
const CONTROL_WIDTH: float = 320.0
const BINDING_WIDTH: float = 230.0
const ROW_HEIGHT: float = 40.0
const LISTEN_TIMEOUT: float = 6.0
const CASCADE_DELAY: float = 0.025

## Autoload Settings (les tests en donnent un autre avant l'ajout à l'arbre).
var settings: Node = null
## Onglet affiché (nom : controls, audio, graphics, game).
var current_tab: String = ""

var _config: SettingsConfig
var _root: Control
var _title: Label
var _overline: Label
var _tabs_box: HBoxContainer
var _tab_buttons: Dictionary = {} # nom -> Button
var _page: VBoxContainer
var _scroll: ScrollContainer
var _help: Label
var _reset_button: Button
var _back_button: Button
var _listening: BindingButton = null
var _listen_timer: Timer
var _controls: Dictionary = {} # clé du réglage -> Control


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	if settings == null:
		settings = get_node("/root/Settings")
	_config = settings.config
	_listen_timer = Timer.new()
	_listen_timer.one_shot = true
	_listen_timer.timeout.connect(_stop_listening)
	add_child(_listen_timer)
	_build()
	settings.changed.connect(_on_setting_changed)
	settings.bindings_changed.connect(_refresh_bindings)
	var tabs: PackedStringArray = _tabs()
	if not tabs.is_empty():
		show_tab(tabs[0], true)


## Ferme le menu.
func close() -> void:
	_stop_listening()
	queue_free()


## Affiche l'onglet [param tab] ; [param focus] : donne le focus à son
## premier réglage.
func show_tab(tab: String, focus: bool = false) -> void:
	if not _tab_buttons.has(tab):
		return
	_stop_listening()
	current_tab = tab
	for name: String in _tab_buttons:
		(_tab_buttons[name] as Button).set_pressed_no_signal(name == tab)
	for child: Node in _page.get_children():
		_page.remove_child(child)
		child.queue_free()
	_controls.clear()
	match tab:
		"controls":
			_build_controls_page()
		_:
			_build_options_page(tab)
	_reset_button.tooltip_text = settings.text("SETTINGS_RESET_HELP")
	_set_help(_default_help())
	_scroll.scroll_vertical = 0
	_cascade()
	if focus:
		_focus_first()


## Contrôle du réglage [param key] dans l'onglet affiché (tests), ou null.
func get_option_control(key: String) -> Control:
	return _controls.get(key, null)


## Bouton de la touche de [param action] à la place [param slot] (tests).
func get_binding_button(action: StringName, slot: String) -> Button:
	return _controls.get("%s:%s" % [action, slot], null)


func is_listening() -> bool:
	return _listening != null


# --- Entrées ---

func _input(event: InputEvent) -> void:
	if _listening != null:
		_capture(event)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
	elif _is_tab_step(event, -1):
		get_viewport().set_input_as_handled()
		_step_tab(-1)
	elif _is_tab_step(event, 1):
		get_viewport().set_input_as_handled()
		_step_tab(1)


func _is_tab_step(event: InputEvent, direction: int) -> bool:
	if event is InputEventJoypadButton and event.is_pressed():
		var button: JoyButton = (event as InputEventJoypadButton).button_index
		return button == (JOY_BUTTON_LEFT_SHOULDER if direction < 0 else JOY_BUTTON_RIGHT_SHOULDER)
	if event is InputEventKey and event.is_pressed() and not event.is_echo():
		var key: Key = (event as InputEventKey).keycode
		return key == (KEY_PAGEUP if direction < 0 else KEY_PAGEDOWN)
	return false


func _step_tab(direction: int) -> void:
	var tabs: PackedStringArray = _tabs()
	if tabs.is_empty():
		return
	var index: int = maxi(tabs.find(current_tab), 0)
	show_tab(tabs[posmod(index + direction, tabs.size())], true)


func _capture(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key != null and key.is_pressed() and (key.keycode == KEY_ESCAPE or key.physical_keycode == KEY_ESCAPE):
		_stop_listening()
		return
	var button: BindingButton = _listening
	if not InputEvents.is_capturable(event, button.slot):
		return
	var action: StringName = button.action
	var swapped: StringName = settings.rebind(action, button.slot, event)
	_stop_listening()
	if swapped != &"":
		_set_help(settings.text("SETTINGS_SWAPPED", {
			"key": InputEvents.label(event, settings.pad_style()),
			"other": settings.action_label(swapped),
		}), _config.color_good)
	button.grab_focus()


func _start_listening(button: BindingButton) -> void:
	_stop_listening()
	_listening = button
	button.listening = true
	var key: String = "SETTINGS_PRESS_KEY" if button.slot == InputEvents.KEYBOARD else "SETTINGS_PRESS_BUTTON"
	_set_help(settings.text(key, {"action": settings.action_label(button.action)}), _config.color_accent)
	_listen_timer.start(LISTEN_TIMEOUT)


func _stop_listening() -> void:
	if _listening == null:
		return
	var button: BindingButton = _listening
	_listening = null
	_listen_timer.stop()
	if is_instance_valid(button):
		button.listening = false
	_refresh_bindings()
	_set_help(_default_help())


# --- Construction ---

func _tabs() -> PackedStringArray:
	var result: PackedStringArray = []
	for tab: String in _config.tabs:
		if tab == "controls" or not settings.options_for_tab(tab).is_empty():
			result.append(tab)
	return result


func _build() -> void:
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.theme = SettingsTheme.build(_config)
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_root)
	var background: Control = MenuBackground.new()
	background.name = "Background"
	background.color_background = _config.color_background
	background.color_pattern = _config.color_pattern
	_root.add_child(background)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "Panel"
	var viewport_size: Vector2 = _root.get_viewport_rect().size
	panel.custom_minimum_size = PANEL_SIZE.min(viewport_size - Vector2(32.0, 32.0))
	center.add_child(panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	panel.add_child(column)

	# En-tête : surtitre, titre, onglets.
	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 18)
	column.add_child(header)
	var titles: VBoxContainer = VBoxContainer.new()
	titles.add_theme_constant_override("separation", -2)
	header.add_child(titles)
	_overline = _label("", SettingsTheme.OVERLINE)
	titles.add_child(_overline)
	_title = _label("", SettingsTheme.TITLE)
	titles.add_child(_title)
	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	_tabs_box = HBoxContainer.new()
	_tabs_box.alignment = BoxContainer.ALIGNMENT_END
	_tabs_box.size_flags_vertical = Control.SIZE_SHRINK_END
	_tabs_box.add_theme_constant_override("separation", 4)
	header.add_child(_tabs_box)
	column.add_child(_line())

	# Corps.
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	column.add_child(_scroll)
	_page = VBoxContainer.new()
	_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_page.add_theme_constant_override("separation", 10)
	_scroll.add_child(_page)
	column.add_child(_line())

	# Pied : aide, Réinitialiser, Retour (principal).
	var footer: HBoxContainer = HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	column.add_child(footer)
	_help = _label("", SettingsTheme.HELP)
	_help.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_help.custom_minimum_size.y = 44.0
	_help.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	footer.add_child(_help)
	_reset_button = Button.new()
	_reset_button.name = "ResetButton"
	_reset_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_reset_button.pressed.connect(_on_reset)
	_reset_button.mouse_entered.connect(func() -> void: _set_help(settings.text("SETTINGS_RESET_HELP")))
	_reset_button.focus_entered.connect(func() -> void: _set_help(settings.text("SETTINGS_RESET_HELP")))
	footer.add_child(_reset_button)
	_back_button = Button.new()
	_back_button.name = "BackButton"
	_back_button.theme_type_variation = SettingsTheme.PRIMARY
	_back_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_back_button.pressed.connect(close)
	footer.add_child(_back_button)
	_build_texts()


# Textes qui dépendent de la langue (reconstruits quand elle change).
func _build_texts() -> void:
	_overline.text = settings.text("SETTINGS_SUBTITLE").to_upper()
	_title.text = settings.text("SETTINGS_TITLE")
	_reset_button.text = settings.text("SETTINGS_RESET")
	_back_button.text = settings.text("SETTINGS_BACK")
	for child: Node in _tabs_box.get_children():
		_tabs_box.remove_child(child)
		child.queue_free()
	_tab_buttons.clear()
	var group: ButtonGroup = ButtonGroup.new()
	var pad_connected: bool = not Input.get_connected_joypads().is_empty()
	if pad_connected:
		_tabs_box.add_child(_pad_hint(-1))
	for tab: String in _tabs():
		var button: Button = Button.new()
		button.name = "Tab_" + tab
		button.toggle_mode = true
		button.button_group = group
		button.theme_type_variation = SettingsTheme.TAB
		button.text = settings.text("SETTINGS_TAB_" + tab.to_upper(), {}, tab.capitalize())
		button.pressed.connect(show_tab.bind(tab))
		_tabs_box.add_child(button)
		_tab_buttons[tab] = button
	if pad_connected:
		_tabs_box.add_child(_pad_hint(1))


func _pad_hint(direction: int) -> Control:
	var style: String = settings.pad_style()
	var names: Array[String] = ["xbox_lb", "xbox_rb"] if style == InputEvents.XBOX else ["ps_l1", "ps_r1"]
	var icon_name: String = names[0] if direction < 0 else names[1]
	var texture: Texture2D = _config.icons.get_icon(icon_name) if _config.icons != null else null
	if texture != null:
		var rect: TextureRect = TextureRect.new()
		rect.texture = texture
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		rect.custom_minimum_size = Vector2(_config.icon_size, _config.icon_size) * 0.8
		rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		rect.modulate = _config.color_text_dim
		return rect
	var label: Label = _label(("LB" if direction < 0 else "RB") if style == InputEvents.XBOX else ("L1" if direction < 0 else "R1"), SettingsTheme.KEY)
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return label


func _build_options_page(tab: String) -> void:
	for option: Dictionary in settings.options_for_tab(tab):
		var key: String = option["key"]
		var control: Control = null
		match option["kind"]:
			"slider":
				control = _slider(option)
			"toggle":
				control = _toggle(option)
			"choice":
				control = _choice(option)
		if control != null:
			_page.add_child(_row(settings.option_label(key), control, settings.option_help(key)))


func _build_controls_page() -> void:
	var actions: Array[StringName] = settings.actions()
	if actions.is_empty():
		var empty: Label = _label(settings.text("SETTINGS_EMPTY_CONTROLS"), SettingsTheme.HELP)
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_page.add_child(empty)
		return
	var grid: GridContainer = GridContainer.new()
	grid.name = "Bindings"
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 8)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_page.add_child(grid)
	var action_caption: Label = _label(settings.text("SETTINGS_ACTION").to_upper(), SettingsTheme.CAPTION)
	action_caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(action_caption)
	for caption: String in ["SETTINGS_KEYBOARD", "SETTINGS_PAD"]:
		var label: Label = _label(settings.text(caption).to_upper(), SettingsTheme.CAPTION)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.custom_minimum_size.x = BINDING_WIDTH
		grid.add_child(label)
	var help: String = settings.text("SETTINGS_REBIND_HELP")
	for action: StringName in actions:
		var name_label: Label = _label(settings.action_label(action))
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(name_label)
		for slot: String in [InputEvents.KEYBOARD, InputEvents.PAD]:
			var button: BindingButton = BindingButton.new()
			button.name = "%s_%s" % [action, slot]
			button.action = action
			button.slot = slot
			# Hauteur des icônes à leur taille réglée (pixel art net).
			button.custom_minimum_size = Vector2(BINDING_WIDTH, _config.icon_size + 14.0)
			button.pressed.connect(_start_listening.bind(button))
			_watch_help(button, help)
			grid.add_child(button)
			_controls["%s:%s" % [action, slot]] = button
	_refresh_bindings()


func _refresh_bindings() -> void:
	if current_tab != "controls":
		return
	var style: String = settings.pad_style()
	var unbound: String = settings.text("SETTINGS_UNBOUND")
	for key: String in _controls:
		var button: BindingButton = _controls[key] as BindingButton
		if button != null and button != _listening:
			button.refresh(_config.icons, style, unbound)


func _row(text: String, control: Control, help: String) -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.custom_minimum_size.y = ROW_HEIGHT
	var label: Label = _label(text)
	label.custom_minimum_size.x = LABEL_WIDTH
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	control.custom_minimum_size.x = maxf(control.custom_minimum_size.x, CONTROL_WIDTH)
	row.add_child(control)
	var focus_target: Control = control.get_meta("focus_target", control)
	_watch_help(focus_target, help)
	row.mouse_entered.connect(_set_help.bind(help))
	return row


func _slider(option: Dictionary) -> Control:
	var key: String = option["key"]
	var box: HBoxContainer = HBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	var slider: HSlider = HSlider.new()
	slider.name = "Slider"
	slider.min_value = option["min"]
	slider.max_value = option["max"]
	slider.step = option["step"]
	slider.value = float(settings.get_value(key))
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.add_child(slider)
	var value: Label = _label(_percent(slider.value), SettingsTheme.VALUE)
	value.custom_minimum_size.x = 64.0
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(value)
	slider.value_changed.connect(func(new_value: float) -> void:
		value.text = _percent(new_value)
		settings.set_value(key, new_value))
	box.set_meta("focus_target", slider)
	_controls[key] = slider
	return box


func _toggle(option: Dictionary) -> Control:
	var key: String = option["key"]
	var button: Button = Button.new()
	button.toggle_mode = true
	button.button_pressed = bool(settings.get_value(key))
	button.text = _on_off(button.button_pressed)
	button.toggled.connect(func(pressed: bool) -> void:
		button.text = _on_off(pressed)
		settings.set_value(key, pressed))
	_controls[key] = button
	return button


func _choice(option: Dictionary) -> Control:
	var key: String = option["key"]
	var button: ChoiceButton = ChoiceButton.new()
	var choices: Array = []
	for choice: Array in option["choices"]:
		choices.append([choice[0], settings.text(str(choice[1]), {}, str(choice[1]))])
	button.choices = choices
	button.set_value(settings.get_value(key))
	button.value_changed.connect(func(value: Variant) -> void: settings.set_value(key, value))
	_controls[key] = button
	return button


func _on_setting_changed(key: String, value: Variant) -> void:
	if key == "game/language":
		var tab: String = current_tab
		_build_texts()
		show_tab(tab)
		var control: Control = _controls.get(key, null)
		if control != null:
			control.grab_focus()
		return
	var control: Control = _controls.get(key, null)
	if control is HSlider:
		(control as HSlider).set_value_no_signal(float(value))
	elif control is Button and (control as Button).toggle_mode:
		(control as Button).set_pressed_no_signal(bool(value))
		(control as Button).text = _on_off(bool(value))
	elif control != null and control.has_method("set_value"):
		control.call("set_value", value)


func _on_reset() -> void:
	settings.reset_tab(current_tab)
	show_tab(current_tab)
	_reset_button.grab_focus()


# --- Petits outils ---

func _focus_first() -> void:
	for key: String in _controls:
		var control: Control = _controls[key]
		if is_instance_valid(control) and control.focus_mode != Control.FOCUS_NONE:
			control.grab_focus()
			return
	_back_button.grab_focus()


func _watch_help(control: Control, help: String) -> void:
	control.focus_entered.connect(_set_help.bind(help))
	control.mouse_entered.connect(_set_help.bind(help))


func _default_help() -> String:
	return settings.text("SETTINGS_REBIND_HELP") if current_tab == "controls" else ""


func _set_help(text: String, color: Color = Color(0.0, 0.0, 0.0, 0.0)) -> void:
	if _listening != null and color.a == 0.0:
		return
	_help.text = text
	if color.a > 0.0:
		_help.add_theme_color_override("font_color", color)
	else:
		_help.remove_theme_color_override("font_color")


# Apparition en cascade des lignes de l'onglet.
func _cascade() -> void:
	var delay: float = 0.0
	for child: Node in _page.get_children():
		var item: CanvasItem = child as CanvasItem
		if item == null:
			continue
		item.modulate.a = 0.0
		var tween: Tween = create_tween()
		tween.tween_interval(delay)
		tween.tween_property(item, "modulate:a", 1.0, 0.18)
		delay += CASCADE_DELAY


func _label(text: String, variation: StringName = &"") -> Label:
	var label: Label = Label.new()
	label.text = text
	if variation != &"":
		label.theme_type_variation = variation
	return label


func _line() -> ColorRect:
	var line: ColorRect = ColorRect.new()
	line.color = _config.color_line
	line.custom_minimum_size.y = 1.0
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


func _on_off(value: bool) -> String:
	return settings.text("SETTINGS_ON") if value else settings.text("SETTINGS_OFF")


static func _percent(value: float) -> String:
	return "%d%%" % roundi(value * 100.0)
