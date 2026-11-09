extends Control

## Fond du menu Settings : voile sur le jeu, fines lignes en biais et
## vignettage (couleurs du SettingsConfig). Bloque la souris.

const LINE_GAP: float = 14.0

var color_background: Color = Color(0.0, 0.0, 0.0, 0.8)
var color_pattern: Color = Color(1.0, 1.0, 1.0, 0.035)
var _vignette: GradientTexture2D = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var gradient: Gradient = Gradient.new()
	gradient.set_color(0, Color(0.0, 0.0, 0.0, 0.0))
	gradient.set_color(1, Color(0.0, 0.0, 0.0, 0.55))
	gradient.set_offset(0, 0.45)
	_vignette = GradientTexture2D.new()
	_vignette.gradient = gradient
	_vignette.fill = GradientTexture2D.FILL_RADIAL
	_vignette.fill_from = Vector2(0.5, 0.5)
	_vignette.fill_to = Vector2(1.0, 1.0)
	resized.connect(queue_redraw)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), color_background)
	var offset: float = -size.y
	while offset < size.x:
		draw_line(Vector2(offset, size.y), Vector2(offset + size.y, 0.0), color_pattern, 1.0)
		offset += LINE_GAP
	draw_texture_rect(_vignette, Rect2(Vector2.ZERO, size), false)
