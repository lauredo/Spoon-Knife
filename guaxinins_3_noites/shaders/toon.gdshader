shader_type spatial;
#include "res://shaders/anim.gdshaderinc"

// Cor por vértice; o alfa do vértice abaixo de 1 vira brilho próprio (olhos, lâmpadas, janelas).
uniform vec3 tint : source_color = vec3(1.0);
uniform float flash = 0.0;
uniform float glow = 0.0;      // 0..1: liga as partes brilhantes (à noite)
uniform float glow_always = 0.0;

varying vec3 vcol;
varying float vglow;
varying vec2 vfx;
varying vec3 wpos;

void vertex() {
	vcol = pow(COLOR.rgb, vec3(2.2));
	vglow = 1.0 - COLOR.a;
	vfx = INSTANCE_CUSTOM.yw;
	vec3 nn = NORMAL;
	VERTEX = deform(VERTEX, nn, INSTANCE_CUSTOM, UV, UV2, MODEL_MATRIX[3].xyz, TIME);
	NORMAL = nn;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (hidden_by_fade(wpos, CAMERA_POSITION_WORLD, FRAGCOORD.xy)) discard;
	vec3 c = vcol * tint;
	if (vfx.y < -0.5) c = mix(c, vec3(0.35, 0.75, 1.0), 0.65);   // congelado
	float f = clamp(max(flash, vfx.x), 0.0, 1.0);
	ALBEDO = mix(c, vec3(1.0), f);
	ROUGHNESS = 0.9;
	SPECULAR = 0.1;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = c * rim * 0.35 + vec3(1.0) * f * 0.5
		+ c * vglow * max(glow, glow_always) * 3.0
		+ vec3(1.0, 0.28, 0.04) * max(vfx.y, 0.0) * (0.35 + 0.25 * sin(TIME * 22.0 + wpos.x * 9.0));
}

void light() {
	float nl = dot(NORMAL, LIGHT);
	float band = smoothstep(-0.02, 0.10, nl) * 0.72 + smoothstep(0.42, 0.56, nl) * 0.28;
	DIFFUSE_LIGHT += band * ATTENUATION * LIGHT_COLOR / PI;
}
