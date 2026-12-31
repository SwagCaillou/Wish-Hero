shader_type canvas_item;
// The circle of runes behind the wizard. Light runs along it from its right side, both ways,
// until all of it is lit. After that a glint goes slowly around it.

// How far the light has come: 0 nowhere, 1 all the way around.
uniform float front = 0.0;
// How much can be seen where the light hasn't come.
uniform float faint = 0.0;
// How far it's turned, when the player turns the menu.
uniform float spin = 0.0;

void fragment() {
	vec2 size = 1.0 / TEXTURE_PIXEL_SIZE;
	vec2 spot = floor(UV * size) + 0.5 - size * 0.5;
	float turn = atan(spot.y, spot.x);
	float around = abs(turn) / PI;
	vec2 from = mat2(vec2(cos(spin), -sin(spin)), vec2(sin(spin), cos(spin))) * spot;
	vec4 ink = texture(TEXTURE, (floor(from) + 0.5 + size * 0.5) / size);
	float lit = smoothstep(0.0, 0.08, front - around);
	float edge = lit * (1.0 - smoothstep(0.08, 0.3, front - around)) * step(front, 1.12);
	float glint = pow(0.5 + 0.5 * cos(turn - TIME * 0.6), 12.0) * lit;
	ink.rgb = mix(ink.rgb, vec3(1.0, 0.95, 1.0), clamp(edge * 0.8 + glint * 0.45, 0.0, 1.0));
	ink.a = clamp(ink.a * (mix(faint, 1.05, lit) + edge * 0.5 + glint * 0.35), 0.0, 1.0);
	COLOR = ink * COLOR;
}
