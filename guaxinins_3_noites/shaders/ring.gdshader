shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Marcas no chão: 0 = onda que cresce, 1 = giro da cauda, 2 = aviso de perigo (retângulo que enche)
uniform int style = 0;
uniform float ang0 = 0.0;
uniform float t = 0.0;
uniform vec4 col : source_color = vec4(1.0);

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = 0.0;
	if (style == 0) {
		float e = 1.0 - pow(1.0 - t, 3.0);
		a = smoothstep(e - 0.35 * (1.0 - t) - 0.03, e, r) * step(r, e) * (1.0 - t);
		a += step(r, e) * 0.30 * (1.0 - t) * (1.0 - t);
	} else if (style == 1) {
		float ang = atan(p.y, p.x) / 6.28318 + 0.5;
		float d = fract(t * 1.35 - ang);
		a = smoothstep(0.55, 0.98, r) * step(r, 1.0) * smoothstep(0.65, 0.0, d) * (1.0 - t * t);
	} else if (style == 3) {   // Ley Lines: círculo de runas girando
		float an = atan(p.y, p.x);
		float lines = smoothstep(0.035, 0.0, abs(r - 0.95)) + smoothstep(0.025, 0.0, abs(r - 0.78));
		float runes = step(0.80, r) * step(r, 0.92) * step(0.45, fract(an * 3.8197 + TIME * 0.35)) * step(0.35, fract(r * 25.0 + sin(floor(an * 3.8197 + TIME * 0.35)) * 3.0));
		float star = 0.0;
		for (int k = 0; k < 3; k++) {
			float q = float(k) * 1.0472 + TIME * 0.25;
			star += smoothstep(0.022, 0.0, abs(abs(dot(p, vec2(cos(q), sin(q)))) - 0.39)) * step(r, 0.78);
		}
		a = (lines + runes * 0.8 + star * 0.8 + 0.20 * step(r, 0.95)) * smoothstep(0.0, 0.04, t) * smoothstep(1.0, 0.94, t) * (0.85 + 0.15 * sin(TIME * 5.0));
	} else if (style == 4) {   // mira de magia: enche do centro para fora
		a = smoothstep(0.05, 0.0, abs(r - 0.95)) + 0.34 * step(r, t * 0.95) + 0.10 * step(r, 0.95);
	} else if (style == 5) {   // aura do paladino
		float an = atan(p.y, p.x);
		float rays = 0.5 + 0.5 * sin(an * 12.0 + TIME * 1.6);
		a = step(r, 1.0) * (smoothstep(0.06, 0.0, abs(r - 0.96)) * 0.9 + smoothstep(0.45, 1.0, r) * (0.18 + 0.30 * rays * t) + 0.10 * t) * (0.45 + 0.75 * t);
	} else if (style == 6) {   // corte em arco
		float an = atan(p.y, p.x) - ang0;
		an = abs(atan(sin(an), cos(an)));
		a = smoothstep(0.35, 0.95, r) * step(r, 1.0) * smoothstep(1.35, 0.6, an) * (1.0 - t) * 1.2;
	} else {
		float edge = max(step(0.90, abs(p.x)), step(0.97, abs(p.y)));
		a = 0.16 + 0.65 * edge + 0.30 * step(UV.y, t);
	}
	ALBEDO = col.rgb * (style == 2 || style == 5 ? 1.0 : 1.5);
	ALPHA = clamp(a * col.a, 0.0, 1.0);
}
