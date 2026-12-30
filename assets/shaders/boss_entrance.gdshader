shader_type canvas_item;
// A boss in the dark: a black shape with a thin edge of moonlight, where only the eyes glow.
// Then the light comes back and shows what it is.

// 1 is the dark shape, 0 is how they really look.
uniform float dark = 1.0;
// How brightly the eyes burn.
uniform float glow = 0.0;
uniform float flash = 0.0;
// Where the eyes can be in each picture (x, y, width, height), and where the feet are. Only
// strong reds and yellows in there count as eyes.
uniform vec4 eyes = vec4(0.0);
uniform vec2 feet = vec2(0.0);
uniform vec4 moonlight : source_color = vec4(0.36, 0.42, 0.72, 1.0);

varying vec2 spot;

void vertex() {
	spot = VERTEX + feet;
}

void fragment() {
	vec4 real = COLOR;
	vec3 shape = real.rgb * vec3(0.09, 0.09, 0.17) + vec3(0.010, 0.008, 0.028);
	float above = texture(TEXTURE, UV - vec2(0.0, TEXTURE_PIXEL_SIZE.y)).a;
	float beside = texture(TEXTURE, UV - vec2(TEXTURE_PIXEL_SIZE.x, 0.0)).a;
	shape = mix(shape, moonlight.rgb, step(above, 0.1) * 0.75 + step(beside, 0.1) * (1.0 - step(above, 0.1)) * 0.35);
	bool is_eye = spot.x >= eyes.x && spot.y >= eyes.y && spot.x < eyes.x + eyes.z && spot.y < eyes.y + eyes.w && real.r > 0.55 && real.b < real.r * 0.4;
	if (is_eye) {
		shape = mix(shape, min(real.rgb * 1.2 + vec3(0.18), vec3(1.0)), glow);
	}
	COLOR = vec4(mix(mix(real.rgb, shape, dark), vec3(1.0), flash), real.a);
}
