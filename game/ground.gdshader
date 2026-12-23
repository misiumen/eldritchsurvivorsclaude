// Ziemia Dunwich: trawa, zeschłe łaty, drogi, zaorane pola, ziemia cmentarna. Mapa stref w `zones`.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

uniform sampler2D zones : filter_linear, repeat_disable; // R droga, G pole, B cmentarz
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float world_size = 260.0;
global uniform float madness;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float n1 = texture(noise, p * 0.011).r;
	float n2 = texture(noise, p * 0.06 + 0.37).r;
	float n3 = texture(noise, p * 0.31).r;
	vec3 z = texture(zones, (p + (vec2(n2, n3) - 0.5) * 2.4) / world_size + 0.5).rgb;
	vec3 grass = mix(vec3(0.17, 0.24, 0.11), vec3(0.33, 0.3, 0.13), smoothstep(0.35, 0.7, n1));
	grass *= 0.75 + n3 * 0.5;
	vec3 dirt = mix(vec3(0.3, 0.23, 0.15), vec3(0.42, 0.34, 0.23), n2) * (0.8 + n3 * 0.4);
	float furrow = 0.72 + 0.28 * smoothstep(-0.2, 0.6, sin(p.x * 4.2 + n2 * 1.5));
	vec3 field = vec3(0.26, 0.18, 0.11) * furrow;
	vec3 grave = mix(vec3(0.15, 0.17, 0.13), vec3(0.22, 0.2, 0.16), n2);
	vec3 col = grass;
	col = mix(col, grave, smoothstep(0.3, 0.7, z.b));
	col = mix(col, field, smoothstep(0.35, 0.65, z.g));
	col = mix(col, dirt, smoothstep(0.32, 0.62, z.r + (n3 - 0.5) * 0.35));
	// szaleństwo: żyły koloru nie z tej ziemi
	float vein = smoothstep(0.035, 0.0, abs(texture(noise, p * 0.02 + TIME * 0.004).r - 0.5)) * n2;
	ALBEDO = col;
	EMISSION = vec3(0.25, 1.0, 0.55) * vein * smoothstep(0.25, 0.9, madness) * 0.9;
	ROUGHNESS = 1.0;
}
