shader_type canvas_item;
render_mode blend_add;
// The light between the last two opening pictures. It breaks out of the torn book and climbs
// into the sky, while the forest around it stays dark. When it fades, the wizard is there.

// From 0 to 1: how strong it is, and how far it has climbed.
uniform float power = 0.0;
uniform float climbs = 0.0;
// Where it comes from, which isn't the same spot in both pictures, and how much wider than
// tall the screen is.
uniform vec2 book = vec2(0.50, 0.50);
uniform float wide = 2.174;

const vec3 DEEP = vec3(0.34, 0.22, 0.80);
const vec3 PALE = vec3(0.80, 0.74, 1.0);

float hash(float n) {
	return fract(sin(n * 78.233) * 43758.5453);
}

float streaks(float x) {
	float i = floor(x);
	return mix(hash(i), hash(i + 1.0), smoothstep(0.0, 1.0, fract(x)));
}

void fragment() {
	vec2 off = (UV - book) * vec2(wide, 1.0);
	float heart = exp(-off.x * off.x / (0.02 + 0.16 * power) - off.y * off.y / (0.008 + 0.050 * power));
	float top = book.y - climbs * 1.15;
	float column = exp(-off.x * off.x / (0.012 + 0.030 * power)) * smoothstep(book.y + 0.05, book.y - 0.10, UV.y) * smoothstep(top, top + 0.35, UV.y);
	float falls = 0.70 + 0.30 * streaks(UV.x * 90.0) * (0.7 + 0.3 * sin(UV.y * 9.0 + TIME * 5.0 + UV.x * 60.0));
	vec3 light = DEEP * heart * 0.95 + PALE * heart * heart * 0.50 + (DEEP * 0.75 + PALE * 0.40 * column) * column * falls;
	COLOR = vec4(light * power, 1.0);
}
