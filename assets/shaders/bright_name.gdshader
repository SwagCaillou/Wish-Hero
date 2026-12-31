shader_type canvas_item;
// Sharp letters that can flash white, with a glint that runs across them.
uniform float flash = 0.0;
uniform float glint = -1.0;

void fragment() {
	vec4 ink = COLOR;
	float band = exp(-pow((UV.x + UV.y * 0.14 - glint) / 0.035, 2.0));
	ink.rgb += band * 0.7 * dot(ink.rgb, vec3(0.3, 0.59, 0.11));
	ink.rgb = mix(ink.rgb, vec3(1.0), flash);
	COLOR = ink;
}