shader_type canvas_item;
// Letters that come out of the dark, and a glint that runs across them.
uniform float shown = 1.0;
uniform float glint = -1.0;

void fragment() {
	vec4 ink = COLOR;
	// The bright parts show first, like moonlight finding them.
	float light = dot(ink.rgb, vec3(0.3, 0.59, 0.11));
	float part = clamp(shown * 1.8 - (1.0 - light) * 0.8, 0.0, 1.0);
	ink.rgb = mix(vec3(0.02, 0.035, 0.035), ink.rgb, floor(part * 8.0) / 8.0);
	float band = 1.0 - abs(UV.x + UV.y * 0.25 - glint) / 0.05;
	ink.rgb += max(floor(band * 4.0) / 4.0, 0.0) * light * 0.75;
	ink.a *= clamp(shown * 2.5, 0.0, 1.0);
	COLOR = ink;
}