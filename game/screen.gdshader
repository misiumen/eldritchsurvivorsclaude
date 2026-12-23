// Warstwa papieru nad obrazem 3D: ziarno, winieta, rozszczepienie przy utracie poczytalności, rana.
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform float hurt = 0.0;
uniform float blur = 0.0; // rozmycie tła pod ekranami wyboru
global uniform float madness;

float rnd(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	float m = smoothstep(0.3, 1.0, madness);
	uv += c * dot(c, c) * m * 0.12 * sin(TIME * 0.9);
	uv.x += sin(uv.y * 38.0 + TIME * 2.3) * 0.0018 * m;
	float ab = (0.0012 + 0.006 * m) * length(c);
	vec3 col;
	if (blur > 0.01) {
		col = vec3(0.0);
		for (int i = 0; i < 12; i++) {
			float a = float(i) * 0.5236;
			col += texture(screen_tex, uv + vec2(cos(a), sin(a)) * blur * 0.006 * (1.0 + float(i % 3))).rgb;
		}
		col /= 12.0;
		float l = dot(col, vec3(0.3, 0.59, 0.11));
		col = mix(col, l * vec3(0.9, 0.78, 0.6), 0.7 * blur) * (1.0 - 0.45 * blur);
	} else {
		col = vec3(texture(screen_tex, uv + c * ab).r, texture(screen_tex, uv).g, texture(screen_tex, uv - c * ab).b);
	}
	float g = rnd(floor(FRAGCOORD.xy / 1.5) + floor(TIME * 18.0));
	col += (g - 0.5) * 0.045;
	float fib = rnd(vec2(floor(FRAGCOORD.x / 2.0), floor(FRAGCOORD.y / 37.0)));
	col *= 0.985 + fib * 0.03;
	float vig = smoothstep(0.38, 0.95, length(c * vec2(1.0, 0.82)));
	col = mix(col, vec3(0.02, 0.015, 0.012), vig * 0.72);
	col = mix(col, vec3(0.35, 0.02, 0.01), vig * hurt * 0.8);
	col = mix(col, col * vec3(0.72, 1.08, 0.9), m * 0.5);
	COLOR = vec4(col, 1.0);
}
