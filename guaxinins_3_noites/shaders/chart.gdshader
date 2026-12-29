shader_type canvas_item;
// O mapa visto de cima: chão, névoa, próximo círculo. Os símbolos são desenhados por cima (chart.gd).
uniform sampler2D tex : filter_linear_mipmap, repeat_disable;
uniform vec2 eye = vec2(0.0);
uniform float span = 52.0;       // metros do centro até a borda do desenho
uniform float half_map = 108.0;
uniform vec3 zone = vec3(0.0, 0.0, 999.0);
uniform vec3 next = vec3(0.0, 0.0, 999.0);
uniform float night = 0.0;
uniform bool disc = true;

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	vec2 p = eye + q * span;
	vec2 m = abs(p);
	vec3 c = texture(tex, p / (half_map * 2.0) + 0.5).rgb;
	c = mix(c, c * vec3(0.42, 0.48, 0.85), night * 0.7);
	float px = span * 0.011;
	float out_map = max(m.x, m.y) - half_map;
	c = mix(c, vec3(0.95, 0.91, 0.84), smoothstep(px, 0.0, abs(out_map)));
	c = mix(c, vec3(0.14, 0.11, 0.20), smoothstep(0.0, px, out_map));
	float d = distance(p, zone.xy) - zone.z;
	if (out_map > 0.0) { d = -99.0; }   // fora do mapa não se pinta névoa
	float weave = 0.5 + 0.5 * sin((p.x + p.y) * 1.1 / (span / 52.0) + TIME * 1.5);
	c = mix(c, mix(vec3(0.24, 0.12, 0.46), vec3(0.36, 0.20, 0.62), weave), smoothstep(0.0, px, d) * 0.78);
	c = mix(c, vec3(0.90, 0.60, 1.0), smoothstep(px * 1.6, px * 0.6, abs(d)));
	float e = distance(p, next.xy) - next.z;
	float dash = step(0.38, fract(atan(p.y - next.y, p.x - next.x) * 5.5));
	c = mix(c, vec3(1.0), smoothstep(px * 1.4, px * 0.5, abs(e)) * dash);
	COLOR = vec4(c, disc ? smoothstep(1.0, 0.985, length(q)) : 1.0);
}
