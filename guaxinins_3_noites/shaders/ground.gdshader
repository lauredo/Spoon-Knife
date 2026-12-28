shader_type spatial;

uniform sampler2D splat : filter_linear, repeat_disable; // R caminho, G praça
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float half_size = 125.0;
uniform vec3 grass_a : source_color = vec3(0.36, 0.62, 0.27);
uniform vec3 grass_b : source_color = vec3(0.47, 0.72, 0.31);
uniform vec3 grass_c : source_color = vec3(0.27, 0.52, 0.27);
uniform vec3 path_c : source_color = vec3(0.86, 0.72, 0.50);
uniform vec3 plaza_c : source_color = vec3(0.78, 0.72, 0.70);
varying vec3 wpos;

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 p = wpos.xz;
	float n1 = texture(noise, p * 0.012).r;
	float n2 = texture(noise, p * 0.05 + 0.37).r;
	float n3 = texture(noise, p * 0.21).r;
	vec3 g = mix(grass_a, grass_b, smoothstep(0.47, 0.53, n1 * 0.6 + n2 * 0.4));
	g = mix(g, grass_c, smoothstep(0.60, 0.64, n2) * 0.75);
	g *= 0.95 + 0.10 * step(0.55, n3);
	// regiões: cerejeiras, outono, pinheiral, bosque
	float ang = fract((atan(p.y, p.x) + sin(length(p) * 0.07) * 0.25) / 6.28318 + (n2 - 0.5) * 0.03) * 4.0;
	float far = smoothstep(14.0, 26.0, length(p) + n2 * 6.0);
	vec3 tints[4] = vec3[](vec3(1.16, 1.02, 1.10), vec3(1.42, 1.02, 0.62), vec3(0.72, 0.98, 1.12), vec3(1.0));
	int q0 = int(floor(ang)) % 4;
	vec3 tint = mix(tints[q0], tints[(q0 + 1) % 4], smoothstep(0.92, 1.0, fract(ang)));
	g *= mix(vec3(1.0), tint, far);
	vec2 uv = (p + (vec2(n2, n3) - 0.5) * 1.3) / (half_size * 2.0) + 0.5;
	vec3 s = texture(splat, uv).rgb;
	float path = smoothstep(0.46, 0.54, s.r);
	float edge = smoothstep(0.22, 0.46, s.r) * (1.0 - path);
	vec3 pc = path_c * (0.92 + 0.16 * step(0.52, n3));
	g = mix(g, grass_c * 0.85, edge * 0.55);
	g = mix(g, pc, path);
	float plaza = smoothstep(0.48, 0.52, s.g);
	vec2 polar = vec2(length(p) * 0.75, atan(p.y, p.x) * 3.8197 * max(1.0, floor(length(p) * 0.75)) * 0.5);
	polar.y += 0.5 * mod(floor(polar.x), 2.0);
	vec2 b = abs(fract(polar) - 0.5);
	float joint = max(smoothstep(0.43, 0.47, b.x), smoothstep(0.44, 0.48, b.y));
	float tone = fract(sin(dot(floor(polar), vec2(12.9, 78.2))) * 437.5);
	vec3 tile = plaza_c * (0.86 + 0.22 * tone);
	g = mix(g, mix(tile, plaza_c * 0.55, joint), plaza);
	float dirt = smoothstep(0.44, 0.56, s.b);
	g = mix(g, vec3(0.42, 0.24, 0.13) * (0.85 + 0.3 * step(0.5, n3)), dirt * 0.85);
	ALBEDO = g;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float nl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	DIFFUSE_LIGHT += smoothstep(0.0, 0.55, nl) * ATTENUATION * LIGHT_COLOR / PI;
}
