// Movimento compartilhado entre o corpo e o contorno (têm de bater vértice a vértice).
// INSTANCE_CUSTOM: x = fase do passo, y = clarão de dano, z = movimento (0..1) + 2 * pose (0..15), w = queimando
// UV: x = tipo da parte + amplitude/2, y = atraso da fase. UV2: a junta em torno da qual a parte gira.
//   1 perna (com joelho)  2 cauda  3 asa  4 cabeça  5 braço que ataca  6 braço que balança  7 pata de caranguejo
uniform float wind = 0.0;
uniform float gallop = 0.0;   // quanto o tronco arfa
uniform float bob = 0.0;      // quanto o corpo sobe a cada passo

// f > 0 leva para a frente o que está pendurado na junta. p = (y, z)
vec2 bend(vec2 p, float f) {
	float s = sin(f), c = cos(f);
	return vec2(p.x * c + p.y * s, p.y * c - p.x * s);
}

vec3 deform(vec3 v, inout vec3 n, vec4 cus, vec2 uv, vec2 uv2, vec3 origin, float time) {
	float move = mod(cus.z, 2.0);
	float pose = floor(cus.z * 0.5) / 15.0;
	float ph = cus.x;
	int kind = int(floor(uv.x + 0.001));
	float amp = fract(uv.x) * 2.0;
	float a = ph + uv.y;
	if (kind == 1 || kind == 5 || kind == 6) {
		float swing = sin(a) * amp * move;
		vec2 p = v.yz - uv2;
		if (kind == 1) {
			float flex = max(0.0, cos(a)) * amp * 1.5 * move;   // o joelho dobra só quando a pata vai para a frente
			float knee = uv2.x * 0.48;
			if (p.x < -knee * 0.98) {
				p = bend(p + vec2(knee, 0.0), -flex) - vec2(knee, 0.0);
				n.yz = bend(n.yz, -flex);
			}
		} else if (kind == 5) {
			swing = mix(swing, 1.6, pose);
		}
		v.yz = bend(p, swing) + uv2;
		n.yz = bend(n.yz, swing);
	} else if (kind == 2) {
		float d = max(0.0, uv2.y - v.z);
		v.x += (sin(ph - d * 2.6) * 0.24 * move + sin(time * 2.2 + origin.x - d * 3.0) * 0.16) * d;
	} else if (kind == 3) {
		float side = sign(uv2.x);
		vec2 p = v.xy - uv2;
		float far = smoothstep(0.15, 0.6, abs(p.x));
		float up = mix(-1.25, 0.12 + sin(ph) * 0.8 - cos(ph) * 0.45 * far, move) * side;
		float s = sin(up), c = cos(up);
		v.xy = vec2(p.x * c - p.y * s, p.x * s + p.y * c) + uv2;
		n.xy = vec2(n.x * c - n.y * s, n.x * s + n.y * c);
	} else if (kind == 4) {
		float still = 1.0 - clamp(move * 4.0, 0.0, 1.0);
		float peck = smoothstep(0.55, 0.95, sin(time * 1.7 + origin.x * 2.3 + origin.z)) * amp * still;
		float f = sin(ph * 2.0 + uv.y) * 0.07 * move + peck + sin(time * 1.1 + origin.z) * 0.04 * still;
		v.yz = bend(v.yz - uv2, -f) + uv2;
	} else if (kind == 7) {
		float low = clamp((uv2.x - v.y) / max(uv2.x, 0.01), 0.0, 1.0);
		v.x += sin(a) * amp * move * low;
		v.y += max(0.0, cos(a)) * amp * 0.6 * move * low;
	}
	if (move > 0.0) {
		float f = sin(ph) * gallop * move;
		v.yz = bend(v.yz - vec2(0.5, 0.0), f) + vec2(0.5, 0.0);
		v.y += (0.5 + 0.5 * sin(ph * 2.0)) * bob * move;
	}
	if (wind > 0.0) {
		float s = sin(time * 1.4 + origin.x * 0.6 + origin.z * 0.4) + 0.5 * sin(time * 2.9 + origin.x);
		v.x += s * wind * v.y * v.y * 0.06;
	}
	return v;
}

// Copa ou prédio entre a câmera e o guaxinim: pontilha para ele nunca sumir.
uniform bool see_through = false;
uniform float fade_size = 1.0;
uniform vec3 hero = vec3(0.0, -100.0, 0.0);

bool hidden_by_fade(vec3 wp, vec3 cam, vec2 frag) {
	if (!see_through || wp.y < 0.9) return false;
	vec3 dir = cam - hero;
	float t = clamp(dot(wp - hero, dir) / dot(dir, dir), 0.0, 1.0);
	if (fade_size > 1.0 && wp.z < hero.z + 0.6) return false;   // parede atrás dele não precisa sumir
	float keep = smoothstep(1.4, 2.7, length(wp - (hero + dir * t)) / fade_size);
	vec2 px = floor(mod(frag, 4.0));
	float th = fract(dot(px, vec2(0.25, 0.3125)) + 0.5 * mod(px.x + px.y, 2.0));
	return keep < th * 0.95 + 0.04;
}
