class_name PlanetShaders
extends RefCounted
## Filtros (shaders) que dan a cada planeta su estilo. Se aplican SOLO al escenario;
## la cuadrilla y la interfaz quedan iguales en todos los planetas.

const COMMON := """
shader_type canvas_item;
// Imagen del escenario (la misma que TEXTURE): se pasa como uniform para poder usarla en funciones.
uniform sampler2D src : filter_linear, repeat_disable;
float lum(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
vec2 hash2(vec2 p) { return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { float v = 0.0; float a = 0.5; for (int i = 0; i < 4; i++) { v += a * noise(p); p *= 2.03; a *= 0.5; } return v; }
float edge(sampler2D t, vec2 uv, vec2 px) {
	float tl = lum(texture(t, uv + px * vec2(-1, -1)).rgb); float tc = lum(texture(t, uv + px * vec2(0, -1)).rgb);
	float tr = lum(texture(t, uv + px * vec2(1, -1)).rgb);  float ml = lum(texture(t, uv + px * vec2(-1, 0)).rgb);
	float mr = lum(texture(t, uv + px * vec2(1, 0)).rgb);   float bl = lum(texture(t, uv + px * vec2(-1, 1)).rgb);
	float bc = lum(texture(t, uv + px * vec2(0, 1)).rgb);   float br = lum(texture(t, uv + px * vec2(1, 1)).rgb);
	float gx = -tl - 2.0 * ml - bl + tr + 2.0 * mr + br;
	float gy = -tl - 2.0 * tc - tr + bl + 2.0 * bc + br;
	return length(vec2(gx, gy));
}
"""

const BODIES := {
	# Tierra · Gea: cerámica griega de figuras negras
	"greek": """
void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec3 c = texture(src, UV).rgb;
	float l = lum(c);
	float e = edge(src, UV, px * 1.5);
	vec3 clay = vec3(0.82, 0.45, 0.24);
	vec3 blk = vec3(0.09, 0.06, 0.05);
	vec3 cream = vec3(0.96, 0.86, 0.66);
	vec3 col = l < 0.30 ? blk : (l < 0.62 ? clay : mix(clay, cream, 0.7));
	if (l < 0.30 && e > 0.10) col = mix(blk, clay, 0.75);
	if (l >= 0.30 && e > 0.28) col = blk;
	col *= 0.92 + 0.08 * fbm(UV * vec2(300.0, 500.0));
	COLOR = vec4(col, 1.0);
}""",
	# Marte · Marte: mosaico romano de teselas
	"mosaic": """
void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	float tile = 11.0;
	vec2 p = UV / px;
	float row = floor(p.y / tile);
	float shift = mod(row, 2.0) * tile * 0.5;
	vec2 q = vec2(p.x + shift, p.y);
	vec2 cell = floor(q / tile);
	vec2 f = fract(q / tile);
	vec2 center = (cell + 0.5) * tile - vec2(shift, 0.0);
	vec3 c = texture(src, center * px).rgb;
	c = c * (0.9 + 0.25 * hash(cell)) + 0.05;
	vec2 j = (hash2(cell) - 0.5) * 0.14;
	float m = 0.09;
	float inside = step(m + j.x, f.x) * step(f.x, 1.0 - m + j.y) * step(m + j.y, f.y) * step(f.y, 1.0 - m - j.x);
	vec3 grout = vec3(0.16, 0.13, 0.11);
	COLOR = vec4(mix(grout, c, inside), 1.0);
}""",
	# Júpiter · Júpiter: mármol y oro de templo
	"marble": """
void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec3 c = texture(src, UV).rgb;
	float l = lum(c);
	float n = fbm(UV * vec2(5.0, 9.0));
	float vein = 1.0 - smoothstep(0.0, 0.05, abs(sin((UV.x * 7.0 + UV.y * 4.0 + n * 5.0) * 3.14159)));
	c = mix(c, vec3(0.96, 0.94, 0.90), 0.22 * (1.0 - l));
	c = mix(c, c * 0.55, vein * 0.45);
	float gold = smoothstep(0.62, 0.85, l);
	c = mix(c, vec3(1.0, 0.80, 0.32) * (0.75 + 0.45 * l), gold * 0.7);
	c *= 1.0 - clamp(edge(src, UV, px) * 0.6, 0.0, 0.5);
	COLOR = vec4(c, 1.0);
}""",
	# Saturno: grabado antiguo en sepia
	"engraving": """
void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec3 c = texture(src, UV).rgb;
	float l = clamp(lum(c) * 1.35, 0.0, 1.0);
	vec2 p = UV / px;
	float h1 = abs(sin((p.x + p.y) * 0.85));
	float h2 = abs(sin((p.x - p.y) * 0.85));
	float h3 = abs(sin(p.y * 1.3));
	float ink = step(h1, (0.75 - l) * 0.9);
	ink = max(ink, step(h2, (0.45 - l) * 1.2));
	ink = max(ink, step(h3, (0.2 - l) * 2.0));
	ink = max(ink, step(0.35, edge(src, UV, px)));
	vec3 paper = vec3(0.93, 0.86, 0.70) * (0.94 + 0.06 * fbm(UV * 80.0));
	vec3 inkc = vec3(0.24, 0.14, 0.07);
	vec3 col = mix(paper, inkc, ink);
	col = mix(col, col * (0.6 + c), 0.12);
	COLOR = vec4(col, 1.0);
}""",
	# Urano · Urano: vidriera
	"glass": """
void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	float size = 15.0;
	vec2 p = UV / px / size;
	vec2 ip = floor(p); vec2 fp = fract(p);
	float d1 = 8.0; float d2 = 8.0; vec2 best = vec2(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = hash2(ip + g);
			vec2 r = g + o - fp;
			float d = dot(r, r);
			if (d < d1) { d2 = d1; d1 = d; best = ip + g + o; } else if (d < d2) { d2 = d; }
		}
	}
	float border = sqrt(d2) - sqrt(d1);
	vec3 c = texture(src, clamp(best * size * px, vec2(0.0), vec2(1.0))).rgb;
	c = mix(vec3(lum(c)), c, 1.6) * 1.2;
	c *= 0.8 + 0.4 * (1.0 - sqrt(d1));
	float lead = smoothstep(0.05, 0.09, border);
	COLOR = vec4(mix(vec3(0.04, 0.04, 0.07), c, lead), 1.0);
}""",
	# Neptuno · Neptuno: acuarela
	"watercolor": """
void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec2 wob = vec2(fbm(UV * 9.0), fbm(UV * 9.0 + 5.3)) - 0.5;
	vec2 uv = UV + wob * px * 14.0;
	vec3 c = texture(src, uv).rgb;
	float g = fbm(UV * 70.0);
	c = mix(vec3(0.97, 0.96, 0.92), c, 0.78 + 0.22 * g);
	float e = edge(src, uv, px * 2.0);
	c *= 1.0 - clamp(e * 0.5, 0.0, 0.35);
	c *= 0.95 + 0.05 * fbm(UV * 220.0);
	COLOR = vec4(c, 1.0);
}""",
	# Venus · Venus: art nouveau (colores planos y contorno grueso)
	"nouveau": """
void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec3 c = texture(src, UV).rgb;
	c = floor(c * 4.0 + 0.5) / 4.0;
	c = mix(c, vec3(0.98, 0.92, 0.80), 0.12);
	float e = edge(src, UV, px * 2.5);
	if (e > 0.16) c = vec3(0.20, 0.08, 0.16);
	COLOR = vec4(c, 1.0);
}""",
	# Mercurio · Mercurio: fuego y hielo partidos
	"split": """
void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec3 c = texture(src, UV).rgb;
	float l = clamp((lum(c) - 0.05) * 1.4, 0.0, 1.0);
	vec3 fire = l < 0.5 ? mix(vec3(0.10, 0.0, 0.02), vec3(0.95, 0.25, 0.05), l * 2.0) : mix(vec3(0.95, 0.25, 0.05), vec3(1.0, 0.92, 0.55), (l - 0.5) * 2.0);
	vec3 ice = l < 0.5 ? mix(vec3(0.0, 0.03, 0.12), vec3(0.10, 0.55, 0.95), l * 2.0) : mix(vec3(0.10, 0.55, 0.95), vec3(0.92, 0.98, 1.0), (l - 0.5) * 2.0);
	float side = UV.x + (UV.y - 0.5) * 0.35;
	vec3 col = side < 0.5 ? fire : ice;
	col = mix(col, vec3(1.0), 1.0 - smoothstep(0.0, 0.004, abs(side - 0.5)));
	col *= 1.0 - clamp(edge(src, UV, px) * 0.5, 0.0, 0.4);
	COLOR = vec4(col, 1.0);
}""",
	# El Sol: manuscrito iluminado con pan de oro
	"gilded": """
void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec3 c = texture(src, UV).rgb;
	float l = lum(c);
	vec3 gold = vec3(0.95, 0.74, 0.30) * (0.70 + 0.55 * fbm(UV * vec2(60.0, 90.0)));
	vec3 verm = vec3(0.78, 0.18, 0.10) * (0.55 + 0.6 * l);
	vec3 ultra = vec3(0.10, 0.18, 0.58) * (0.6 + 0.8 * l);
	vec3 col = l > 0.62 ? gold : (c.r > c.b + 0.15 ? verm : ultra);
	if (l < 0.12) col = vec3(0.10, 0.06, 0.05);
	if (edge(src, UV, px * 1.5) > 0.22) col = vec3(0.12, 0.07, 0.05);
	col *= 0.94 + 0.06 * fbm(UV * 300.0);
	COLOR = vec4(col, 1.0);
}""",
}


## Material del estilo para la imagen 'source', o null si el estilo no existe (vectorial sin filtro).
static func make(style: String, source: Texture2D) -> ShaderMaterial:
	if not BODIES.has(style):
		return null
	var sh := Shader.new()
	sh.code = COMMON + BODIES[style]
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("src", source)
	return m
