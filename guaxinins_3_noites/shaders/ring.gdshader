shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Marcas no chão: 0 = onda que cresce, 1 = giro da cauda, 2 = aviso de perigo (retângulo que enche)
uniform int style = 0;
uniform float ang0 = 0.0;
uniform float t = 0.0;
uniform float turn = 1.0;   // estilo 8: sentido do golpe
uniform float lead0 = -2.0; // estilo 8: de onde sai e onde para
uniform float lead1 = 1.75;
uniform int cuts = 6;       // estilo 15: quantos cortes (lead0 = espera, lead1 = intervalo)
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
	} else if (style == 7) {   // mira em leque
		float an = atan(p.y, p.x) - ang0;
		an = abs(atan(sin(an), cos(an)));
		a = step(r, 1.0) * step(an, 0.55) * (0.24 + 0.6 * smoothstep(0.03, 0.0, abs(an - 0.53)) + 0.5 * smoothstep(0.05, 0.0, abs(r - 0.97)));
	} else if (style == 8) {   // golpe de espada: a luz corre atrás da lâmina e afina na ponta de trás
		float an = atan(p.y, p.x) - ang0;
		an = atan(sin(an), cos(an)) * turn;
		float lead = mix(lead0, lead1, smoothstep(0.22, 0.52, t));
		float back = lead - an;
		bool spin = lead1 > 3.2;
		if (spin) back = mod(back, 6.28318);
		float tail = spin ? 2.4 : 1.5;
		float k = clamp(1.0 - back / tail, 0.0, 1.0) * step(0.0, back) * (spin ? 1.0 : smoothstep(lead0, lead0 + 0.5, an));
		k *= smoothstep(0.20, 0.30, t);
		float inner = mix(0.93, 0.42, k);
		a = smoothstep(inner, inner + 0.30, r) * smoothstep(1.0, 0.95, r) * k * (1.0 - smoothstep(0.46, 0.74, t)) * 0.62;
	} else if (style == 9) {   // onda da Cruz Magna: círculo que abre com uma cruz latina dentro, sem encostar nele
		float e = 1.0 - pow(1.0 - clamp(t / 0.38, 0.0, 1.0), 3.0);
		float in_c = step(r, e);
		vec2 q = p / max(e, 0.05);
		float wx = 0.085 + 0.055 * smoothstep(0.30, 0.76, abs(q.y));        // pontas mais largas
		float wy = 0.085 + 0.055 * smoothstep(0.20, 0.50, abs(q.x));
		float up = max(abs(q.x) - wx, abs(q.y) - 0.76);
		float side = max(abs(q.x) - 0.50, abs(q.y + 0.30) - wy);
		float dc = min(up, side);
		a = smoothstep(0.075, 0.0, abs(r - e * 0.95)) * 1.1;
		a += smoothstep(e - 0.45, e, r) * in_c * 0.30 + in_c * 0.10;
		a += smoothstep(0.012, -0.012, dc) * 0.62 + smoothstep(0.03, 0.0, abs(dc)) * 0.5;
		a *= 1.0 - smoothstep(0.45, 1.0, t);
	} else if (style == 10) {   // cerco de fogo: só a borda, tremendo
		float an = atan(p.y, p.x);
		float w = 0.050 + 0.018 * sin(an * 23.0 + TIME * 9.0) + 0.012 * sin(an * 41.0 - TIME * 14.0);
		a = smoothstep(w, w * 0.3, abs(r - 0.93)) * smoothstep(0.0, 0.08, t) * smoothstep(1.0, 0.95, t);
		a += 0.10 * smoothstep(0.75, 0.93, r) * step(r, 0.93);
	} else if (style == 11) {   // ímã: anéis fechando para o centro
		float q = fract(r * 2.5 + TIME * 1.6);
		a = smoothstep(0.75, 1.0, q) * step(r, 1.0) * (0.25 + 0.5 * r) * smoothstep(0.0, 0.1, t) * smoothstep(1.0, 0.85, t);
	} else if (style == 12) {   // vento: anéis abrindo
		float q = fract(TIME * 1.8 - r * 2.5);
		a = smoothstep(0.75, 1.0, 1.0 - q) * step(r, 1.0) * (0.55 - 0.3 * r) * smoothstep(0.0, 0.1, t) * smoothstep(1.0, 0.85, t);
	} else if (style == 13) {   // enchente: água que sobe, ondula e baixa
		float wave = 0.5 + 0.5 * sin(r * 38.0 - TIME * 3.5) * sin(atan(p.y, p.x) * 7.0 + TIME * 1.3);
		a = step(r, 1.0) * (0.42 + 0.16 * wave + 0.35 * smoothstep(0.96, 1.0, r)) * smoothstep(0.0, 0.08, t) * smoothstep(1.0, 0.8, t);
	} else if (style == 14) {   // Passo Mortal: risco que abre atrás dela e afina até sumir
		float y = UV.y;
		float w = mix(0.75, 0.10, smoothstep(0.0, 0.8, t)) * smoothstep(0.0, 0.25, y) * smoothstep(1.0, 0.88, y);
		float head = smoothstep(0.0, 0.35, t);
		a = smoothstep(w, w * 0.35, abs(p.x)) * step(1.0 - y, 1.0) * (0.35 + 0.65 * head) * (1.0 - t);
		a += smoothstep(0.10, 0.0, abs(p.x)) * smoothstep(0.0, 0.2, y) * smoothstep(1.0, 0.9, y) * (1.0 - t) * 0.8;
	} else if (style == 15) {   // Rajada de Cortes: cada corte risca o círculo em um ângulo
		a = smoothstep(0.035, 0.0, abs(r - 0.96)) * 0.55 * (1.0 - t) + 0.10 * step(r, 0.96) * (1.0 - t);
		for (int k = 0; k < cuts; k++) {
			float f = float(k);
			float age = (t - lead0 - lead1 * f) / (lead1 * 2.8);
			if (age > 0.0 && age < 1.0) {
				float q = ang0 + f * 2.17;
				vec2 e = vec2(p.x * cos(q) + p.y * sin(q), -p.x * sin(q) + p.y * cos(q));
				float bend = e.y - 0.30 * sin(f * 1.7) + 0.16 * e.x * e.x;
				float big = k == cuts - 1 ? 2.0 : 1.0;
				float w = 0.125 * big * (1.0 - age) * smoothstep(0.95, 0.2, abs(e.x));
				a += smoothstep(w, w * 0.2, abs(bend)) * step(e.x, -0.9 + age * 6.0) * step(r, 1.0) * (1.0 - age * age) * step(0.004, w) * 1.3;
			}
		}
	} else {
		float edge = max(step(0.90, abs(p.x)), step(0.97, abs(p.y)));
		a = 0.16 + 0.65 * edge + 0.30 * step(UV.y, t);
	}
	ALBEDO = col.rgb * (style == 2 || style == 5 ? 1.0 : 1.5);
	ALPHA = clamp(a * col.a, 0.0, 1.0);
}
