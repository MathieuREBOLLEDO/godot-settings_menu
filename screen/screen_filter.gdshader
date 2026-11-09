// Luminosité et contraste de tout l'écran (Settings, display/brightness et
// display/contrast). Posé sur la couche la plus haute ; caché quand neutre.
shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, filter_nearest;
uniform float brightness = 1.0;
uniform float contrast = 1.0;

void fragment() {
	vec3 color = texture(screen_texture, SCREEN_UV).rgb;
	color = (color - 0.5) * contrast + 0.5;
	color *= brightness;
	COLOR = vec4(clamp(color, 0.0, 1.0), 1.0);
}
