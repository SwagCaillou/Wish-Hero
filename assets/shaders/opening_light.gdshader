shader_type canvas_item;
// The light in the last opening picture breathes a little.

void fragment() {
	vec3 day = texture(TEXTURE, UV).rgb;
	float bright = dot(day, vec3(0.3, 0.55, 0.15));
	COLOR = vec4(day * (1.0 + bright * 0.10 * sin(TIME * 1.7)), 1.0);
}
