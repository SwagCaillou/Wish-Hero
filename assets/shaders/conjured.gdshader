shader_type canvas_item;
// Makes a sprite look conjured: a glowing outline, and while it appears or
// leaves, a body made of light instead of its own colors.

uniform vec4 glow : source_color = vec4(0.62, 0.8, 1.0, 1.0);
// 0 shows the sprite's own colors, 1 is pure light.
uniform float spirit : hint_range(0.0, 1.0) = 0.0;
// How strong the outline is.
uniform float edge : hint_range(0.0, 1.0) = 1.0;

// The tint and fade set on the sprite, before the picture is mixed in.
varying vec4 tone;

void vertex() {
	tone = COLOR;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 px = TEXTURE_PIXEL_SIZE;
	if (c.a > 0.5) {
		float light = dot(c.rgb, vec3(0.3, 0.59, 0.11));
		vec3 made_of_light = mix(glow.rgb * 0.45, mix(glow.rgb, vec3(1.0), 0.75), smoothstep(0.05, 0.75, light));
		c.rgb = mix(c.rgb, made_of_light, spirit);
	} else {
		float near = 0.0;
		float far = 0.0;
		for (int i = 0; i < 4; i++) {
			vec2 way = i == 0 ? vec2(1.0, 0.0) : i == 1 ? vec2(-1.0, 0.0) : i == 2 ? vec2(0.0, 1.0) : vec2(0.0, -1.0);
			vec2 slant = vec2(way.x - way.y, way.x + way.y);
			near = max(near, texture(TEXTURE, UV + way * px).a);
			far = max(far, max(texture(TEXTURE, UV + way * px * 2.0).a, texture(TEXTURE, UV + slant * px).a));
		}
		if (near > 0.5) {
			c = vec4(mix(glow.rgb, vec3(1.0), 0.45), 0.9 * edge);
		} else if (far > 0.5) {
			c = vec4(glow.rgb, 0.38 * edge);
		} else {
			c = vec4(0.0);
		}
	}
	COLOR = c * tone;
}
