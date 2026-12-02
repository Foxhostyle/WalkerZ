extends Node3D
## Ciel, brouillard, soleil et réglages d'image. Trois lumières sur le même lieu :
## "crepuscule" (l'image vedette), "jour" (gris, après la pluie) et "nuit" (lampe torche).

const Matieres := preload("res://scripts/vitrine/matieres.gd")

const CIEL := """
shader_type sky;
uniform vec3 zenith : source_color = vec3(0.2, 0.23, 0.28);
uniform vec3 horizon : source_color = vec3(0.5, 0.48, 0.45);
uniform vec3 lueur : source_color = vec3(1.0, 0.55, 0.25);
uniform float lueur_force = 1.0;
uniform vec3 nuage_sombre : source_color = vec3(0.12, 0.13, 0.16);
uniform vec3 nuage_clair : source_color = vec3(0.45, 0.42, 0.4);
uniform float couverture = 0.7;
uniform vec3 soleil = vec3(-0.9, 0.1, 0.4);
uniform float energie = 1.0;
float h12(vec2 p){ vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }
float vn2(vec2 p){ vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h12(i), h12(i + vec2(1,0)), f.x), mix(h12(i + vec2(0,1)), h12(i + vec2(1,1)), f.x), f.y); }
float fbm(vec2 p){ float a = 0.5; float s = 0.0; for (int i = 0; i < 5; i++){ s += a * vn2(p); p = p * 2.07 + vec2(7.3, 1.9); a *= 0.5; } return s; }
void sky(){
	vec3 d = normalize(EYEDIR);
	float y = max(d.y, 0.0);
	vec3 sd = normalize(soleil);
	float a = max(dot(d, sd), 0.0);
	vec3 col = mix(horizon, zenith, pow(y, 0.42));
	// Lueur du soleil bas, diffusée par la brume.
	col += lueur * lueur_force * (pow(a, 5.0) * 0.55 + pow(a, 40.0) * 1.3) * (1.0 - 0.6 * y);
	// Couche de nuages, vue en perspective : serrée vers l'horizon.
	vec2 uv = d.xz / (y + 0.1);
	float c = fbm(uv * 0.55);
	float c2 = fbm(uv * 1.7 + vec2(3.0, 0.0));
	float cov = smoothstep(0.78 - couverture * 0.6, 1.05 - couverture * 0.6, c + c2 * 0.3);
	vec3 ccol = mix(nuage_sombre, nuage_clair, smoothstep(0.3, 0.75, c2));
	// Le dessous des nuages s'éclaire du côté du soleil.
	ccol += lueur * lueur_force * pow(a, 2.5) * 0.45 * smoothstep(0.35, 0.8, c2);
	col = mix(col, ccol, cov * smoothstep(0.0, 0.2, y + 0.04));
	COLOR = col * energie;
}
"""

const LUMIERES := {
	"crepuscule": {
		"soleil": Vector3(-0.90, 0.085, 0.42), "soleil_couleur": Color(1.0, 0.7, 0.48), "soleil_energie": 1.5,
		"soleil_taille": 1.5,
		"zenith": Color(0.12, 0.2, 0.3), "horizon": Color(0.32, 0.4, 0.46), "lueur": Color(1.0, 0.55, 0.26),
		"lueur_force": 1.3, "nuage_sombre": Color(0.08, 0.1, 0.16), "nuage_clair": Color(0.3, 0.3, 0.35),
		"couverture": 0.6, "ciel_energie": 1.0, "ambiante": 1.5,
		"brume": 0.02, "brume_couleur": Color(0.28, 0.36, 0.42), "brume_volume": 0.022, "brume_albedo": Color(0.8, 0.86, 0.9),
		"brume_soleil": 0.25, "brume_soleil_volume": 0.3, "exposition": 1.3, "humidite": 0.55, "lampe": false, "interieur": 1.0,
	},
	"jour": {
		"soleil": Vector3(-0.35, 0.75, 0.55), "soleil_couleur": Color(0.82, 0.86, 0.9), "soleil_energie": 0.55,
		"soleil_taille": 12.0,
		"zenith": Color(0.36, 0.39, 0.42), "horizon": Color(0.6, 0.62, 0.63), "lueur": Color(0.9, 0.9, 0.88),
		"lueur_force": 0.25, "nuage_sombre": Color(0.22, 0.24, 0.27), "nuage_clair": Color(0.6, 0.61, 0.62),
		"couverture": 1.0, "ciel_energie": 1.0, "ambiante": 1.25,
		"brume": 0.014, "brume_couleur": Color(0.58, 0.6, 0.61), "brume_volume": 0.014, "brume_albedo": Color(0.9, 0.9, 0.9),
		"brume_soleil": 0.05, "brume_soleil_volume": 1.0, "exposition": 1.12, "humidite": 0.95, "lampe": false, "interieur": 0.0,
	},
	"nuit": {
		"soleil": Vector3(0.5, 0.62, 0.45), "soleil_couleur": Color(0.5, 0.62, 0.95), "soleil_energie": 0.12,
		"soleil_taille": 2.0,
		"zenith": Color(0.022, 0.032, 0.06), "horizon": Color(0.04, 0.055, 0.095), "lueur": Color(0.3, 0.4, 0.7),
		"lueur_force": 0.06, "nuage_sombre": Color(0.016, 0.024, 0.045), "nuage_clair": Color(0.045, 0.06, 0.1),
		"couverture": 0.6, "ciel_energie": 2.0, "ambiante": 0.6,
		"brume": 0.016, "brume_couleur": Color(0.014, 0.02, 0.036), "brume_volume": 0.03, "brume_albedo": Color(0.8, 0.85, 0.95),
		"brume_soleil": 0.0, "brume_soleil_volume": 1.0, "exposition": 1.6, "humidite": 0.7, "lampe": true, "interieur": 1.0,
	},
}

const NOMS := ["crepuscule", "jour", "nuit"]

var _courant: Dictionary = {}   # les réglages de lumière en vigueur (un préréglage, ou un mélange de deux)


## L'aube : le crépuscule vu de l'autre côté, soleil à l'est, un peu plus froid.
static func aube() -> Dictionary:
	var p: Dictionary = (LUMIERES["crepuscule"] as Dictionary).duplicate()
	p["soleil"] = Vector3(0.90, 0.085, 0.42)
	p["soleil_couleur"] = Color(1.0, 0.78, 0.62)
	p["lueur"] = Color(1.0, 0.66, 0.42)
	p["humidite"] = 0.8
	return p


static func prereglage(nom: String) -> Dictionary:
	return aube() if nom == "aube" else LUMIERES[nom]


## Passe en douceur d'une lumière à une autre : t = 0 donne "a", t = 1 donne "b".
func melanger(a: String, b: String, t: float) -> void:
	lumiere = a if t < 0.5 else b
	var pa := prereglage(a)
	var pb := prereglage(b)
	var p := {}
	for cle: String in pa:
		var va: Variant = pa[cle]
		var vb: Variant = pb[cle]
		if va is bool:
			p[cle] = va if t < 0.5 else vb
		elif va is Vector3:
			p[cle] = (va as Vector3).normalized().slerp((vb as Vector3).normalized(), t)
		elif va is Color:
			p[cle] = (va as Color).lerp(vb, t)
		else:
			p[cle] = lerpf(va, vb, t)
	_poser(p)

var env: Environment
var soleil: DirectionalLight3D
var lumiere := "crepuscule"
var lampes_interieur: Array[Light3D] = []   # éclairages de la maison, allumés au crépuscule et la nuit
var flammes: Array[Node3D] = []

var _ciel: ShaderMaterial
var _qualite := 2
var _temps := 0.0
# Bascules des effets coûteux (touches 1 à 5) : vrai = l'effet suit le niveau de qualité.
var effets := {"sdfgi": true, "brume_volume": true, "ssao": true, "ssil": true, "reflets": true}


func _ready() -> void:
	var sh := Shader.new()
	sh.code = CIEL
	_ciel = ShaderMaterial.new()
	_ciel.shader = sh
	var sky := Sky.new()
	sky.sky_material = _ciel
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_white = 6.0
	env.fog_enabled = true
	env.fog_aerial_perspective = 0.0
	env.fog_sky_affect = 0.55
	env.fog_height = -4.0
	env.fog_height_density = 0.02
	env.volumetric_fog_length = 90.0
	env.volumetric_fog_detail_spread = 2.2
	env.volumetric_fog_anisotropy = 0.7
	env.volumetric_fog_ambient_inject = 0.6
	env.volumetric_fog_sky_affect = 0.0
	env.volumetric_fog_temporal_reprojection_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 2.6
	env.ssao_power = 1.6
	env.ssil_radius = 4.0
	env.ssil_intensity = 0.9
	env.sdfgi_cascades = 4
	env.sdfgi_min_cell_size = 0.2
	env.sdfgi_use_occlusion = true
	env.sdfgi_energy = 1.0
	env.sdfgi_y_scale = Environment.SDFGI_Y_SCALE_75_PERCENT
	env.ssr_max_steps = 48
	env.ssr_fade_in = 0.15
	env.ssr_fade_out = 2.0
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 1.1
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.94
	env.adjustment_contrast = 1.06
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	soleil = DirectionalLight3D.new()
	soleil.shadow_enabled = true
	soleil.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	soleil.directional_shadow_max_distance = 110.0
	soleil.shadow_bias = 0.04
	soleil.shadow_normal_bias = 1.6
	soleil.shadow_blur = 1.5
	soleil.light_volumetric_fog_energy = 1.0
	add_child(soleil)
	appliquer(lumiere)
	regler_qualite(_qualite)


func _process(delta: float) -> void:
	# Les flammes vacillent (piloté par le temps simulé, pas par l'horloge).
	_temps += delta
	for i in flammes.size():
		var l := flammes[i]
		var k := 0.82 + 0.12 * sin(_temps * 9.0 + i * 2.0) + 0.08 * sin(_temps * 23.0 + i)
		if l is OmniLight3D and l.visible:
			(l as OmniLight3D).light_energy = l.get_meta("energie") * k


func suivante() -> String:
	var idx := (NOMS.find(lumiere) + 1) % NOMS.size()
	appliquer(NOMS[idx])
	return lumiere


func appliquer(nom: String) -> void:
	lumiere = nom
	_poser(prereglage(nom))


func _poser(p: Dictionary) -> void:
	_courant = p
	var s: Vector3 = (p["soleil"] as Vector3).normalized()
	soleil.look_at_from_position(Vector3.ZERO, -s, Vector3.UP)
	soleil.light_color = p["soleil_couleur"]
	soleil.light_energy = p["soleil_energie"]
	soleil.light_angular_distance = p["soleil_taille"]
	soleil.light_volumetric_fog_energy = p["brume_soleil_volume"]
	for key: String in ["zenith", "horizon", "lueur", "lueur_force", "nuage_sombre", "nuage_clair", "couverture"]:
		_ciel.set_shader_parameter(key, p[key])
	_ciel.set_shader_parameter("soleil", s)
	_ciel.set_shader_parameter("energie", p["ciel_energie"])
	env.ambient_light_energy = p["ambiante"]
	env.fog_light_color = p["brume_couleur"]
	env.fog_sun_scatter = p["brume_soleil"]
	env.volumetric_fog_albedo = p["brume_albedo"]
	env.tonemap_exposure = p["exposition"]
	Matieres.regler("humidite", p["humidite"])
	for l in lampes_interieur:
		l.visible = p["interieur"] > 0.5
	for f in flammes:
		f.visible = p["interieur"] > 0.5
	_brume()


func lampe_voulue() -> bool:
	return _courant.get("lampe", false)


## Niveau de qualité : 1 basse, 2 moyenne, 3 haute.
func regler_qualite(niveau: int) -> void:
	_qualite = clampi(niveau, 1, 3)
	var q := _qualite
	env.sdfgi_enabled = q >= 2 and effets["sdfgi"]
	env.ssao_enabled = effets["ssao"]
	env.ssil_enabled = q >= 3 and effets["ssil"]
	env.ssr_enabled = q >= 3 and effets["reflets"]
	soleil.directional_shadow_max_distance = 110.0 if q >= 2 else 60.0
	var vp := get_viewport()
	if vp != null:
		vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][q - 1]
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if q <= 2 else Viewport.SCREEN_SPACE_AA_DISABLED
		vp.scaling_3d_scale = 0.75 if q == 1 else 1.0
	RenderingServer.directional_shadow_atlas_set_size([2048, 4096, 8192][q - 1], true)
	RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, RenderingServer.SHADOW_QUALITY_SOFT_HIGH][q - 1])
	_brume()


func qualite() -> int:
	return _qualite


func basculer(effet: String) -> bool:
	effets[effet] = not effets[effet]
	regler_qualite(_qualite)
	return effets[effet]


## La brume : volumétrique quand la qualité le permet, sinon un simple voile de distance plus dense.
func _brume() -> void:
	var p: Dictionary = _courant if not _courant.is_empty() else LUMIERES[lumiere]
	var volume: bool = _qualite >= 2 and effets["brume_volume"]
	env.volumetric_fog_enabled = volume
	env.volumetric_fog_density = p["brume_volume"]
	env.fog_density = p["brume"] * (0.55 if volume else 1.5)
	# Sans brume volumétrique, le ciel est voilé davantage pour rester accordé aux lointains.
	env.fog_sky_affect = 0.55 if volume else 0.85
