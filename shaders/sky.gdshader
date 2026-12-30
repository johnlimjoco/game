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
	// Clouds drawn out sideways, flatter toward the horizon.
	vec2 at = EYEDIR.xz / (up + 0.22);
	float v = textureLod(strokes, at * vec2(0.10, 0.23), 1.0).r * 0.7 + textureLod(strokes, at * vec2(0.33, 0.80) + 0.4, 1.0).r * 0.3;
	// Three flat tones, like everything else: pale along the horizon, then cloud and the dark between.
	float high = 1.0 - pow(1.0 - up, 1.0 / max(curve, 0.01)) + (v - 0.5) * 1.6 * clouds;
	COLOR = high < 0.34 ? horizon : (high < 0.72 ? mix(horizon, top, 0.45) : mix(horizon, top, 0.85));
}
