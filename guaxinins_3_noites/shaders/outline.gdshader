shader_type spatial;
render_mode cull_front, unshaded, shadows_disabled;
#include "res://shaders/anim.gdshaderinc"

uniform float width = 0.035;
varying vec3 vcol;
varying vec3 wpos;

void vertex() {
	vcol = pow(COLOR.rgb, vec3(2.2));
	VERTEX = deform(VERTEX, INSTANCE_CUSTOM, MODEL_MATRIX[3].xyz, TIME) + NORMAL * width;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (hidden_by_fade(wpos, CAMERA_POSITION_WORLD, FRAGCOORD.xy)) discard;
	ALBEDO = vcol * 0.10 + vec3(0.012, 0.008, 0.02);
}
