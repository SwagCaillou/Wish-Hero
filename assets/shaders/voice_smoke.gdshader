shader_type canvas_item;
// The dark smoke behind what an enemy says. It drifts, and its edges have a little of the
// color of the enemy's eyes. See speech_bubble.gd.

uniform vec3 tone : source_color = vec3(1.0, 0.2, 0.12);
// How big all of this is, and the part of it the words need, in game pixels.
uniform vec2 room = vec2(200.0, 80.0);
uniform vec2 words = vec2(140.0, 45.0);
// From 0 to 1 while it comes and goes.
uniform float there = 1.0;
uniform float thick = 0.90;
uniform float start = 0.0;
// Nothing to the left of this, as a part of the width: the menu is there.
uniform float left = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float clouds(vec2 p) {
	return noise(p) * 0.52 + noise(p * 2.1 + 9.0) * 0.28 + noise(p * 4.3 + 3.0) * 0.20;
}

void fragment() {
	vec2 at = (UV - 0.5) * room;
	vec2 out_there = at / (words * 0.5);
	float drift = TIME * 0.16 + start;
	float bend = (clouds(at * vec2(0.035, 0.050) + vec2(start, drift)) - 0.5) * 0.95;
	float far = (length(out_there * vec2(0.92, 1.0)) + bend) / mix(0.45, 1.0, there);
	float dark = smoothstep(1.34, 0.52, far) * there;
	// It never ends in a straight line, however far it blows.
	vec2 rim = smoothstep(vec2(0.0), vec2(0.10, 0.16), UV) * smoothstep(vec2(0.0), vec2(0.10, 0.16), 1.0 - UV);
	dark *= rim.x * rim.y * smoothstep(left - 0.02, left + 0.12, UV.x);
	float wisps = smoothstep(0.46, 0.74, clouds(at * vec2(0.060, 0.100) + vec2(7.0 + start, drift * 1.4)));
	float edge = dark * (1.0 - dark) * 4.0;
	COLOR = vec4(mix(vec3(0.022, 0.014, 0.036), tone, wisps * edge * 0.42), dark * thick);
}
