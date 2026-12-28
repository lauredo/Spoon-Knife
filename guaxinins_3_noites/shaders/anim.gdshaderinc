// Deformação compartilhada entre o corpo e o contorno (têm de bater vértice a vértice).
// INSTANCE_CUSTOM: x = fase do passo, y = clarão de dano, z = força do pulinho, w = queimando
uniform float wind = 0.0;

vec3 deform(vec3 v, vec4 cus, vec3 origin, float time) {
	float hop = abs(sin(cus.x));
	v.y *= 1.0 + (hop - 0.5) * 0.20 * cus.z;
	v.xz *= 1.0 - (hop - 0.5) * 0.12 * cus.z;
	v.x += sin(cus.x) * 0.10 * cus.z * v.y;
	v.y += hop * 0.22 * cus.z;
	if (wind > 0.0) {
		float s = sin(time * 1.4 + origin.x * 0.6 + origin.z * 0.4) + 0.5 * sin(time * 2.9 + origin.x);
		v.x += s * wind * v.y * v.y * 0.06;
	}
	return v;
}

// Copa entre a câmera e o guaxinim: pontilha para ele nunca sumir.
uniform bool see_through = false;
uniform vec3 hero = vec3(0.0, -100.0, 0.0);

bool hidden_by_fade(vec3 wp, vec3 cam, vec2 frag) {
	if (!see_through || wp.y < 0.9) return false;
	vec3 dir = cam - hero;
	float t = clamp(dot(wp - hero, dir) / dot(dir, dir), 0.0, 1.0);
	float keep = smoothstep(1.4, 2.7, length(wp - (hero + dir * t)));
	vec2 px = floor(mod(frag, 4.0));
	float th = fract(dot(px, vec2(0.25, 0.3125)) + 0.5 * mod(px.x + px.y, 2.0));
	return keep < th * 0.95 + 0.04;
}
