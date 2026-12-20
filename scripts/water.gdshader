shader_type spatial;
// The town's water: shallow-to-deep colour (COLOR.r is how far from the bank), small moving waves,
// glints and a soft fresnel. COLOR.g picks the water: 0 plain, 0.33 the power station's warm outflow,
// 0.66 the storm drain, 1 offshore. COLOR.b makes it glow green (the storm drains' Glow Pool).
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;

uniform float night = 0.0;
uniform float rain = 0.0;   // raindrop rings on the surface
uniform float lamp = 0.0;   // your flashlight, 0..1: a pool of light on the water in front of you
uniform vec3 lamp_at = vec3(0.0);
uniform float pulse = 1.0;  // the storm drains' Glow Pool breathing (COLOR.b is how much a tile glows)
varying vec3 wpos;
varying vec4 vcol;

float wave(vec2 p, float t) {
	return sin(p.x * 0.9 + t * 1.3) * 0.5 + sin(p.y * 1.3 - t * 1.1) * 0.5 + sin((p.x + p.y) * 2.1 + t * 2.0) * 0.25;
}

float h21(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

// raindrops: in each cell a drop lands now and then and a ring spreads out; returns a sideways tilt
vec2 drops(vec2 p, float t) {
	vec2 c = floor(p);
	vec2 f = fract(p);
	vec2 at = vec2(h21(c + 3.1), h21(c + 7.7)) * 0.6 + 0.2;
	float ph = fract(t * (0.8 + 0.6 * h21(c)) + h21(c + 1.9));
	vec2 dv = f - at;
	float d = length(dv) + 1e-4;
	float r = ph * 0.4;
	float ring = sin((d - r) * 70.0) * smoothstep(0.05, 0.0, abs(d - r)) * (1.0 - ph);
	return dv / d * ring;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vcol = COLOR;
	VERTEX.y += wave(wpos.xz, TIME) * 0.03;
}

void fragment() {
	float d = clamp(vcol.r, 0.0, 1.0);
	vec3 shallow = vec3(0.16, 0.42, 0.40);
	vec3 deep = vec3(0.03, 0.17, 0.26);
	if (vcol.g > 0.9) { shallow = vec3(0.12, 0.38, 0.55); deep = vec3(0.03, 0.14, 0.32); }
	else if (vcol.g > 0.5) { shallow = vec3(0.32, 0.38, 0.28); deep = vec3(0.16, 0.2, 0.14); }
	else if (vcol.g > 0.2) { shallow = vec3(0.45, 0.62, 0.52); deep = vec3(0.2, 0.42, 0.42); }
	vec3 col = mix(shallow, deep, smoothstep(0.0, 0.7, d));
	// ripply normal from the same waves
	float e = 0.15;
	float h0 = wave(wpos.xz * 3.0, TIME * 1.6);
	float hx = wave(wpos.xz * 3.0 + vec2(e, 0.0), TIME * 1.6);
	float hz = wave(wpos.xz * 3.0 + vec2(0.0, e), TIME * 1.6);
	vec3 n = normalize(vec3((h0 - hx) * 0.6, 1.0, (h0 - hz) * 0.6));
	if (rain > 0.01) {
		vec2 rp = (drops(wpos.xz * 2.2, TIME) + drops(wpos.xz * 2.2 + 0.5, TIME + 0.37)) * rain * 0.5;
		n = normalize(n + vec3(rp.x, 0.0, rp.y));
	}
	NORMAL = (VIEW_MATRIX * vec4(n, 0.0)).xyz;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(col, vec3(0.6, 0.78, 0.88), fres * 0.18) * (1.0 - night * 0.55);
	// the flashlight's pool: you see the green of the water and the ripples where it lands
	float lk = lamp * (1.0 - smoothstep(0.5, 2.8, distance(wpos.xz, lamp_at.xz)));
	ALBEDO = mix(ALBEDO, shallow * 0.8, lk * 0.6);
	EMISSION = vec3(1.0, 0.95, 0.82) * lk * (0.015 + 0.08 * h0 * h0);
	if (vcol.b > 0.01) {
		// glowing water: green light from underneath, brightest in the deep middle, with shifting blotches
		float blot = 0.6 + 0.4 * sin(wpos.x * 0.7 + TIME * 0.6) * sin(wpos.z * 0.6 - TIME * 0.45);
		vec3 g = vec3(0.25, 1.0, 0.35) * vcol.b * pulse * blot * (0.25 + 0.75 * smoothstep(0.0, 0.6, d));
		ALBEDO = mix(ALBEDO, vec3(0.1, 0.35, 0.12), vcol.b * 0.6);
		EMISSION += g * 0.5;
	}
	ROUGHNESS = 0.3;
	METALLIC = 0.0;
	SPECULAR = 0.15;
	// see a little into the shallows, hardly at all into deep water
	ALPHA = mix(0.38, 0.8, smoothstep(0.0, 0.8, d)) + fres * 0.08;
	ALPHA = min(1.0, ALPHA + lk * 0.4);
}
