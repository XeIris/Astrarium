shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never;

// Small bright things as quads that face the camera (Sl9View turns them): a fireball and the
// glare round it, a fragment's coma with its tail along +x, or the Sun.

#include "res://shaders/common/temp_pass.gdshaderinc"

uniform int uKind = 0;            // 0 fireball, 1 coma, 2 star, 3 trail (bright head at +x)
uniform vec3 uCol = vec3(1.0);
uniform float uCore = 0.2;        // the solid disc's share of the quad's half-width
uniform float uTemp = 150.0;
uniform float uSeed = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float edge = 1.0 - smoothstep(0.75, 1.0, r);
	vec3 c = vec3(0.0);
	float solid = 0.0;
	if (uKind == 1) {
		// 1/ρ inside, steeper outside, and dust pushed away from the Sun.
		vec2 q = p + vec2(0.55, 0.0);
		float h = length(q);
		float coma = 0.012 / (h * h * 2.2 + 0.010) * (1.0 - smoothstep(0.0, 0.45, h));
		float back = max(q.x, 0.0);
		float wide = 0.05 + 0.16 * sqrt(back);
		float tail = 0.20 * exp(-pow(q.y / wide, 2.0)) * smoothstep(-0.05, 0.10, q.x) * exp(-back * 2.6) * (1.0 - smoothstep(1.0, 1.5, back));
		c = uCol * (coma + tail) * (1.0 - smoothstep(0.85, 1.0, max(abs(p.x), abs(p.y))));
	} else if (uKind == 3) {
		float x = p.x * 0.5 + 0.5;
		float w = 0.10 + 0.34 * x;
		float s = exp(-pow(p.y / w, 2.0) * 3.0) * pow(x, 3.0) * (1.0 - smoothstep(0.93, 1.0, x));
		c = uCol * s;
		solid = s;
	} else {
		solid = 1.0 - smoothstep(uCore * 0.8, uCore * 1.15, r);
		float glare = uKind == 2 ? 0.10 : 0.16;
		c = uCol * (solid + glare * pow(uCore / max(r, uCore), 1.7) * edge);
	}
	if (is_temp_pass(CAMERA_VISIBLE_LAYERS)) {
		if (solid < 0.3) discard;
		ALBEDO = vec3(temp_code(uTemp), 0.0, 0.0);
		ALPHA = 1.0;
	} else {
		ALBEDO = c;
		ALPHA = 0.0;
	}
}
