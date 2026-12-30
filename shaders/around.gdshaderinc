// What the whole world shares: noise, the wind over the grass, and how things that would hide the
// hunter open up.
global uniform vec3 look_hunter;
global uniform vec3 look_eye;  // Where the player's camera is, for every pass.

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

// Fine brush strokes lying in the grass, all leaning downwind, each a little sooner or later to
// catch the wind. They stay where they are; only the band moves over them.
float strokes_at(vec2 p) {
	const vec2 LEAN = vec2(0.743, 0.669);
	vec2 q = vec2(dot(p, LEAN), dot(p, vec2(-LEAN.y, LEAN.x)));
	return bumps(q * vec2(3.0, 8.5)) * 0.65 + bumps(q * vec2(4.5, 12.0) + 4.0) * 0.35;
}

// Calm grass is one plain color; a passing band turns the strokes under it.
bool blown(vec2 p, float time) {
	return wind_band(p, time) + (strokes_at(p) - 0.5) * 0.42 > 0.04;
}

// Whatever stands between the player and the hunter opens up around them.
bool in_the_way(vec3 p) {
	if (distance(p, look_eye) < 6.5 + bumps(p.xz * 3.0 + p.y * 2.5) * 1.6) {
		return true;  // Right in front of the camera.
	}
	vec3 line = look_hunter + vec3(0.0, 0.9, 0.0) - look_eye;
	float along = dot(p - look_eye, line) / dot(line, line);
	if (along > 0.98 || along < 0.0) {
		return false;
	}
	return distance(p, look_eye + line * along) < 1.7 * along + 0.5 + bumps(p.xz * 5.0 + p.y * 4.0) * 0.5;
}

