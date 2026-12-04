shader_type spatial;
// Buildings: vertex colours, with windows drawn on the walls from UV (metres along the wall, metres up).
// UV2.x picks the windows: 0 none, 1 house windows, 2 office rows, 3 glass tower; UV2.y is a per-building
// seed for which windows are lit at night.
uniform float night = 0.0;
varying vec2 kind;

void vertex() {
	kind = UV2;
}

float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void fragment() {
	vec3 col = COLOR.rgb;
	float win = 0.0;
	vec2 cell = vec2(0.0);
	vec3 glass = vec3(0.32, 0.45, 0.55);
	if (kind.x > 0.5 && kind.x < 1.5) {
		// house: a couple of windows a floor, 2.6 m apart, 1.1 m up
		vec2 g = vec2(UV.x / 2.6, (UV.y - 0.9) / 2.4);
		cell = floor(g);
		vec2 f = fract(g);
		win = step(0.3, f.x) * step(f.x, 0.7) * step(0.0, f.y) * step(f.y, 0.5) * step(UV.y, 2.6) * step(0.8, UV.y);
	} else if (kind.x > 1.5 && kind.x < 2.5) {
		vec2 g = vec2(UV.x / 1.8, UV.y / 3.4);
		cell = floor(g);
		vec2 f = fract(g);
		win = step(0.15, f.x) * step(f.x, 0.85) * step(0.3, f.y) * step(f.y, 0.8) * step(1.0, UV.y);
	} else if (kind.x > 2.5) {
		vec2 g = vec2(UV.x / 1.6, UV.y / 3.4);
		cell = floor(g);
		vec2 f = fract(g);
		win = 1.0 - (step(f.x, 0.06) + step(0.94, f.x) + step(f.y, 0.1)) ;
		win = clamp(win, 0.0, 1.0) * step(0.5, UV.y);
		glass = vec3(0.38, 0.58, 0.72) + 0.06 * h21(cell);
	}
	float lit = step(0.62, h21(cell + kind.y * 91.0)) * night;
	vec3 wcol = mix(glass, vec3(1.0, 0.85, 0.55), lit);
	ALBEDO = mix(col, wcol, win);
	ROUGHNESS = mix(0.85, 0.15, win);
	SPECULAR = mix(0.3, 0.7, win);
	EMISSION = vec3(1.0, 0.8, 0.5) * lit * win * 0.9;
}
