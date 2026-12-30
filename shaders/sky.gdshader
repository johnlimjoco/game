// An overcast sky in broad brushed washes, like the backgrounds of the concept art.
shader_type sky;
render_mode use_quarter_res_pass;

uniform vec3 top : source_color = vec3(0.3);
uniform vec3 horizon : source_color = vec3(0.6);
uniform float curve = 0.2;
uniform float clouds = 0.0;
uniform sampler2D strokes : filter_linear_mipmap, repeat_enable;

void sky() {
	float up = max(EYEDIR.y, 0.0);
	vec3 c = mix(horizon, top, 1.0 - pow(1.0 - up, 1.0 / max(curve, 0.01)));
	// Clouds drawn out sideways, flatter toward the horizon.
	vec2 at = EYEDIR.xz / (up + 0.22);
	float a = textureLod(strokes, at * vec2(0.10, 0.23), 1.0).r;
	float b = textureLod(strokes, at * vec2(0.33, 0.80) + 0.4, 1.0).r;
	float v = a * 0.7 + b * 0.3;
	float wash = smoothstep(0.44, 0.48, v) * 0.5 + smoothstep(0.57, 0.61, v) * 0.5;
	c *= 1.0 + (wash - 0.5) * 0.42 * clouds * smoothstep(0.0, 0.12, up);
	COLOR = c;
}
