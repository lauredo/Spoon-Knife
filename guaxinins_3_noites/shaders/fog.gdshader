shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// A névoa que fecha em volta do chefe. Três camadas em alturas diferentes dão volume.
uniform vec3 zone = vec3(0.0, 0.0, 999.0);   // centro (x, z) e raio
uniform float level = 0.0;                   // 0 chão, 1 meio, 2 alto
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
varying vec3 wpos;

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 p = wpos.xz;
	float d = distance(p, zone.xy) - zone.z;
	if (d < -3.0) { discard; }
	float n1 = texture(noise, p * 0.021 + vec2(TIME * 0.012, TIME * 0.007) + level * 0.31).r;
	float n2 = texture(noise, p * 0.055 - vec2(TIME * 0.016, TIME * -0.011) + level * 0.17).r;
	float n = n1 * 0.6 + n2 * 0.4;
	d += (n - 0.5) * 5.0;
	float body = smoothstep(0.0, 4.0 + level * 2.0, d);
	float puff = smoothstep(0.36, 0.62, n);
	vec3 deep = vec3(0.13, 0.06, 0.28);
	vec3 c = mix(deep, vec3(0.47, 0.27, 0.78), puff * 0.75);
	float a = body * (level < 0.5 ? 0.80 : mix(0.10, 0.42, puff));
	if (level < 0.5) {   // a beirada acende, para ninguém pisar sem ver
		float rim = smoothstep(1.1, 0.0, abs(d));
		c = mix(c, vec3(0.93, 0.66, 1.0), rim);
		a = max(a, rim * 0.95);
	}
	ALBEDO = c;
	ALPHA = a;
}
