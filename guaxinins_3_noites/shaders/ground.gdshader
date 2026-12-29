shader_type spatial;

uniform sampler2D splat : filter_linear, repeat_disable; // R caminho/rua, G praça, B terra
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float half_size = 125.0;
uniform int soil = 0;          // 0 parque, 1 cidade, 2 praia, 3 ferro-velho
uniform float turn = 0.0;      // gira as regiões do parque
uniform vec3 shore = vec3(-54.0, 6.0, 0.0);   // praia: linha do mar (z, balanço, fase)
uniform vec3 grass_a : source_color = vec3(0.36, 0.62, 0.27);
uniform vec3 grass_b : source_color = vec3(0.47, 0.72, 0.31);
uniform vec3 grass_c : source_color = vec3(0.27, 0.52, 0.27);
uniform vec3 path_c : source_color = vec3(0.86, 0.72, 0.50);
uniform vec3 plaza_c : source_color = vec3(0.78, 0.72, 0.70);
varying vec3 wpos;

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

// Calçada portuguesa em ondas, com as pedrinhas aparecendo de perto
vec3 waves(vec2 p, vec3 lit, vec3 dark, float n) {
	float w = fract((p.y + sin(p.x * 0.85) * 0.75) / 3.0);
	float k = smoothstep(0.0, 0.03, w) * smoothstep(0.50, 0.47, w);
	vec2 st = floor(p * 5.0);
	float tone = fract(sin(dot(st, vec2(12.9, 78.2))) * 437.5);
	return mix(lit, dark, k) * (0.90 + 0.14 * tone + 0.06 * n);
}

float coast(float x) { return shore.x + sin(x * 0.045 + shore.z) * shore.y + sin(x * 0.11 + shore.z * 2.0) * 1.5; }

void fragment() {
	vec2 p = wpos.xz;
	float n1 = texture(noise, p * 0.012).r;
	float n2 = texture(noise, p * 0.05 + 0.37).r;
	float n3 = texture(noise, p * 0.21).r;
	float soft = soil == 1 ? 0.0 : 1.3;
	vec2 uv = (p + (vec2(n2, n3) - 0.5) * soft) / (half_size * 2.0) + 0.5;
	vec3 s = texture(splat, uv).rgb;
	float path = smoothstep(0.46, 0.54, s.r);
	float edge = smoothstep(0.22, 0.46, s.r) * (1.0 - path);
	float plaza = smoothstep(0.48, 0.52, s.g);
	float dirt = smoothstep(0.44, 0.56, s.b);
	vec3 g;
	float shine = 0.0;
	if (soil == 1) {
		vec2 b = abs(fract(p * 0.5) - 0.5);
		float joint = smoothstep(0.46, 0.49, max(b.x, b.y));
		float tone = fract(sin(dot(floor(p * 0.5), vec2(12.9, 78.2))) * 437.5);
		g = vec3(0.56, 0.53, 0.50) * (0.90 + 0.14 * tone) * (1.0 - joint * 0.28);
		g *= 1.0 - 0.16 * step(0.60, n2);                                // manchas de uso
		vec3 road = vec3(0.165, 0.170, 0.200) * (0.90 + 0.22 * step(0.52, n3) - 0.10 * step(0.62, n2));
		g = mix(g, vec3(0.80, 0.77, 0.70), smoothstep(0.30, 0.36, s.r) * (1.0 - path));   // meio-fio
		g = mix(g, road, path);
		g = mix(g, waves(p, vec3(0.80, 0.77, 0.72), vec3(0.30, 0.29, 0.33), n3), plaza);
		g = mix(g, vec3(0.30, 0.25, 0.24) * (0.85 + 0.3 * step(0.5, n3)), dirt * 0.72);
	} else if (soil == 2) {
		float c = coast(p.x);
		float inland = smoothstep(26.0, 30.0, p.y + (n1 - 0.5) * 26.0 + (n2 - 0.5) * 8.0);
		g = vec3(0.93, 0.80, 0.55) * (0.93 + 0.08 * step(0.5, n2) + 0.05 * step(0.55, n3));
		vec3 gr = mix(grass_a, grass_b, smoothstep(0.47, 0.53, n1 * 0.6 + n2 * 0.4)) * 1.02;
		g = mix(g, gr, inland);
		g = mix(g, waves(p, vec3(0.86, 0.83, 0.78), vec3(0.24, 0.24, 0.29), n3), path);
		g = mix(g, waves(p.yx, vec3(0.86, 0.83, 0.78), vec3(0.45, 0.62, 0.72), n3), plaza);
		g = mix(g, vec3(0.62, 0.46, 0.28) * (0.88 + 0.25 * step(0.5, n3)), dirt * 0.8);
		// Mar: a onda avança e recua, com espuma na beirada e areia molhada atrás
		float tide = sin(TIME * 0.7 + p.x * 0.05) * 1.1 + sin(TIME * 0.43 + p.x * 0.13) * 0.5 + (n2 - 0.5) * 1.6;
		float depth = c + tide - p.y;
		g = mix(g, g * vec3(0.72, 0.68, 0.66), smoothstep(-3.6, -2.2, depth));
		vec3 sea = mix(vec3(0.30, 0.78, 0.80), vec3(0.07, 0.40, 0.62), smoothstep(0.0, 22.0, depth + (n1 - 0.5) * 8.0));
		float glint = step(0.62, texture(noise, p * 0.09 + vec2(TIME * 0.012, TIME * 0.02)).r);
		sea += glint * 0.10;
		float foam = smoothstep(0.0, 0.12, depth) * smoothstep(1.1 + n3, 0.7 + n3, depth);
		float crest = fract(depth * 0.085 - TIME * 0.07);
		foam = max(foam, smoothstep(0.93, 0.98, crest) * step(0.42, n2) * smoothstep(3.0, 6.0, depth));
		g = mix(g, mix(sea, vec3(0.97), foam), smoothstep(0.0, 0.10, depth));
	} else if (soil == 3) {
		g = mix(vec3(0.47, 0.36, 0.27), vec3(0.55, 0.43, 0.31), smoothstep(0.47, 0.53, n1 * 0.5 + n2 * 0.5));
		g *= 0.94 + 0.12 * step(0.55, n3);
		g = mix(g, vec3(0.37, 0.45, 0.24), smoothstep(0.62, 0.66, n2) * 0.8);                 // mato
		float oil = smoothstep(0.66, 0.70, texture(noise, p * 0.033 + 0.71).r);
		g = mix(g, vec3(0.13, 0.12, 0.17), oil * 0.75);
		g = mix(g, vec3(0.66, 0.56, 0.43) * (0.94 + 0.10 * step(0.52, n3)), path);
		vec2 b = abs(fract(p * 0.36) - 0.5);
		vec3 slab = vec3(0.60, 0.59, 0.60) * (0.9 + 0.12 * step(0.5, n3)) * (1.0 - 0.3 * smoothstep(0.45, 0.48, max(b.x, b.y)));
		g = mix(g, slab, plaza);
		g = mix(g, vec3(0.28, 0.20, 0.16) * (0.85 + 0.3 * step(0.5, n3)), dirt * 0.85);
	} else {
		g = mix(grass_a, grass_b, smoothstep(0.47, 0.53, n1 * 0.6 + n2 * 0.4));
		g = mix(g, grass_c, smoothstep(0.60, 0.64, n2) * 0.75);
		g *= 0.95 + 0.10 * step(0.55, n3);
		// regiões: cerejeiras, outono, pinheiral, bosque
		float ang = fract((atan(p.y, p.x) + turn + sin(length(p) * 0.07) * 0.25) / 6.28318 + (n2 - 0.5) * 0.03) * 4.0;
		float far = smoothstep(14.0, 26.0, length(p) + n2 * 6.0);
		vec3 tints[4] = vec3[](vec3(1.16, 1.02, 1.10), vec3(1.42, 1.02, 0.62), vec3(0.72, 0.98, 1.12), vec3(1.0));
		int q0 = int(floor(ang)) % 4;
		vec3 tint = mix(tints[q0], tints[(q0 + 1) % 4], smoothstep(0.92, 1.0, fract(ang)));
		g *= mix(vec3(1.0), tint, far);
		vec3 pc = path_c * (0.92 + 0.16 * step(0.52, n3));
		g = mix(g, grass_c * 0.85, edge * 0.55);
		g = mix(g, pc, path);
		vec2 polar = vec2(length(p) * 0.75, atan(p.y, p.x) * 3.8197 * max(1.0, floor(length(p) * 0.75)) * 0.5);
		polar.y += 0.5 * mod(floor(polar.x), 2.0);
		vec2 b = abs(fract(polar) - 0.5);
		float joint = max(smoothstep(0.43, 0.47, b.x), smoothstep(0.44, 0.48, b.y));
		float tone = fract(sin(dot(floor(polar), vec2(12.9, 78.2))) * 437.5);
		vec3 tile = plaza_c * (0.86 + 0.22 * tone);
		g = mix(g, mix(tile, plaza_c * 0.55, joint), plaza);
		g = mix(g, vec3(0.42, 0.24, 0.13) * (0.85 + 0.3 * step(0.5, n3)), dirt * 0.85);
	}
	ALBEDO = g;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float nl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	DIFFUSE_LIGHT += smoothstep(0.0, 0.55, nl) * ATTENUATION * LIGHT_COLOR / PI;
}
