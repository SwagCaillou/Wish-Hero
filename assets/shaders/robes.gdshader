shader_type canvas_item;
// Dyes the wizard's robes and leaves the rest of him alone: only cloth has this blue, the
// staff's gem and the dark outline are more violet. flash: white after a blow, see Fighter.

uniform float flash = 0.0;
// The new hue, and how much more or less colorful and bright it is than the blue.
uniform vec3 dye = vec3(0.63, 1.0, 1.0);
uniform bool dyed = false;

vec3 to_hsv(vec3 c) {
	vec4 p = mix(vec4(c.bg, -1.0, 2.0 / 3.0), vec4(c.gb, 0.0, -1.0 / 3.0), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + 0.0001)), d / (q.x + 0.0001), q.x);
}

vec3 to_rgb(vec3 c) {
	vec3 p = abs(fract(c.xxx + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
	return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y);
}

void fragment() {
	if (dyed) {
		vec3 seen = to_hsv(COLOR.rgb);
		float cloth = smoothstep(0.58, 0.6, seen.x) * (1.0 - smoothstep(0.685, 0.7, seen.x)) * smoothstep(0.25, 0.4, seen.y);
		vec3 fresh = to_rgb(vec3(dye.x, clamp(seen.y * dye.y, 0.0, 1.0), clamp(seen.z * dye.z, 0.0, 1.0)));
		COLOR.rgb = mix(COLOR.rgb, fresh, cloth);
	}
	COLOR.rgb = mix(COLOR.rgb, vec3(1.0), flash);
}
