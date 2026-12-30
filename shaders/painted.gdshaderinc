// Light laid on in flat washes, as in the concept art: each spot of paint has its own cool
// shadow and pale highlight, and brushy borders between them. Alpha of the paint says how much
// darker or lighter than plain the spot is: hollows, brush marks.
uniform float strength = 3.0;    // How bright a full wash is.
uniform float sun_color = 0.45;  // How much of the sun's own color reaches the paint.
uniform bool three = false;      // The flat look: exactly three colors for cloth and three for the rest.
uniform vec3 cloth_a;            // Dark, middle, light.
uniform vec3 cloth_b;
uniform vec3 cloth_c;
uniform vec3 body_a;
uniform vec3 body_b;
uniform vec3 body_c;
varying float leaning;
varying float cloth;  // 1 for cloaks, hoods and hats: three flat tones with hard edges. 2 for trees, 3 for the rest of the world, 4 for plants, 5 for black fur.
varying float unseen;  // Black fur: 1 where no light picks out its edges.
varying float skyward;  // Trees and scenery: how far the surface faces up, -1 to 1.

// Shares of the middle color, measured from the concepts' palettes.
const vec3 SHADE = vec3(0.61, 0.62, 0.665);
const vec3 HIGH = vec3(1.50, 1.53, 1.46);
uniform float glare = 1.0;       // How far highlights go toward HIGH.
uniform float gloom = 0.26;      // How lit a spot in shadow still is.

vec3 wash(float lit) {
	vec3 c = mix(SHADE * 0.84, SHADE, smoothstep(0.02, 0.06, lit));
	c = mix(c, mix(SHADE, vec3(1.0), 0.62), smoothstep(0.20, 0.235, lit));
	c = mix(c, vec3(1.0), smoothstep(0.36, 0.395, lit));
	vec3 high = mix(vec3(1.0), HIGH, glare);
	c = mix(c, mix(vec3(1.0), high, 0.55), smoothstep(0.62, 0.66, lit));
	c = mix(c, high, smoothstep(0.80, 0.84, lit));
	return pow(c, vec3(2.2));  // The palettes are display colors; light adds up in linear.
}

// How much of the open sky a surface sees. The side toward the sun gets a little more, so upright
// things in the shade, like trunks and walls, still turn from light to dark.
float open_to_sky(vec3 face) {
	return face.y * 0.85 + 0.45 * dot(face.xz, vec2(0.616, 0.788));
}

const float CLOTH_STRENGTH = 3.0;

vec3 cloth_wash(float lit) {
	vec3 c = mix(vec3(0.61, 0.645, 0.71), vec3(1.0), smoothstep(0.315, 0.325, lit));
	return pow(mix(c, vec3(1.38, 1.40, 1.24), smoothstep(0.945, 0.955, lit)), vec3(2.2));
}

// Out of the sun, on its own far side too, cloth keeps three tones, all darker, by how much of
// the sky each fold sees.
vec3 cloth_light(float facing, float reaches) {
	if (reaches < 0.5 || facing < 0.0) {
		float open = skyward * 1.3 + 0.36 + leaning * 1.3;
		vec3 c = mix(vec3(0.40, 0.44, 0.50), vec3(0.64, 0.69, 0.72), smoothstep(0.315, 0.325, open));
		return CLOTH_STRENGTH * pow(mix(c, vec3(0.94, 0.98, 0.92), smoothstep(0.695, 0.705, open)), vec3(2.2));
	}
	float lit = facing * 0.85 + 0.36 + leaning;  // Steeper than the rest, so the folds read clearly.
	return CLOTH_STRENGTH * cloth_wash(lit);
}

// Trees: the same three tones, and only the darker two, dimmed, where no sun gets in.
vec3 leaf_light(float facing, float reaches) {
	// Three tones in sun and three in shadow, two of them shared, so dabs that overlap run together.
	const vec3 LIT = vec3(1.12, 1.10, 0.95);
	const vec3 SHADED = vec3(0.68, 0.74, 0.76);
	const vec3 DEEP = vec3(0.46, 0.53, 0.58);
	const vec3 DEEPEST = vec3(0.33, 0.40, 0.46);
	vec3 sun = mix(SHADED, LIT, smoothstep(0.52, 0.535, facing * 0.62 + 0.40 + leaning));
	sun = mix(DEEP, sun, smoothstep(0.16, 0.175, facing * 0.62 + 0.40 + leaning));
	// Out of the sun, what light there is comes from above.
	vec3 shadow = mix(DEEP, SHADED, smoothstep(0.52, 0.535, skyward * 0.30 + 0.52 + leaning));
	shadow = mix(DEEPEST, shadow, smoothstep(0.40, 0.415, skyward * 0.30 + 0.52 + leaning));
	// The edges of shadows are grainy: a hard step here would turn them into dots.
	vec3 c = mix(shadow, sun, smoothstep(0.15, 0.85, reaches + leaning * 0.8));
	return pow(c, vec3(2.2));
}

// Ground, rock and buildings: the same three tones, a little cooler in the shade.
vec3 scene_light(float facing, float reaches) {
	const vec3 LIT = vec3(1.08, 1.07, 1.0);
	const vec3 SHADED = vec3(0.72, 0.76, 0.81);
	const vec3 DEEP = vec3(0.50, 0.55, 0.62);
	const vec3 DEEPEST = vec3(0.37, 0.42, 0.49);
	vec3 sun = mix(SHADED, LIT, smoothstep(0.25, 0.27, facing + leaning));
	sun = mix(DEEP, sun, smoothstep(-0.35, -0.33, facing + leaning));
	vec3 shadow = mix(DEEP, SHADED, smoothstep(0.35, 0.37, skyward + leaning));
	shadow = mix(DEEPEST, shadow, smoothstep(-0.27, -0.25, skyward + leaning));
	return pow(mix(shadow, sun, smoothstep(0.35, 0.65, reaches)), vec3(2.2));
}

// Plants: `leaning` alone picks the tone, so each has all three wherever it stands.
vec3 plant_light(float reaches) {
	float middle = smoothstep(0.35, 0.365, leaning);
	float light = smoothstep(0.70, 0.715, leaning);
	vec3 sun = mix(mix(vec3(0.54, 0.62, 0.66), vec3(0.85, 0.88, 0.82), middle), vec3(1.22, 1.19, 0.98), light);
	vec3 shadow = mix(mix(vec3(0.35, 0.42, 0.48), vec3(0.56, 0.63, 0.66), middle), vec3(0.82, 0.88, 0.84), light);
	return pow(mix(shadow, sun, smoothstep(0.35, 0.65, reaches)), vec3(2.2));
}

// Black fur, matte: the whole animal is close to a silhouette. The light side is barely lighter.
// Brown shows as a thin edge where light grazes the outline, and goes out in deep shade.
// edge: 0 where the fur faces the camera, 1 where it turns out of sight.
vec3 fur_light(float facing, float reaches, float edge) {
	const vec3 LIT = vec3(2.45, 2.02, 1.58);
	const vec3 SHADED = vec3(0.66, 0.60, 0.59);
	const vec3 DEEPEST = vec3(0.20, 0.21, 0.26);  // Nine tenths of the bear, in sun and shade alike.
	const vec3 DIM = vec3(1.55, 1.34, 1.15);
	const float SUN_FROM = 0.66;
	const float SHADE_FROM = 0.86;
	const float EDGE_FROM = 0.79;
	float brink = edge + leaning * 0.16;
	float sunny = facing * 0.75 + leaning * 0.90;
	vec3 sun = mix(DEEPEST, SHADED, smoothstep(SUN_FROM, SUN_FROM + 0.02, sunny));
	sun = mix(sun, LIT, smoothstep(EDGE_FROM, EDGE_FROM + 0.02, brink) * smoothstep(0.18, 0.20, facing * 0.5 + skyward * 0.5));
	float open = skyward * 0.75 + leaning * 0.90;
	vec3 shadow = mix(DEEPEST, SHADED * 0.68, smoothstep(SHADE_FROM, SHADE_FROM + 0.02, open));
	shadow = mix(shadow, DIM, smoothstep(EDGE_FROM + 0.04, EDGE_FROM + 0.06, brink) * smoothstep(0.38, 0.40, skyward));
	vec3 seen = mix(shadow, sun, smoothstep(0.35, 0.65, reaches));
	return pow(mix(seen, DEEPEST * 0.6, unseen), vec3(2.2));
}

// A lamp's glow falls off in three steps with brushed edges.
float pool_of_light(float lit) {
	lit *= 1.0 + (cloth > 3.5 ? 0.0 : leaning * 0.7);
	// Lamps fade slowly, so the steps have to be narrow to look like edges at all.
	return 0.10 * smoothstep(0.0325, 0.0335, lit) + 0.15 * smoothstep(0.158, 0.162, lit) + 0.32 * smoothstep(0.435, 0.445, lit);
}

void light() {
	float facing = dot(NORMAL, LIGHT);
	vec3 color = LIGHT_COLOR / PI;
	if (three) {
		if (LIGHT_IS_DIRECTIONAL) {
			bool woven = cloth < 2.0;
			float lit = facing + (woven ? 0.0 : leaning);
			bool sunny = ATTENUATION > 0.5;
			vec3 c = woven ? cloth_a : body_a;
			if (sunny ? lit > 0.02 : skyward > 0.25) {
				c = woven ? cloth_b : body_b;
			}
			if (sunny && lit > 0.62) {
				c = woven ? cloth_c : body_c;
			}
			DIFFUSE_LIGHT += c;
		}
	} else if (LIGHT_IS_DIRECTIONAL) {
		float lit = min(facing * 0.62 + 0.38, mix(gloom, 1.0, ATTENUATION)) + leaning;
		float bright = max(color.r, max(color.g, color.b));
		DIFFUSE_LIGHT += (cloth > 4.5 ? fur_light(facing, ATTENUATION, 1.0 - abs(dot(NORMAL, VIEW))) * strength : cloth > 3.5 ? plant_light(ATTENUATION) * strength : cloth > 2.5 ? scene_light(facing, ATTENUATION) * strength : cloth > 1.5 ? leaf_light(facing, ATTENUATION) * strength : cloth > 0.5 ? cloth_light(facing, ATTENUATION) : wash(lit) * strength) * mix(vec3(bright), color, sun_color);
	} else {
		float lit = ATTENUATION * smoothstep(-0.05, 0.25, facing + (cloth > 3.5 ? 0.0 : leaning * 0.15));
		DIFFUSE_LIGHT += color * (cloth > 0.5 ? pool_of_light(lit) : lit);
	}
}
