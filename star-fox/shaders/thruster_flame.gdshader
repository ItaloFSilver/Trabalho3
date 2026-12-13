shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, shadows_disabled;

uniform vec4 core_color : source_color = vec4(0.88, 0.98, 1.0, 1.0);
uniform vec4 mid_color : source_color = vec4(0.18, 0.65, 1.0, 1.0);
uniform vec4 tip_color : source_color = vec4(0.06, 0.20, 0.95, 1.0);
uniform float energy : hint_range(0.5, 10.0) = 3.8;
uniform float flame_speed : hint_range(1.0, 40.0) = 24.0;
uniform float flame_length_scale : hint_range(0.5, 2.5) = 1.0;

varying float v_t;
varying float v_ring;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	// CylinderMesh de altura 2.6: y = -1.3 (base fixa no bocal) até y = +1.3 (ponta)
	v_t = clamp((VERTEX.y + 1.3) / 2.6, 0.0, 1.0);
	float angle = atan(VERTEX.x, VERTEX.z);
	v_ring = sin(angle * 2.0) * 1.5 + cos(angle) * 0.8;

	float flicker = 0.93 + 0.11 * sin(TIME * 42.0);
	VERTEX.y = -1.3 + (v_t * 2.6 * flame_length_scale * flicker);

	float wobble = (noise(vec2(v_ring, v_t * 4.0 - TIME * flame_speed)) - 0.5) * 0.14 * v_t;
	VERTEX.x += wobble;
	VERTEX.z += wobble;
}

void fragment() {
	float n1 = noise(vec2(v_ring * 1.4, v_t * 6.5 - TIME * flame_speed));
	float n2 = noise(vec2(v_ring * 2.8 + 3.1, v_t * 12.0 - TIME * flame_speed * 1.45));
	float plasma = mix(n1, n2, 0.45);

	float fresnel = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float edge_soft = pow(clamp(fresnel, 0.0, 1.0), 1.3);

	float length_fade = pow(clamp(1.0 - v_t, 0.0, 1.0), 1.2);
	float dynamic_cut = smoothstep(0.0, 0.25, length_fade * (0.65 + 0.55 * plasma));

	vec3 col = mix(core_color.rgb, mid_color.rgb, smoothstep(0.0, 0.36, v_t));
	col = mix(col, tip_color.rgb, smoothstep(0.32, 0.95, v_t));

	ALBEDO = col * energy * (0.82 + 0.38 * plasma);
	ALPHA = clamp(edge_soft * length_fade * dynamic_cut, 0.0, 1.0);
}
