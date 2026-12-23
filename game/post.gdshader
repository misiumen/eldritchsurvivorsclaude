// Rycina: kontur tuszu z głębi i normalnych, kreskowanie cieni zakotwiczone w świecie, sepia.
shader_type spatial;
render_mode unshaded, fog_disabled, depth_test_disabled, cull_disabled, shadows_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D normal_tex : hint_normal_roughness_texture, filter_nearest, repeat_disable;
global uniform float madness;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float lin_depth(vec2 uv, mat4 inv_proj) {
	vec4 v = inv_proj * vec4(uv * 2.0 - 1.0, texture(depth_tex, uv).r, 1.0);
	return -v.z / v.w;
}

void fragment() {
	vec2 px = 1.0 / VIEWPORT_SIZE;
	vec3 col = texture(screen_tex, SCREEN_UV).rgb;
	float d = lin_depth(SCREEN_UV, INV_PROJECTION_MATRIX);
	vec4 nr = texture(normal_tex, SCREEN_UV);
	vec3 n = nr.rgb;
	float soft = step(nr.a, 0.5); // trawa i zboża: bez konturu, inaczej robi się czarny gąszcz
	float de = 0.0;
	float ne = 0.0;
	vec2 offs[4] = { vec2(1.3, 0.0), vec2(-1.3, 0.0), vec2(0.0, 1.3), vec2(0.0, -1.3) };
	for (int i = 0; i < 4; i++) {
		vec2 uv = SCREEN_UV + offs[i] * px;
		de += abs(lin_depth(uv, INV_PROJECTION_MATRIX) - d);
		vec4 s = texture(normal_tex, uv);
		ne += distance(s.rgb, n);
		soft = max(soft, step(s.a, 0.5));
	}
	float edge = clamp(smoothstep(0.012, 0.03, de / d) + smoothstep(0.55, 1.1, ne) * 0.8, 0.0, 1.0) * (1.0 - soft * 0.9);

	// pozycja w świecie -> kreskowanie nie pływa po ekranie
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
	vec3 wp = (INV_VIEW_MATRIX * vec4(vp.xyz / vp.w, 1.0)).xyz;
	float lum = dot(col, vec3(0.3, 0.59, 0.11));
	float wob = madness * 0.35 * sin(wp.z * 2.0 + TIME * 1.7);
	float h1 = sin((wp.x + wp.z * 0.55 + wp.y * 0.8 + wob) * 21.0);
	float h2 = sin((wp.x * 0.55 - wp.z + wp.y * 0.8 - wob) * 21.0);
	// tylko prawdziwe cienie: jedna kreska w półcieniu, krzyżowa w głębokim
	float hatch = smoothstep(0.55, 0.95, h1) * smoothstep(0.075, 0.035, lum)
		+ smoothstep(0.6, 0.95, h2) * smoothstep(0.03, 0.012, lum);

	// sepia: zgaszone barwy, nasycony zostaje tylko kolor Mitów
	float sat = max(col.r, max(col.g, col.b)) - min(col.r, min(col.g, col.b));
	vec3 sep = lum * vec3(1.12, 0.98, 0.78);
	col = mix(sep, col, clamp(0.62 + sat * 1.4 + madness * 0.25, 0.0, 1.0));
	vec3 ink = vec3(0.035, 0.028, 0.024);
	col = mix(col, ink, clamp(hatch * 0.42, 0.0, 1.0));
	col = mix(col, ink, edge * 0.85);
	ALBEDO = col;
}
