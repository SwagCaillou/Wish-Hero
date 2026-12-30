shader_type canvas_item;
// Colors the letters of WISH!: the picture only holds how light each pixel is.
uniform vec4 low : source_color = vec4(0.76, 0.35, 0.09, 1.0);
uniform vec4 mid : source_color = vec4(1.0, 0.78, 0.18, 1.0);
uniform vec4 high : source_color = vec4(1.0, 0.98, 0.82, 1.0);
uniform vec4 rim : source_color = vec4(0.10, 0.055, 0.14, 1.0);
uniform float flash = 0.0;

void fragment() {
	vec4 ink = texture(TEXTURE, UV);
	float light = ink.r;
	vec3 color = light < 0.01 ? rim.rgb : (light < 0.5 ? mix(low.rgb, mid.rgb, light * 2.0) : mix(mid.rgb, high.rgb, light * 2.0 - 1.0));
	COLOR = vec4(mix(color, vec3(1.0), flash), ink.a * COLOR.a);
}