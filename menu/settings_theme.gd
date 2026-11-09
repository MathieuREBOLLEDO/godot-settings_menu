extends RefCounted

## Thème du menu Settings, construit depuis les couleurs, polices et tailles
## du SettingsConfig du jeu (seul endroit où changer l'apparence ; ou
## SettingsConfig.theme_override pour un thème complet).
## Variantes : SettingsTab (onglet), SettingsPrimary (bouton principal),
## SettingsTitle, SettingsOverline, SettingsHelp, SettingsValue (Label),
## SettingsCaption (en-tête de colonne), SettingsKey (capsule de touche).

const TAB: StringName = &"SettingsTab"
const PRIMARY: StringName = &"SettingsPrimary"
const TITLE: StringName = &"SettingsTitle"
const OVERLINE: StringName = &"SettingsOverline"
const HELP: StringName = &"SettingsHelp"
const VALUE: StringName = &"SettingsValue"
const CAPTION: StringName = &"SettingsCaption"
const KEY: StringName = &"SettingsKey"


static func build(config: SettingsConfig) -> Theme:
	if config.theme_override != null:
		return config.theme_override
	var theme: Theme = Theme.new()
	if config.font != null:
		theme.default_font = config.font
	theme.default_font_size = config.font_size
	var radius: int = config.corner_radius

	# Panneau principal : ombre portée, filet.
	var panel: StyleBoxFlat = _box(config.color_panel, radius + 2, config.color_line, 1)
	panel.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	panel.shadow_size = 24
	panel.shadow_offset = Vector2(0.0, 10.0)
	_margins(panel, 28, 22)
	theme.set_stylebox("panel", "PanelContainer", panel)

	# Boutons.
	theme.set_stylebox("normal", "Button", _margins(_box(config.color_raised, radius, config.color_line, 1), 14, 7))
	theme.set_stylebox("hover", "Button", _margins(_box(config.color_raised.lightened(0.08), radius, config.color_accent, 1), 14, 7))
	theme.set_stylebox("pressed", "Button", _margins(_box(config.color_accent, radius, config.color_accent, 1), 14, 7))
	theme.set_stylebox("hover_pressed", "Button", _margins(_box(config.color_accent.lightened(0.1), radius, config.color_accent, 1), 14, 7))
	theme.set_stylebox("disabled", "Button", _margins(_box(config.color_panel, radius, config.color_line, 1), 14, 7))
	var focus: StyleBoxFlat = _box(Color(0.0, 0.0, 0.0, 0.0), radius + 1, config.color_accent, 2)
	focus.expand_margin_left = 3.0
	focus.expand_margin_right = 3.0
	focus.expand_margin_top = 3.0
	focus.expand_margin_bottom = 3.0
	theme.set_stylebox("focus", "Button", focus)
	theme.set_color("font_color", "Button", config.color_text)
	theme.set_color("font_hover_color", "Button", config.color_text)
	theme.set_color("font_focus_color", "Button", config.color_text)
	theme.set_color("font_pressed_color", "Button", config.color_on_accent)
	theme.set_color("font_hover_pressed_color", "Button", config.color_on_accent)
	theme.set_color("font_disabled_color", "Button", config.color_text_dim)
	theme.set_constant("icon_max_width", "Button", config.icon_size)
	theme.set_constant("h_separation", "Button", 8)

	# Onglets : texte estompé, souligné dans l'accent quand choisi.
	theme.set_type_variation(TAB, "Button")
	var tab_normal: StyleBoxFlat = _margins(_box(Color(0.0, 0.0, 0.0, 0.0), 0, Color(0.0, 0.0, 0.0, 0.0), 0), 12, 8)
	var tab_on: StyleBoxFlat = _margins(_box(Color(0.0, 0.0, 0.0, 0.0), 0, config.color_accent, 0), 12, 8)
	tab_on.border_width_bottom = 3
	var tab_hover: StyleBoxFlat = _margins(_box(Color(0.0, 0.0, 0.0, 0.0), 0, config.color_line, 0), 12, 8)
	tab_hover.border_width_bottom = 3
	theme.set_stylebox("normal", TAB, tab_normal)
	theme.set_stylebox("hover", TAB, tab_hover)
	theme.set_stylebox("pressed", TAB, tab_on)
	theme.set_stylebox("hover_pressed", TAB, tab_on)
	theme.set_color("font_color", TAB, config.color_text_dim)
	theme.set_color("font_hover_color", TAB, config.color_text)
	theme.set_color("font_pressed_color", TAB, config.color_text)
	theme.set_color("font_hover_pressed_color", TAB, config.color_text)
	theme.set_color("font_focus_color", TAB, config.color_text)

	# Bouton principal (un seul par écran).
	theme.set_type_variation(PRIMARY, "Button")
	theme.set_stylebox("normal", PRIMARY, _margins(_box(config.color_accent, radius, config.color_accent, 1), 18, 7))
	theme.set_stylebox("hover", PRIMARY, _margins(_box(config.color_accent.lightened(0.12), radius, config.color_accent, 1), 18, 7))
	theme.set_stylebox("pressed", PRIMARY, _margins(_box(config.color_accent.darkened(0.15), radius, config.color_accent, 1), 18, 7))
	for state: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		theme.set_color(state, PRIMARY, config.color_on_accent)

	# Textes.
	theme.set_color("font_color", "Label", config.color_text)
	theme.set_type_variation(TITLE, "Label")
	theme.set_font_size("font_size", TITLE, config.title_size)
	theme.set_type_variation(OVERLINE, "Label")
	theme.set_color("font_color", OVERLINE, config.color_accent)
	theme.set_font_size("font_size", OVERLINE, maxi(config.font_size - 5, 10))
	theme.set_type_variation(HELP, "Label")
	theme.set_color("font_color", HELP, config.color_text_dim)
	theme.set_font_size("font_size", HELP, maxi(config.font_size - 3, 10))
	theme.set_type_variation(CAPTION, "Label")
	theme.set_color("font_color", CAPTION, config.color_text_dim)
	theme.set_font_size("font_size", CAPTION, maxi(config.font_size - 4, 10))
	theme.set_type_variation(VALUE, "Label")
	theme.set_color("font_color", VALUE, config.color_text)
	if config.font_mono != null:
		theme.set_font("font", VALUE, config.font_mono)
	theme.set_font_size("font_size", VALUE, maxi(config.font_size - 2, 10))
	theme.set_type_variation(KEY, "Label")
	theme.set_color("font_color", KEY, config.color_panel)
	theme.set_font_size("font_size", KEY, maxi(config.font_size - 4, 10))
	theme.set_stylebox("normal", KEY, _margins(_box(config.color_text, maxi(radius - 1, 2), config.color_text, 0), 6, 1))

	# Curseurs.
	var track: StyleBoxFlat = _box(config.color_raised, 2, config.color_line, 1)
	track.content_margin_top = 3.0
	track.content_margin_bottom = 3.0
	theme.set_stylebox("slider", "HSlider", track)
	var filled: StyleBoxFlat = _box(config.color_accent, 2, config.color_accent, 0)
	filled.content_margin_top = 3.0
	filled.content_margin_bottom = 3.0
	theme.set_stylebox("grabber_area", "HSlider", filled)
	theme.set_stylebox("grabber_area_highlight", "HSlider", filled)
	theme.set_icon("grabber", "HSlider", _square(14, config.color_text))
	theme.set_icon("grabber_highlight", "HSlider", _square(14, config.color_accent.lightened(0.3)))
	theme.set_icon("grabber_disabled", "HSlider", _square(14, config.color_text_dim))
	theme.set_stylebox("focus", "HSlider", focus)

	# Barre de défilement fine.
	theme.set_stylebox("scroll", "VScrollBar", _box(Color(0.0, 0.0, 0.0, 0.0), 0, Color(0.0, 0.0, 0.0, 0.0), 0))
	for state: String in ["grabber", "grabber_highlight", "grabber_pressed"]:
		var grabber: StyleBoxFlat = _box(config.color_line, 3, config.color_line, 0)
		grabber.content_margin_left = 3.0
		grabber.content_margin_right = 3.0
		theme.set_stylebox(state, "VScrollBar", grabber)
	return theme


static func _box(color: Color, radius: int, border: Color, border_width: int) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	box.border_color = border
	box.set_border_width_all(border_width)
	box.anti_aliasing = false
	return box


static func _margins(box: StyleBoxFlat, horizontal: int, vertical: int) -> StyleBoxFlat:
	box.content_margin_left = horizontal
	box.content_margin_right = horizontal
	box.content_margin_top = vertical
	box.content_margin_bottom = vertical
	return box


static func _square(size: int, color: Color) -> ImageTexture:
	var image: Image = Image.create(size, size, false, Image.FORMAT_RGBA8)
	image.fill(color)
	return ImageTexture.create_from_image(image)
