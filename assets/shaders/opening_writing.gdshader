shader_type canvas_item;
// Writes "Somebody save me" into the book of the third opening picture, one letter after the
// other. The texture is the picture with the words, empty_page the same one without them.

uniform sampler2D empty_page : filter_linear_mipmap;
// How many letters are there. Halfway through one, it's still glowing.
uniform float written = 15.0;
// Where every letter ends along its line: eight of the first, seven of the second.
uniform float ends[15];
// The part of the painting that's shown, and how the page lies in it. See wide.ps1.
uniform vec4 part = vec4(62.0, 112.0, 1220.0, 561.0);
uniform vec2 middle = vec2(779.0, 393.0);
uniform vec2 along = vec2(0.925, -0.380);
uniform vec2 down = vec2(0.50, 0.866);

float noise(vec2 at) {
	vec2 i = floor(at);
	vec2 f = smoothstep(0.0, 1.0, fract(at));
	vec4 n = fract(sin(vec4(dot(i, vec2(12.99, 78.23)), dot(i + vec2(1.0, 0.0), vec2(12.99, 78.23)), dot(i + vec2(0.0, 1.0), vec2(12.99, 78.23)), dot(i + vec2(1.0), vec2(12.99, 78.23)))) * 43758.55);
	return mix(mix(n.x, n.y, f.x), mix(n.z, n.w, f.x), f.y);
}

void fragment() {
	vec2 at = part.xy + UV * part.zw;
	vec2 from = at - middle;
	float room = along.x * down.y - along.y * down.x;
	float u = (from.x * down.y - from.y * down.x) / room;
	float v = (along.x * from.y - along.y * from.x) / room;
	int first = v < 1.5 ? 0 : 8;
	int count = v < 1.5 ? 8 : 7;
	int letter = 0;
	for (int i = 0; i < 8; i++) {
		if (i < count - 1 && u > ends[first + i]) {
			letter = i + 1;
		}
	}
	float done = clamp(written - float(first + letter), 0.0, 1.0);
	float grain = noise(at * 0.55) * 0.55;
	vec3 clean = texture(empty_page, UV).rgb;
	vec3 marked = texture(TEXTURE, UV).rgb;
	float ink = clamp(dot(clean - marked, vec3(0.7)), 0.0, 1.0);
	vec3 now = mix(clean, marked, smoothstep(grain, grain + 0.45, done));
	now += vec3(0.80, 0.52, 1.0) * ink * sin(done * PI) * 1.1;
	COLOR = vec4(now, 1.0);
}
