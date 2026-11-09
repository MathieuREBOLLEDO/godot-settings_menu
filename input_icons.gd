@tool
class_name InputIcons
extends Resource

## Planche d'icônes des touches : une image et, pour chaque nom d'icône, sa
## zone dans l'image. Noms (InputEvents.icon_name) : key_A, key_Space,
## key_Escape, mouse_left, xbox_a, ps_cross, pad_dpad_up, pad_left_stick...

@export var texture: Texture2D
## Nom d'icône -> zone dans la texture (pixels).
@export var regions: Dictionary = {}
## Planche dessinée sur fond noir : le noir devient transparent (les icônes
## se posent alors sur n'importe quel fond).
@export var black_is_transparent: bool = false

var _cache: Dictionary = {}
var _sheet: Texture2D = null


## Icône [param icon_name], ou null si la planche ne l'a pas.
func get_icon(icon_name: String) -> Texture2D:
	if texture == null or not regions.has(icon_name):
		return null
	if not _cache.has(icon_name):
		var atlas: AtlasTexture = AtlasTexture.new()
		atlas.atlas = _get_sheet()
		atlas.region = regions[icon_name]
		_cache[icon_name] = atlas
	return _cache[icon_name]


func has_icon(icon_name: String) -> bool:
	return texture != null and regions.has(icon_name)


func _get_sheet() -> Texture2D:
	if _sheet != null:
		return _sheet
	_sheet = texture
	if black_is_transparent:
		var image: Image = texture.get_image()
		if image != null:
			_sheet = ImageTexture.create_from_image(knock_out_black(image))
	return _sheet


## Copie de [param source] où l'opacité suit la luminosité : le noir devient
## transparent, les couleurs gardent leur teinte.
static func knock_out_black(source: Image) -> Image:
	var image: Image = source.duplicate()
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	for y: int in image.get_height():
		for x: int in image.get_width():
			var color: Color = image.get_pixel(x, y)
			var alpha: float = maxf(color.r, maxf(color.g, color.b)) * color.a
			if alpha <= 0.0:
				image.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
			else:
				image.set_pixel(x, y, Color(color.r / alpha * color.a, color.g / alpha * color.a, color.b / alpha * color.a, alpha))
	return image
