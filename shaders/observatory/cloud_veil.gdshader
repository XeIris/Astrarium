// Broken cloud over a site, as a dome behind the ground and before the sky: what an eclipse observer looks
// through. The optical depth towards the Sun is given (the event's weather); the pattern round it is drawn.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled;

uniform vec3 uSunDir = vec3(0.0, 1.0, 0.0);
uniform float uTau = 0.0;       // towards the Sun, now
uniform float uMean = 1.0;      // the layer's usual depth
uniform vec2 uDrift = vec2(0.0);
uniform vec3 uLight = vec3(0.6);  // a thick cloud's own brightness, overhead
uniform vec3 uGlow = vec3(0.0);   // what the ring of day round the shadow adds towards the horizon
uniform float uSilver = 1.0;      // light thrown forward round the Sun

varying vec3 vDir;
varying flat float vThere;   // the pattern before the Sun, the same for every pixel

float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n2(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	float s = 0.0, a = 0.5;
	for (int i = 0; i < 6; i++) { s += a * n2(p); p = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)) * p + 7.3; a *= 0.52; }
	return s;
}
// The layer is flat, a kilometre and a half up; `d` meets it here, in units of 600 m.
vec2 on_layer(vec3 d) { return d.xz / max(d.y + 0.03, 0.03) * 2.5; }

void vertex() {
	vDir = VERTEX;
	vThere = fbm(on_layer(uSunDir) + uDrift);
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(VERTEX * 2.0e6, 1.0));
}

void fragment() {
	vec3 d = normalize(vDir);
	if (d.y < -0.02) discard;
	float here = fbm(on_layer(d) + uDrift);
	// Gaps and banks round what lies before the Sun.
	float tau = max(uTau + uMean * 4.5 * (here - vThere), 0.0);
	// A slant look goes through more of it.
	tau *= 1.0 / max(d.y, 0.12) * max(uSunDir.y, 0.12);
	float cover = 1.0 - exp(-tau);
	float near = acos(clamp(dot(d, uSunDir), -1.0, 1.0));
	// Thick parts are darker below; a second, finer pattern stands for what the layer hides of itself.
	float lumps = fbm(on_layer(d) * 2.7 - uDrift * 0.6);
	float shade = mix(1.25, 0.45, smoothstep(0.3, 0.7, here)) * (0.75 + 0.5 * lumps);
	vec3 c = uLight * shade * (0.75 + 0.35 * exp(-0.35 * tau));
	c += uSilver * uLight * 2.2 * exp(-near / 0.10) * exp(-0.7 * tau);
	c += uGlow * shade * (exp(-max(d.y, 0.0) / 0.13) + 0.05);
	ALBEDO = c;
	ALPHA = cover * smoothstep(-0.02, 0.03, d.y);
}
