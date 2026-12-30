shader_type canvas_item;
// Last pass: evens out the big pixels when they don't fit the screen a whole number of times. It
// leaves the colors alone. With `inked` it also draws the outlines scripts/core/outline.gd found, one screen
// pixel thin, the thinnest a line can be, in the darkest shade of whatever each one goes around.
uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform vec2 rows = vec2(427.0, 240.0);
uniform bool inked = false;
uniform sampler2D found : filter_nearest;
global uniform sampler2D look_tones : filter_nearest;  // Dark, middle and light of each kind of thing.

vec3 cell(vec2 at) {
	return texture(screen_tex, (at + 0.5) / rows).rgb;
}

vec3 shown(ivec2 at) {
	vec3 c = texelFetch(look_tones, at, 0).rgb;
	return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), c));
}

// The darkest shade of whatever has this color, with the same haze over it.
vec3 darkest(vec3 c) {
	vec3 best = c;
	vec3 dark = c;
	float least = 9.0;
	int kinds = textureSize(look_tones, 0).y;
	for (int i = 0; i < kinds * 3; i++) {
		vec3 shade = shown(ivec2(i % 3, i / 3));
		float off = distance(c, shade);
		if (off < least) {
			least = off;
			best = shade;
			dark = shown(ivec2(0, i / 3));
		}
	}
	return clamp(dark + c - best, 0.0, 1.0);
}

void fragment() {
	vec2 p = SCREEN_UV * rows;
	vec2 id = floor(p);
	vec2 one = rows * SCREEN_PIXEL_SIZE;  // One screen pixel, in big pixels.
	vec2 next = smoothstep(vec2(0.0), vec2(1.0), clamp((p - id - 1.0) / one + 0.5, 0.0, 1.0));
	vec2 last = smoothstep(vec2(0.0), vec2(1.0), clamp(0.5 - (p - id) / one, 0.0, 1.0));
	vec2 to = next - last;
	vec3 c = mix(cell(id), cell(id + vec2(sign(to.x), 0.0)), abs(to.x));
	c = mix(c, cell(id + vec2(0.0, sign(to.y))), abs(to.y));
	if (inked) {
		// The line runs along the seam between two big pixels, in the one screen pixel that holds it.
		vec2 pixel = floor(SCREEN_UV / SCREEN_PIXEL_SIZE);
		vec2 size = 1.0 / one;
		vec2 seam = round((pixel + 0.5) / size);
		vec2 mine = floor((pixel + 0.5) / size + 0.001);
		bvec2 on = equal(floor(seam * size + 0.01), pixel);
		vec2 beside = vec2(seam.x, mine.y);
		vec2 below = vec2(mine.x, seam.y);
		int x = int(texelFetch(found, ivec2(beside), 0).r * 255.0 + 0.5);
		int y = int(texelFetch(found, ivec2(below), 0).r * 255.0 + 0.5);
		if (on.x && (x & 1) != 0) {
			c = darkest(cell((x & 2) != 0 ? beside : beside - vec2(1.0, 0.0)));
		} else if (on.y && (y & 4) != 0) {
			c = darkest(cell((y & 8) != 0 ? below : below - vec2(0.0, 1.0)));
		}
	}
	COLOR = vec4(c, 1.0);
}
