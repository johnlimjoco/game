// Characters painted from the concept art (see concepts/source): each patch of paint takes the
// three tones of the kind of thing it is closest to.
shader_type spatial;
render_mode cull_disabled, specular_disabled, ambient_light_disabled;
#define OWN_LIGHT
#include "res://shaders/look.gdshaderinc"

uniform sampler2D paint : source_color, filter_linear_mipmap;
uniform bool has_fur = false;    // The bear. Its paint marks fur: alpha stays below 0.5 there.
uniform float hidden = 0.0;      // Fur only: 1 deep in the shade, where not even its edges catch the light.
uniform bool has_cloth = false;  // The hunter. Their paint marks cloth: alpha stays below 0.35 there.
// For goblins: the paints they were made with (rgb) and the kind each stands for (a). Few, so that
// they come out in a few clean masses.
uniform vec4 paints[8];
uniform int paint_count = 0;
varying float skyward;           // How far the surface faces up, -1 to 1.
varying float edge;              // 0 where fur faces the camera, 1 where it turns out of sight.

void vertex() {
	skyward = open_to_sky(normalize(MODEL_NORMAL_MATRIX * NORMAL));
}

void fragment() {
	vec4 c = texture(paint, UV);
	if (has_cloth) {
		kind = c.a < 0.35 ? CLOTH : BODY;
		lean = c.a < 0.35 ? 0.0 : clamp((dot(c.rgb, vec3(0.299, 0.587, 0.114)) - 0.10) * 1.6, -0.2, 0.35);
	} else if (paint_count > 0) {
		// Blurred to about a hand's width: smaller patches of paint are only noise at this size.
		vec3 seen = pow(textureLod(paint, UV, 4.0).rgb, vec3(1.0 / 2.2));
		float least = 9.0;
		for (int i = 0; i < paint_count; i++) {
			float off = distance(seen, paints[i].rgb);
			if (off < least) {
				least = off;
				kind = paints[i].a;
			}
		}
		lean = 0.0;
	} else {
		kind = has_fur && c.a < 0.5 ? FUR : kind_like(c.rgb);
		lean = has_fur ? (c.a < 0.5 ? (c.a - 0.04) / 0.38 - 0.5 : 0.0) : (c.a - 0.5) * 0.5;  // Hollows and brush marks.
	}
	edge = 1.0 - abs(dot(NORMAL, VIEW)) + lean * 0.16;
	shaded = skyward > 0.25 ? 1.0 : 0.0;
	if (has_fur) {
		// Matte black: close to a silhouette, sun or shade. Brown shows as a thin edge at most.
		shaded = kind == FUR ? (hidden < 0.5 && edge > 0.86 && skyward > 0.38 ? 1.0 : 0.0) : (hidden > 0.5 ? 0.0 : shaded);
	}
	ALBEDO = vec3(1.0);
	EMISSION = tone_of(kind, FRONT_FACING ? shaded : 0.0);
	ROUGHNESS = 1.0;
}

void light() {
	vec3 base = tone_of(kind, shaded);
	float facing = dot(NORMAL, LIGHT) + lean;
	if (LIGHT_IS_DIRECTIONAL) {
		float k = facing > 0.62 ? 2.0 : (facing > 0.02 ? 1.0 : 0.0);
		if (kind == FUR) {
			k = edge > 0.79 && facing + skyward > 0.40 ? 2.0 : (facing * 0.75 + lean * 0.4 > 0.72 ? 1.0 : 0.0);
			k = hidden > 0.5 ? 0.0 : k;
		}
		if (ATTENUATION > 0.5 && k > shaded) {
			DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, tone_of(kind, k) - base);
		}
	} else {
		float bright = max(LIGHT_COLOR.r, max(LIGHT_COLOR.g, LIGHT_COLOR.b));
		float lit = ATTENUATION * smoothstep(-0.05, 0.25, facing);
		float k = min(shaded + (lit > 0.16 ? 2.0 : (lit > 0.033 ? 1.0 : 0.0)), 2.0);
		DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, (tone_of(kind, k) - base) * mix(vec3(1.0), LIGHT_COLOR / max(bright, 0.001), 0.6));
	}
}
