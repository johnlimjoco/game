// The flat look (scenes/flat.tscn): every object has exactly three colors, dark, middle and light,
// and the light only picks between them. Nothing is blended or tinted.
uniform vec3 tones_a;
uniform vec3 tones_b;
uniform vec3 tones_c;
varying float tone;  // 0, 1 or 2 where the sun reaches.
varying float tone_shaded;  // And where it doesn't.
uniform sampler2D lay : repeat_disable, filter_linear;  // r: meters into the tall grass, + 0.5 of 8.
uniform float lay_size = 128.0;
uniform vec3 hunter = vec3(0.0);
uniform vec3 eye = vec3(0.0, 1000.0, 0.0);  // Where the player's camera is, for every pass.
varying vec3 world_at;

vec3 pick(float k, vec3 dark, vec3 middle, vec3 light_one) {
	return k > 1.5 ? light_one : (k > 0.5 ? middle : dark);
}

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float bumps(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float into_grass(vec2 p) {
	return (texture(lay, p / lay_size + 0.5).r - 0.5) * 8.0;
}

uniform vec3 steps_taken[10];  // Where the hunter is and just was, newest first.

// Grass closes up tight against the hunter, and leaves a short wake behind that tapers to a point.
bool parted(vec2 p) {
	for (int i = 0; i < 9; i++) {
		vec2 a = steps_taken[i].xz;
		vec2 b = steps_taken[i + 1].xz;
		vec2 along = b - a;
		float t = clamp(dot(p - a, along) / max(dot(along, along), 0.0001), 0.0, 1.0);
		if (distance(p, a + along * t) < 0.34 * (1.0 - (float(i) + t) / 9.0)) {
			return true;
		}
	}
	return false;
}

const vec2 WIND = vec2(-0.998, 0.060);  // The way it blows, the same as it sways the leaves.

// How far ahead of the rest this part of a wave has got, in meters. It drifts with time, so every
// part of the line has a speed of its own that keeps changing: some surge on while others lag.
float ahead(float across, float wave, float time) {
	return (bumps(vec2(across * 0.17 + wave * 17.3, time * 0.24 + wave * 5.1)) - 0.5) * 15.0
			+ (bumps(vec2(across * 0.42 + wave * 9.7, time * 0.36 + wave * 3.3)) - 0.5) * 2.6;
}

// The wind as single long thin waves crossing the field one after another, each bending and
// stretching as it goes. How far inside a wave this spot is, in meters: above zero within, below
// zero outside.
float wind_band(vec2 p, float time) {
	const float APART = 18.0;
	const float SLANT = 0.5;  // The line lies at an angle to the way it moves.
	float across = dot(p, vec2(-WIND.y, WIND.x));
	float along = dot(p, WIND) - time * 5.0 + across * SLANT;
	float inside = -9.0;
	for (int i = -1; i <= 1; i++) {
		float wave = floor(along / APART) + float(i);
		float here = (wave + 0.2 + 0.6 * hash(vec2(wave, 3.0))) * APART + ahead(across, wave, time);
		float bend = (ahead(across + 0.25, wave, time) - ahead(across - 0.25, wave, time)) * 2.0 - SLANT;
		float wide = 0.17 * smoothstep(0.20, 0.50, bumps(vec2(across * 0.40 + wave * 7.3, wave * 3.1 + time * 0.15)));
		inside = max(inside, wide - abs(along - here) / sqrt(1.0 + bend * bend));
	}
	return inside;
}

// How hard the wind presses here, 0 to 1.
float gust(vec2 p, float time) {
	return smoothstep(-0.7, 0.1, wind_band(p, time));
}

// Whatever stands between the player and the hunter opens up around them.
bool in_the_way(vec3 p) {
	if (distance(p, eye) < 6.5 + bumps(p.xz * 3.0 + p.y * 2.5) * 1.6) {
		return true;  // Right in front of the camera.
	}
	vec3 line = hunter + vec3(0.0, 0.9, 0.0) - eye;
	float along = dot(p - eye, line) / dot(line, line);
	if (along > 0.98 || along < 0.0) {
		return false;
	}
	return distance(p, eye + line * along) < 1.7 * along + 0.5 + bumps(p.xz * 5.0 + p.y * 4.0) * 0.5;
}

#ifndef OWN_LIGHT
void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += pick(ATTENUATION > 0.5 ? tone : tone_shaded, tones_a, tones_b, tones_c);
	}
}
#endif
