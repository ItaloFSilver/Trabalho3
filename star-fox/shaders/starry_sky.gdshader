shader_type sky;
render_mode use_debanding;

// Céu noturno procedural: gradiente, estrelas em camadas com cintilar,
// faixa de Via Láctea e lua. Não usa texturas.

group_uniforms Ceu;
uniform vec3 sky_top_color : source_color = vec3(0.004, 0.007, 0.022);
uniform vec3 sky_horizon_color : source_color = vec3(0.025, 0.04, 0.09);
uniform vec3 ground_color : source_color = vec3(0.01, 0.012, 0.02);
uniform float horizon_blend : hint_range(0.01, 1.0) = 0.3;

group_uniforms Estrelas;
uniform float star_density : hint_range(0.0, 1.0) = 0.01;
uniform float star_brightness : hint_range(0.0, 10.0) = 2.5;
uniform float star_scale : hint_range(20.0, 400.0) = 120.0;
uniform float twinkle_speed : hint_range(0.0, 10.0) = 2.0;
uniform float twinkle_amount : hint_range(0.0, 1.0) = 0.45;

group_uniforms ViaLactea;
uniform vec3 milky_way_color : source_color = vec3(0.22, 0.2, 0.38);
uniform float milky_way_strength : hint_range(0.0, 2.0) = 0.25;
uniform vec3 milky_way_axis = vec3(0.35, 0.55, 0.75);

group_uniforms Lua;
uniform vec3 moon_direction = vec3(0.35, 0.3, -1.0);
uniform vec3 moon_color : source_color = vec3(0.95, 0.93, 0.86);
uniform float moon_brightness : hint_range(0.0, 10.0) = 2.0;
uniform float moon_size : hint_range(0.005, 0.2) = 0.04;
uniform float moon_glow : hint_range(0.0, 2.0) = 0.5;
group_uniforms;

vec3 hash33(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(hash13(i), hash13(i + vec3(1.0, 0.0, 0.0)), f.x);
	float b = mix(hash13(i + vec3(0.0, 1.0, 0.0)), hash13(i + vec3(1.0, 1.0, 0.0)), f.x);
	float c = mix(hash13(i + vec3(0.0, 0.0, 1.0)), hash13(i + vec3(1.0, 0.0, 1.0)), f.x);
	float d = mix(hash13(i + vec3(0.0, 1.0, 1.0)), hash13(i + vec3(1.0, 1.0, 1.0)), f.x);
	return mix(mix(a, b, f.y), mix(c, d, f.y), f.z);
}

float fbm(vec3 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int k = 0; k < 4; k++) {
		v += amp * noise3(p);
		p *= 2.03;
		amp *= 0.5;
	}
	return v;
}

// Uma camada de estrelas: a direção é dividida em células 3D e cada célula
// pode conter uma estrela em posição aleatória.
vec3 star_layer(vec3 dir, float scale, float density, float size, float t) {
	vec3 p = dir * scale;
	vec3 cell = floor(p);
	vec3 rnd = hash33(cell);
	if (rnd.x > density) {
		return vec3(0.0);
	}
	vec3 star_pos = cell + 0.25 + 0.5 * hash33(cell + 17.0);
	vec3 star_dir = normalize(star_pos);
	float d = length(dir - star_dir) * scale;
	float core = 1.0 - smoothstep(0.0, size, d);
	core *= core;
	float phase = t * twinkle_speed * (0.5 + rnd.y * 2.0) + rnd.z * 6.2831;
	float twinkle = 1.0 - twinkle_amount * (0.5 + 0.5 * sin(phase));
	float bright = mix(0.3, 1.0, rnd.y * rnd.y);
	vec3 tint = mix(vec3(0.75, 0.85, 1.0), vec3(1.0, 0.9, 0.75), rnd.z);
	return tint * core * bright * twinkle;
}

void sky() {
	vec3 dir = EYEDIR;
	float h = dir.y;

	// Gradiente do céu
	vec3 col = mix(sky_horizon_color, sky_top_color, smoothstep(0.0, horizon_blend, h));
	col = mix(ground_color, col, smoothstep(-0.05, 0.0, h));

	// Lua: distância angular até a direção da lua
	vec3 md = normalize(moon_direction);
	float ang = acos(clamp(dot(dir, md), -1.0, 1.0));
	float disc = 1.0 - smoothstep(moon_size * 0.92, moon_size, ang);
	col += moon_color * moon_glow * 0.35 * exp(-max(ang - moon_size, 0.0) * 18.0);

	if (!AT_CUBEMAP_PASS) {
		float above = smoothstep(-0.02, 0.12, h);

		// Via Láctea: faixa em torno de um grande círculo, recortada por ruído
		float band = exp(-pow(dot(dir, normalize(milky_way_axis)), 2.0) / 0.035);
		float clouds = smoothstep(0.35, 0.85, fbm(dir * 4.0));
		col += milky_way_color * milky_way_strength * band * clouds * above;

		// Estrelas em três camadas; as menores se concentram na Via Láctea
		vec3 stars = star_layer(dir, star_scale, star_density, 0.3, TIME);
		stars += 0.4 * star_layer(dir, star_scale * 2.1, star_density * (0.3 + 0.7 * band), 0.28, TIME + 3.0);
		stars += 0.2 * star_layer(dir, star_scale * 4.3, star_density * band * 0.8, 0.3, TIME + 7.0);
		col += stars * star_brightness * above * (1.0 - disc);
	}

	// Disco da lua com manchas e escurecimento na borda
	float r = clamp(ang / moon_size, 0.0, 1.0);
	float limb = sqrt(1.0 - r * r);
	float shade = mix(0.7, 1.0, fbm(dir * 90.0));
	vec3 moon = moon_color * moon_brightness * shade * (0.6 + 0.4 * limb);
	col = mix(col, moon, disc);

	COLOR = col;
}
