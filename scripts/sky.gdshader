shader_type sky;
// The sky: a day gradient with a sun glow, sunset colours at the horizon, soft drifting clouds,
// and stars and a moon at night. main.gd sets the colours and how dark it is from the game clock.
uniform vec3 top_col : source_color = vec3(0.25, 0.56, 0.84);
uniform vec3 horizon_col : source_color = vec3(0.75, 0.88, 0.95);
uniform vec3 glow_col : source_color = vec3(1.0, 0.75, 0.5);
uniform float night = 0.0;
uniform float cloud_cover = 0.45;
uniform float storm = 0.0;   // how dark and heavy the clouds are
uniform float flash = 0.0;   // lightning

float h31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}
float h21(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { return vnoise(p) * 0.5 + vnoise(p * 2.02) * 0.25 + vnoise(p * 4.07) * 0.15 + vnoise(p * 8.1) * 0.1; }

void sky() {
	vec3 d = EYEDIR;
	float up = clamp(d.y, 0.0, 1.0);
	vec3 col = mix(horizon_col, top_col, pow(up, 0.55));
	// below the horizon: the haze carries on, a bit darker
	if (d.y < 0.0) col = horizon_col * 0.8;
	// sun (or moon) glow
	vec3 sd = normalize(LIGHT0_DIRECTION);
	float sdot = max(dot(d, sd), 0.0);
	float day = 1.0 - night;
	col += glow_col * pow(sdot, 8.0) * 0.35 * day;
	col += glow_col * pow(1.0 - up, 6.0) * 0.25 * day * smoothstep(-0.1, 0.4, sd.y);
	col += vec3(1.0, 0.95, 0.85) * smoothstep(0.9993, 0.9997, sdot) * (2.0 * day + 0.8 * night);
	// stars
	if (d.y > 0.0 && night > 0.01) {
		vec3 sp = d * 220.0;
		vec3 c = floor(sp);
		float s = h31(c);
		float star = step(0.9975, s) * smoothstep(0.5, 0.1, length(fract(sp) - 0.5));
		star *= 0.6 + 0.4 * sin(TIME * (1.0 + s * 3.0) + s * 40.0);
		col += vec3(0.9, 0.95, 1.0) * star * night * smoothstep(0.0, 0.25, d.y);
	}
	// clouds on a flat layer overhead, drifting
	if (d.y > 0.02) {
		vec2 uv = d.xz / d.y * 0.6 + vec2(TIME * 0.004, TIME * 0.002);
		float n = fbm(uv * 1.6);
		float c = smoothstep(1.0 - cloud_cover, 1.0 - cloud_cover + 0.3, n) * smoothstep(0.02, 0.2, d.y);
		vec3 ccol = mix(vec3(1.0), glow_col, 0.25 * pow(1.0 - up, 2.0)) * mix(1.0, 0.18, night);
		ccol *= mix(1.0, 0.42 + 0.25 * n, storm);
		ccol += vec3(0.7, 0.75, 0.95) * flash * c;
		col = mix(col, ccol, c * 0.85);
	}
	col += vec3(0.25, 0.27, 0.35) * flash;
	COLOR = col;
}
