// Roślinność na wietrze. Wysokość nad ziemią steruje wychyleniem; szaleństwo dodaje skręt.
// Korony nad badaczem rzedną, żeby nie zasłaniały walki.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;

uniform vec4 albedo : source_color = vec4(1.0);
uniform float strength = 0.12;
uniform float ink = 1.0; // 0 = trawa: bez konturu, oświetlona jak ziemia
global uniform float madness;
global uniform vec3 hero_pos;
varying vec3 wp;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = max(w.y, 0.0);
	float t = TIME * 1.1 + w.x * 0.21 + w.z * 0.17;
	float amp = strength * h * (0.6 + 0.4 * sin(TIME * 0.23 + w.x * 0.03));
	vec3 off = vec3(sin(t) + 0.4 * sin(t * 2.7 + 1.3), 0.0, 0.6 * cos(t * 0.8)) * amp;
	off.xz += madness * 0.06 * h * vec2(sin(w.y * 1.9 + TIME * 2.1), cos(w.y * 1.6 + TIME * 1.7));
	VERTEX += (inverse(MODEL_MATRIX) * vec4(off, 0.0)).xyz;
	wp = w;
}

void fragment() {
	// kamera patrzy z południa i z góry: korona zasłania to, co stoi na północ od pnia
	float d = distance(wp.xz + vec2(0.0, -wp.y * 0.7), hero_pos.xz);
	float fade = smoothstep(3.0, 7.0, d) + step(wp.y, 1.6);
	float dither = fract(dot(floor(FRAGCOORD.xy), vec2(0.7548, 0.5698)));
	if (fade < dither) {
		discard;
	}
	ALBEDO = albedo.rgb;
	ROUGHNESS = mix(0.2, 1.0, ink);
	if (ink < 0.5) {
		NORMAL = normalize((VIEW_MATRIX * vec4(0.15, 1.0, 0.1, 0.0)).xyz);
	}
}
