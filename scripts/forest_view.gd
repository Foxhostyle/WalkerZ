extends Node3D
## La forêt dans le monde : ce qu'on ne traverse pas (sol creusé par la rivière, troncs,
## rochers, souches), puis, s'il y a un écran, tout ce qui se voit (sol, arbres, sous-bois,
## eau). Les règles et les positions viennent de sim/forest.gd : rien ne se décide ici.
##
## Les troncs sont des cylindres posés par dalles autour des joueurs, sans nœud : on peut
## en avoir des milliers sans alourdir le lancement.

const Forest := preload("res://scripts/sim/forest.gd")
const Layout := preload("res://scripts/layout.gd")
const Geo := preload("res://scripts/vitrine/geo.gd")
const Matieres := preload("res://scripts/vitrine/matieres.gd")
const Vegetation := preload("res://scripts/vitrine/vegetation.gd")

const LAYER_DECOR := 1
const LAYER_OBJECTS := 2
const SOLID_COLUMNS := 3      # dalles gardées solides de part et d'autre d'un joueur (en x)
const LIT_PAS_X := 2.0        # maille du lit de la rivière
const LIT_PAS_Z := 1.0
const PRES := 82.0            # au-delà, un arbre est dessiné en version simple
const LOIN := 520.0
const SOUS_BOIS := 52.0       # portée des fougères, buissons et herbes

## Ce qui distingue les essences à l'œil : port, écorce, feuilles restées en automne.
const ESSENCES := {
	0: {"tronc": 0.32, "fleche": 0.62, "ouvert": 1.0, "tortu": 0.26, "charp": 5, "ecorce": Color(1.0, 0.95, 0.9), "mat": "ecorce",
		"feuilles": [Color(0.4, 0.2, 0.06), Color(0.3, 0.16, 0.06), Color(0.46, 0.3, 0.09)], "garde": 0.5, "carte": 2.3},
	1: {"tronc": 0.38, "fleche": 0.8, "ouvert": 0.75, "tortu": 0.14, "charp": 6, "ecorce": Color(1.25, 1.25, 1.2), "mat": "ecorce_claire",
		"feuilles": [Color(0.55, 0.26, 0.06), Color(0.62, 0.36, 0.08), Color(0.42, 0.2, 0.05)], "garde": 0.6, "carte": 2.2},
	2: {"tronc": 0.36, "fleche": 0.92, "ouvert": 0.55, "tortu": 0.2, "charp": 7, "ecorce": Color(1, 1, 1), "mat": "bouleau",
		"feuilles": [Color(0.7, 0.56, 0.12), Color(0.62, 0.5, 0.14), Color(0.75, 0.62, 0.2)], "garde": 0.36, "carte": 1.5},
	3: {"tronc": 0.3, "fleche": 0.6, "ouvert": 1.05, "tortu": 0.22, "charp": 5, "ecorce": Color(0.95, 0.9, 0.82), "mat": "ecorce",
		"feuilles": [Color(0.6, 0.45, 0.1), Color(0.5, 0.33, 0.08), Color(0.66, 0.52, 0.14)], "garde": 0.55, "carte": 2.4},
	5: {"tronc": 0.62, "fleche": 0.9, "ouvert": 0.7, "tortu": 0.2, "charp": 6, "ecorce": Color(1.5, 1.0, 0.75), "mat": "ecorce",
		"feuilles": [Color(0.06, 0.1, 0.05), Color(0.08, 0.12, 0.06)], "garde": 0.95, "carte": 2.2},
}
const VARIANTES := 2
const TEINTES_LOIN := [Color(0.36, 0.2, 0.07), Color(0.5, 0.27, 0.07), Color(0.6, 0.48, 0.13), Color(0.5, 0.37, 0.1), Color(0.05, 0.08, 0.05), Color(0.07, 0.11, 0.06)]

const FEUILLAGE := """
shader_type spatial;
render_mode cull_disabled;
uniform float cellules = 9.0;
uniform float densite = 0.6;
uniform bool par_arbre = false;
varying vec3 teinte_arbre;
float h12(vec2 p){ vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }
void vertex(){
	teinte_arbre = INSTANCE_CUSTOM.rgb;
	vec3 base = MODEL_MATRIX[3].xyz + VERTEX;
	float t = TIME * 1.1;
	VERTEX += vec3(sin(t + base.x * 0.7 + base.y), 0.0, cos(t * 0.8 + base.z * 0.6)) * 0.02;
}
void fragment(){
	vec2 q = UV * cellules;
	vec2 i = floor(q);
	vec2 f = fract(q) - 0.5;
	float r = h12(i + floor(COLOR.a * 61.0));
	float a = r * 6.283;
	vec2 g = vec2(cos(a) * f.x + sin(a) * f.y, -sin(a) * f.x + cos(a) * f.y);
	float bord = length(UV - 0.5) * 2.0;
	if (length(g * vec2(1.0, 1.8)) > 0.44 || h12(i + 7.3) > densite * (1.3 - bord * bord * 1.1)) { discard; }
	vec3 col = (par_arbre ? teinte_arbre : COLOR.rgb) * (0.65 + 0.7 * h12(i + 3.1));
	ALBEDO = col;
	ROUGHNESS = 0.75;
	BACKLIGHT = col * 0.6;
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
}
"""

const AIGUILLES := """
shader_type spatial;
render_mode cull_disabled;
float h12(vec2 p){ vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }
void fragment(){
	// Le bord de chaque étage est découpé en mèches.
	float meche = h12(vec2(floor(UV.x * 46.0), floor(COLOR.a * 40.0)));
	if (UV.y > 0.55 + 0.45 * meche) { discard; }
	vec3 col = COLOR.rgb * mix(vec3(0.03, 0.05, 0.035), vec3(0.075, 0.115, 0.06), UV.y * (0.5 + 0.5 * meche));
	ALBEDO = col * 1.6;
	ROUGHNESS = 0.85;
	BACKLIGHT = col * 0.4;
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
}
"""

const SOL_FORET := """
shader_type spatial;
""" + Matieres.COMMUN + """
varying vec3 masque;
void vertex(){
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	masque = COLOR.rgb;
}
float sentier_n(float x){ return -(TRAIL_N + 15.0 * sin(x / 61.0) + 7.0 * sin(x / 23.0 + 2.0)); }
float sentier_s(float x){ return TRAIL_S + 9.0 * sin(x / 53.0 + 1.0) + 4.0 * sin(x / 17.0); }
float riviere(float x){ return RIVER_Z + RIVER_SWING * (0.62 * sin(x / 71.0 + 0.6) + 0.38 * sin(x / 29.0 + 2.1)); }
float dist_sentier(vec2 p){
	float d = min(abs(p.y - sentier_n(p.x)), abs(p.y - sentier_s(p.x)));
	float fx = round((p.x - FORD_X0) / FORD_STEP) * FORD_STEP + FORD_X0;
	if (p.y > sentier_n(fx) - 1.0 && p.y < riviere(fx) + FORD_FAR && abs(p.y) > 3.0) { d = min(d, abs(p.x - fx)); }
	return d;
}
void fragment(){
	float pres = 1.0 - smoothstep(6.0, 24.0, length(VERTEX));
	float n1 = fbm(wp * 2.3);
	float n2 = fbm2(vec3(wp.xz * 0.35, 3.0));
	float fin = vn(wp * 55.0);
	// Litière : feuilles brunes, rousses et ocre, par plaques et une à une de près.
	float feuille = h12(floor(wp.xz * 11.0 + vec2(n1 * 3.0)));
	vec3 col = mix(vec3(0.15, 0.09, 0.045), vec3(0.27, 0.15, 0.055), n2);
	col = mix(col, vec3(0.34, 0.23, 0.075), smoothstep(0.55, 0.8, n1));
	col *= 0.72 + 0.56 * mix(0.5, feuille, pres) + 0.16 * fin;
	// Mousse et humus sous le couvert.
	float mousse = smoothstep(0.52, 0.74, fbm2(wp * 0.8 + 4.0)) * masque.g;
	col = mix(col, vec3(0.075, 0.105, 0.04) * (0.7 + 0.6 * fin), mousse * 0.75);
	// Herbe des clairières et du bord de la route.
	float herbe = max(masque.r, 1.0 - smoothstep(4.5, 8.0 + n1 * 3.0, abs(wp.z)));
	vec3 col_h = mix(vec3(0.085, 0.085, 0.04), vec3(0.16, 0.15, 0.065), n2) * (0.8 + 0.4 * fin);
	col = mix(col, col_h, smoothstep(0.35, 0.65, herbe + (n1 - 0.5) * 0.4));
	// Sentier de terre battue.
	float sentier = 1.0 - smoothstep(0.5, 1.15, dist_sentier(wp.xz) + (n1 - 0.5) * 0.7);
	vec3 col_t = mix(vec3(0.14, 0.11, 0.085), vec3(0.23, 0.19, 0.14), n2) * (0.85 + 0.3 * fin);
	col = mix(col, col_t, sentier * 0.9);
	// Berge et lit : vase, puis galets.
	float creux = -wp.y;
	float berge = smoothstep(0.015, 0.2, creux + (n1 - 0.5) * 0.04);
	float galet = smoothstep(0.42, 0.6, vn(wp * 8.0)) * smoothstep(0.1, 0.3, creux);
	vec3 col_b = mix(vec3(0.2, 0.17, 0.12), vec3(0.42, 0.4, 0.36) * (0.55 + 0.8 * h12(floor(wp.xz * 8.0))), galet);
	col = mix(col, col_b * (0.8 + 0.4 * fin), berge);
	float mouille = smoothstep(0.3, 0.46, creux);
	col *= 1.0 - 0.45 * mouille;
	ALBEDO = col * (1.0 - 0.2 * humidite);
	ROUGHNESS = mix(0.95, 0.35, mouille);
	float h = (n1 * 0.035 + feuille * 0.012 * pres) * (1.0 - sentier * 0.7) + galet * 0.03;
	NORMAL = bosse(NORMAL, VERTEX, h);
}
"""

const EAU := """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;
""" + Matieres.COMMUN + Matieres.VERTEX_MONDE + """
void fragment(){
	float t = TIME;
	// Le courant va vers l'est : de longues rides lisses, plus vives au milieu, et un peu d'écume.
	float rive = abs(UV.y);
	float h = sin(wp.x * 2.1 - t * 2.4 + 2.5 * sin(wp.z * 0.9)) * 0.5
		+ sin(wp.x * 4.7 + wp.z * 3.1 - t * 3.6) * 0.3
		+ sin(wp.x * 1.1 - wp.z * 5.3 - t * 1.7 + 1.3) * 0.25
		+ sin(wp.x * 9.0 - t * 5.5 + 4.0 * sin(wp.z * 2.3 + t * 0.4)) * 0.12;
	float n1 = fbm2(vec3(wp.x * 0.9 - t * 0.8, wp.z * 2.4, t * 0.2));
	vec3 fond = mix(vec3(0.012, 0.03, 0.022), vec3(0.06, 0.055, 0.03), smoothstep(0.45, 1.0, rive));
	float ecume = smoothstep(0.62, 0.78, n1) * (1.0 - smoothstep(0.2, 0.9, rive)) * (0.5 + 0.5 * sin(wp.x * 6.0 - t * 3.0));
	// Le ciel ne s'y reflète bien qu'en regardant loin, à ras de l'eau : de près on voit le fond sombre.
	float rasant = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	ALBEDO = fond + vec3(0.26, 0.27, 0.26) * ecume;
	ROUGHNESS = 0.1 + 0.4 * ecume;
	SPECULAR = mix(0.12, 0.6, rasant);
	METALLIC = 0.0;
	ALPHA = mix(0.88, 0.3, smoothstep(0.55, 1.0, rive));
	NORMAL = bosse(NORMAL, VERTEX, h * 0.02 * (1.0 - rive * 0.5));
}
"""

const ROCHE := """
shader_type spatial;
""" + Matieres.COMMUN + Matieres.VERTEX_MONDE + """
void fragment(){
	float n = fbm(wp * 3.0);
	float fin = vn(wp * 40.0);
	vec3 col = mix(vec3(0.16, 0.155, 0.15), vec3(0.34, 0.33, 0.31), n) * (0.8 + 0.4 * fin);
	float m = smoothstep(0.45, 0.7, fbm2(wp * 2.2 + 7.0) + 0.45 * wn.y - 0.2);
	col = mix(col, vec3(0.09, 0.13, 0.05) * (0.7 + 0.6 * fin), m * 0.85);
	ALBEDO = col * (1.0 - 0.25 * humidite);
	ROUGHNESS = 0.9;
	NORMAL = bosse(NORMAL, VERTEX, n * 0.05 + fin * 0.004);
}
"""

var visuel := false           # faux sans écran : seulement ce qu'on ne traverse pas

var _solid_tiles: Dictionary = {}    # (tx, tz) -> identifiant du corps physique
var _shapes: Dictionary = {}         # (rayon, hauteur) arrondis -> forme partagée
var _check := 0.0
var _mats: Dictionary = {}
var _veg: RefCounted
var _ambiance_ecrite := -1.0
var _ambiance_facteur := 1.0
var _riviere_son := false
var _galet: Mesh
var _suivi := 0.0


func _ready() -> void:
	name = "Foret"
	_build_ground()
	_update_solid_tiles()
	if visuel:
		_veg = Vegetation.new()
		_build_floor()
		_build_water()
		_build_trees()
		_build_slopes()


func _exit_tree() -> void:
	for cle: Vector2i in _solid_tiles:
		PhysicsServer3D.free_rid(_solid_tiles[cle])
	_solid_tiles.clear()
	for cle: Vector2i in _shapes:
		PhysicsServer3D.free_rid(_shapes[cle])
	_shapes.clear()


func _process(delta: float) -> void:
	_check -= delta
	if _check <= 0.0:
		_check = 0.5
		_update_solid_tiles()
	if visuel:
		_suivi -= delta
		if _suivi <= 0.0:
			_suivi = 0.3
			_follow_camera()


# --- Ce qu'on ne traverse pas ---

## Le sol de la vallée : plat partout, creusé sous la rivière. Et la surface de l'eau, qu'on
## peut viser pour boire ou remplir (comme un évier : même sorte de cible).
func _build_ground() -> void:
	var lx := Layout.WORLD_X * 2.0 + 40.0
	var bord := Forest.LIMIT_Z + 12.0
	_box(Vector3(lx, 1.0, Forest.BAND_Z0 + bord), Vector3(0, -0.5, (Forest.BAND_Z0 - bord) / 2.0))
	_box(Vector3(lx, 1.0, bord - Forest.BAND_Z1), Vector3(0, -0.5, (Forest.BAND_Z1 + bord) / 2.0))
	var lit := _bed_grid(-lx / 2.0, lx / 2.0)
	var faces := PackedVector3Array()
	var nx: int = lit["nx"]
	var nz: int = lit["nz"]
	var v: PackedVector3Array = lit["v"]
	for i in nx - 1:
		# Les bandes plates d'une même colonne sont réunies en un seul rectangle.
		var j := 0
		while j < nz - 1:
			var k := j
			if _flat_cell(v, i, j, nz):
				while k + 1 < nz - 1 and _flat_cell(v, i, k + 1, nz):
					k += 1
			var a := v[i * nz + j]
			var b := v[(i + 1) * nz + j]
			var c := v[i * nz + k + 1]
			var d := v[(i + 1) * nz + k + 1]
			faces.append_array([a, b, c, b, d, c])
			j = k + 1
	var forme := ConcavePolygonShape3D.new()
	forme.backface_collision = true
	forme.set_faces(faces)
	var col := CollisionShape3D.new()
	col.shape = forme
	var corps := StaticBody3D.new()
	corps.name = "Lit"
	corps.collision_layer = LAYER_DECOR
	corps.add_child(col)
	add_child(corps)
	# La surface de l'eau : visée par le regard, pas par les pieds.
	var eau := PackedVector3Array()
	var x := -lx / 2.0
	while x < lx / 2.0:
		var z0 := Forest.river_z(x)
		var z1 := Forest.river_z(x + 4.0)
		var l := Forest.RIVER_HALF + 0.6
		var a := Vector3(x, Forest.WATER_Y, z0 - l)
		var b := Vector3(x + 4.0, Forest.WATER_Y, z1 - l)
		var c := Vector3(x, Forest.WATER_Y, z0 + l)
		var d := Vector3(x + 4.0, Forest.WATER_Y, z1 + l)
		eau.append_array([a, b, c, b, d, c])
		x += 4.0
	var nappe := ConcavePolygonShape3D.new()
	nappe.backface_collision = true
	nappe.set_faces(eau)
	var col_eau := CollisionShape3D.new()
	col_eau.shape = nappe
	var riviere := StaticBody3D.new()
	riviere.name = "Riviere"
	riviere.collision_layer = LAYER_OBJECTS
	riviere.collision_mask = 0
	riviere.set_meta("furniture", "riviere")
	riviere.set_meta("building", -1)
	riviere.add_child(col_eau)
	add_child(riviere)


func _flat_cell(v: PackedVector3Array, i: int, j: int, nz: int) -> bool:
	return v[i * nz + j].y == 0.0 and v[(i + 1) * nz + j].y == 0.0 and v[i * nz + j + 1].y == 0.0 and v[(i + 1) * nz + j + 1].y == 0.0


## Points du sol dans la bande de la rivière, de x0 à x1 : {v, nx, nz}, rangés par colonnes.
func _bed_grid(x0: float, x1: float) -> Dictionary:
	var nx := int(round((x1 - x0) / LIT_PAS_X)) + 1
	var nz := int(round((Forest.BAND_Z1 - Forest.BAND_Z0) / LIT_PAS_Z)) + 1
	var v := PackedVector3Array()
	v.resize(nx * nz)
	for i in nx:
		var x := x0 + float(i) * LIT_PAS_X
		var milieu := Forest.river_z(x)
		for j in nz:
			var z := Forest.BAND_Z0 + float(j) * LIT_PAS_Z
			var y := 0.0
			if absf(z - milieu) < Forest.RIVER_HALF + Forest.RIVER_BANK and j > 0 and j < nz - 1:
				y = Forest.ground_y(x, z)
			v[i * nz + j] = Vector3(x, y, z)
	return {"v": v, "nx": nx, "nz": nz}


func _box(size: Vector3, pos: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	var body := StaticBody3D.new()
	body.position = pos
	body.add_child(col)
	add_child(body)


## Garde solides les dalles proches des joueurs, libère les autres.
func _update_solid_tiles() -> void:
	var voulues := {}
	var points: Array = []
	for id in Net.states:
		points.append(Net.states[id]["pos"])
	if points.is_empty():
		points.append(Layout.player_spawn(0))
	var tz0 := Forest.tile_of(-Forest.LIMIT_Z)
	var tz1 := Forest.tile_of(Forest.LIMIT_Z - 0.01)
	for p: Vector3 in points:
		var tx := Forest.tile_of(p.x)
		for i in range(tx - SOLID_COLUMNS, tx + SOLID_COLUMNS + 1):
			for j in range(tz0, tz1 + 1):
				voulues[Vector2i(i, j)] = true
	for cle: Vector2i in _solid_tiles.keys():
		if not voulues.has(cle):
			PhysicsServer3D.free_rid(_solid_tiles[cle])
			_solid_tiles.erase(cle)
	for cle: Vector2i in voulues:
		if not _solid_tiles.has(cle):
			_solid_tiles[cle] = _solid_tile(cle)


func _solid_tile(cle: Vector2i) -> RID:
	var body := PhysicsServer3D.body_create()
	PhysicsServer3D.body_set_mode(body, PhysicsServer3D.BODY_MODE_STATIC)
	PhysicsServer3D.body_set_collision_layer(body, LAYER_DECOR)
	PhysicsServer3D.body_set_collision_mask(body, 0)
	PhysicsServer3D.body_attach_object_instance_id(body, get_instance_id())
	var t := Forest.tile_trees(cle.x, cle.y)
	var i := 0
	while i < t.size():
		var genre := int(t[i + 4])
		var r := t[i + 2]
		var h := 6.0
		if genre == Forest.K_ROCHER:
			r *= 0.85
			h = t[i + 3]
		elif genre == Forest.K_SOUCHE:
			h = t[i + 3]
		PhysicsServer3D.body_add_shape(body, _shape(r, h), Transform3D(Basis.IDENTITY, Vector3(t[i], h / 2.0 - 0.3, t[i + 1])))
		i += Forest.STRIDE
	PhysicsServer3D.body_set_space(body, get_world_3d().space)
	return body


func _shape(r: float, h: float) -> RID:
	var cle := Vector2i(int(round(r * 100.0)), int(round(h * 10.0)))
	if not _shapes.has(cle):
		var s := PhysicsServer3D.cylinder_shape_create()
		PhysicsServer3D.shape_set_data(s, {"radius": r, "height": h + 0.6})
		_shapes[cle] = s
	return _shapes[cle]


# --- Ce qui se voit : matières ---

func _mat(nom: String) -> Material:
	if _mats.has(nom):
		return _mats[nom]
	var m: Material
	match nom:
		"feuillage", "feuillage_loin", "aiguilles_pin":
			m = _shader_mat(FEUILLAGE)
			if nom == "feuillage_loin":
				(m as ShaderMaterial).set_shader_parameter("cellules", 14.0)
				(m as ShaderMaterial).set_shader_parameter("densite", 0.62)
				(m as ShaderMaterial).set_shader_parameter("par_arbre", true)
			elif nom == "aiguilles_pin":
				(m as ShaderMaterial).set_shader_parameter("cellules", 13.0)
				(m as ShaderMaterial).set_shader_parameter("densite", 0.95)
		"aiguilles":
			m = _shader_mat(AIGUILLES)
		"sol":
			var code := SOL_FORET
			for cle: Array in [["TRAIL_N", Forest.LIMIT_Z * 0.42], ["TRAIL_S", Forest.RIVER_Z * 0.5], ["RIVER_Z", Forest.RIVER_Z],
					["RIVER_SWING", Forest.RIVER_SWING], ["FORD_X0", Forest.FORD_X0], ["FORD_STEP", Forest.FORD_STEP], ["FORD_FAR", Forest.RIVER_HALF + 14.0]]:
				code = code.replace(cle[0], "%.4f" % float(cle[1]))
			m = _shader_mat(code)
		"eau":
			m = _shader_mat(EAU)
		"roche":
			m = _shader_mat(ROCHE)
		"bouleau":
			m = _shader_mat(Matieres.ECORCE)
			(m as ShaderMaterial).set_shader_parameter("teinte", Color(0.66, 0.64, 0.58))
		_:
			m = Matieres.get_mat(nom)
	_mats[nom] = m
	return m


func _shader_mat(code: String) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = code
	var m := ShaderMaterial.new()
	m.shader = sh
	return m


## Réunit les surfaces d'un chantier de géométrie en un seul maillage ; "matieres" dit quelle
## matière donner à chaque surface (nom de surface -> nom de matière d'ici).
func _mesh_of(g: Geo, matieres: Dictionary) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for nom: String in matieres:
		if not g._surfaces.has(nom):
			continue
		var s: Dictionary = g._surfaces[nom]
		if (s.v as PackedVector3Array).is_empty():
			continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = s.v
		arrays[Mesh.ARRAY_NORMAL] = s.n
		arrays[Mesh.ARRAY_TEX_UV] = s.uv
		arrays[Mesh.ARRAY_COLOR] = s.c
		arrays[Mesh.ARRAY_INDEX] = s.i
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, _mat(matieres[nom]))
	return mesh


# --- Ce qui se voit : le sol et l'eau ---

func _in_rects(x: float, z: float) -> bool:
	for r: Rect2 in Forest.exclusions():
		if x > r.position.x and x < r.end.x and z > r.position.y and z < r.end.y:
			return true
	return false


## Lignes d'un quadrillage : un pas régulier, plus les bords des lieux habités.
func _lines(de: float, a: float, pas: float, bords: Array) -> PackedFloat32Array:
	var vals: Array = []
	var v := de
	while v < a - 0.01:
		vals.append(v)
		v += pas
	vals.append(a)
	for b: float in bords:
		if b > de and b < a:
			vals.append(b)
	vals.sort()
	var out := PackedFloat32Array()
	for x: float in vals:
		if out.is_empty() or x - out[out.size() - 1] > 0.05:
			out.append(x)
	return out


## Le sol de la forêt : litière, herbe des clairières, sentiers, berges et lit de la rivière.
## Il recouvre le sol simple de la vallée partout hors de la route et des lieux habités.
func _build_floor() -> void:
	var groupe := Node3D.new()
	groupe.name = "Sol"
	add_child(groupe)
	var bx: Array = []
	var bz: Array = [-Forest.ROAD_HALF - 0.05, Forest.ROAD_HALF + 0.05, Forest.BAND_Z0, Forest.BAND_Z1]
	for r: Rect2 in Forest.exclusions():
		bx.append_array([r.position.x, r.end.x])
		bz.append_array([r.position.y, r.end.y])
	var x_max := Layout.WORLD_X + 44.0
	var z_max := Forest.LIMIT_Z + 8.0
	var zs := _lines(-z_max, z_max, 4.0, bz)
	var troncon := 96.0
	var x0 := -x_max
	while x0 < x_max:
		var x1 := minf(x0 + troncon, x_max)
		var xs := _lines(x0, x1, 4.0, bx)
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var c := PackedColorArray()
		var idx := PackedInt32Array()
		var nxs := xs.size()
		var nzs := zs.size()
		for i in nxs:
			for j in nzs:
				var x := xs[i]
				var z := zs[j]
				v.append(Vector3(x, 0.0, z))
				n.append(Vector3.UP)
				c.append(Color(Forest.clearing(x, z), Forest.density(x, z), 0.0, 1.0))
		for i in nxs - 1:
			for j in nzs - 1:
				var cx := (xs[i] + xs[i + 1]) / 2.0
				var cz := (zs[j] + zs[j + 1]) / 2.0
				if absf(cz) < Forest.ROAD_HALF or (cz > Forest.BAND_Z0 and cz < Forest.BAND_Z1) or _in_rects(cx, cz):
					continue
				var a := i * nzs + j
				idx.append_array([a, a + 1, a + nzs, a + 1, a + nzs + 1, a + nzs])
		_add_floor(groupe, v, n, c, idx)
		# La bande de la rivière, à maille fine, avec son creux.
		var lit := _bed_grid(x0, x1)
		var lv: PackedVector3Array = lit["v"]
		var lnx: int = lit["nx"]
		var lnz: int = lit["nz"]
		n = PackedVector3Array()
		c = PackedColorArray()
		idx = PackedInt32Array()
		n.resize(lv.size())
		c.resize(lv.size())
		for i in lnx:
			for j in lnz:
				var p := lv[i * lnz + j]
				var gauche := lv[maxi(i - 1, 0) * lnz + j].y
				var droite := lv[mini(i + 1, lnx - 1) * lnz + j].y
				var avant := lv[i * lnz + maxi(j - 1, 0)].y
				var apres := lv[i * lnz + mini(j + 1, lnz - 1)].y
				n[i * lnz + j] = Vector3((gauche - droite) / (2.0 * LIT_PAS_X), 1.0, (avant - apres) / (2.0 * LIT_PAS_Z)).normalized()
				c[i * lnz + j] = Color(Forest.clearing(p.x, p.z), Forest.density(p.x, p.z) if p.y == 0.0 else 0.0, 0.0, 1.0)
		for i in lnx - 1:
			for j in lnz - 1:
				var centre := (lv[i * lnz + j] + lv[(i + 1) * lnz + j + 1]) / 2.0
				if _in_rects(centre.x, centre.z):
					continue
				var a := i * lnz + j
				idx.append_array([a, a + 1, a + lnz, a + 1, a + lnz + 1, a + lnz])
		_add_floor(groupe, lv, n, c, idx)
		x0 = x1


func _add_floor(parent: Node3D, v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray, idx: PackedInt32Array) -> void:
	if idx.is_empty():
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_COLOR] = c
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _mat("sol"))
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func _build_water() -> void:
	var x_max := Layout.WORLD_X + 44.0
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var l := Forest.RIVER_HALF + 1.5
	var x := -x_max
	var k := 0
	while x <= x_max:
		var z := Forest.river_z(x)
		for s: float in [-1.0, 0.0, 1.0]:
			v.append(Vector3(x, Forest.WATER_Y, z + s * l))
			n.append(Vector3.UP)
			uv.append(Vector2(x / 4.0, s))
		if k > 0:
			var a := (k - 1) * 3
			idx.append_array([a, a + 3, a + 1, a + 1, a + 3, a + 4, a + 1, a + 4, a + 2, a + 2, a + 4, a + 5])
		k += 1
		x += 3.0
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _mat("eau"))
	var mi := MeshInstance3D.new()
	mi.name = "Eau"
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


# --- Ce qui se voit : les arbres ---

## Un feuillu d'automne (ou un pin) à sa taille réelle, pied à l'origine : tronc, charpentières,
## rameaux, et des paquets de feuilles restées au bout des branches.
func _feuillu(graine: int, h: float, r0: float, genre: int) -> ArrayMesh:
	var p: Dictionary = ESSENCES[genre]
	var g := Geo.new(graine)
	var r := RandomNumberGenerator.new()
	r.seed = graine * 7 + genre
	var teinte: Color = p["ecorce"]
	# Le tronc : il s'évase au pied, se tord un peu, et finit en flèche.
	var haut := h * float(p["fleche"])
	var pts := PackedVector3Array([Vector3(0, -0.35, 0)])
	var ray := PackedFloat32Array([r0 * 1.35])
	var segs := 7
	var d := Vector3(r.randf_range(-0.05, 0.05), 1.0, r.randf_range(-0.05, 0.05)).normalized()
	var pos := Vector3(0, -0.35, 0)
	for s in segs:
		var t := float(s + 1) / float(segs)
		d = (d + Vector3(r.randf_range(-1, 1), 0.0, r.randf_range(-1, 1)) * float(p["tortu"]) * 0.35 + Vector3.UP * 0.25).normalized()
		pos += d * (haut + 0.35) / float(segs)
		pts.append(pos)
		ray.append(maxf(0.02, r0 * lerpf(1.0, 0.12, pow(t, 1.3))))
	g.tube(pts, ray, 9, "ecorce", teinte * r.randf_range(0.85, 1.1), false)
	var feuilles: Array = p["feuilles"]
	var n_charp: int = p["charp"]
	var base_t := float(p["tronc"]) * h / haut
	for k in n_charp:
		var t := lerpf(base_t, 0.97, (float(k) + r.randf_range(0.0, 0.6)) / float(n_charp))
		var fi := clampf(t, 0.0, 0.999) * float(segs)
		var i0 := int(fi)
		var q := pts[i0].lerp(pts[i0 + 1], fi - float(i0))
		var rq := lerpf(ray[i0], ray[i0 + 1], fi - float(i0))
		var az := TAU * (float(k) * 0.382 + r.randf_range(-0.08, 0.08))
		var monte := lerpf(0.25, 0.75, t) + r.randf_range(-0.1, 0.15)
		if genre == Forest.K_HETRE or genre == Forest.K_BOULEAU:
			monte += 0.3
		var dir := (Vector3(cos(az), 0, sin(az)) * float(p["ouvert"]) + Vector3.UP * monte).normalized()
		var longueur := (h - q.y) * r.randf_range(0.55, 0.85) + h * 0.06
		if genre == Forest.K_BOULEAU:
			longueur = h * r.randf_range(0.14, 0.24)
		elif genre == Forest.K_PIN:
			longueur = h * r.randf_range(0.12, 0.2)
		_rameau(g, r, q, dir, longueur, minf(rq * 0.62, r0 * 0.5), 1, p, feuilles, teinte)
	# Quelques feuilles tiennent encore à la flèche.
	_paquet(g, r, pos, Vector3.UP, p, feuilles)
	return _mesh_of(g, {"ecorce": p["mat"], "feuille": "aiguilles_pin" if genre == Forest.K_PIN else "feuillage"})


func _rameau(g: Geo, r: RandomNumberGenerator, base: Vector3, dir: Vector3, longueur: float, rayon: float, niveau: int, p: Dictionary, feuilles: Array, teinte: Color) -> void:
	var segs := 4 if niveau == 1 else (3 if niveau == 2 else 2)
	var cotes := [6, 4, 3][niveau - 1] as int
	var pts := PackedVector3Array([base])
	var ray := PackedFloat32Array([rayon])
	var d := dir
	var pos := base
	var tend := Vector3.UP * (0.2 if niveau < 3 else -0.12)
	if p["mat"] == "bouleau" and niveau >= 2:
		tend = Vector3.UP * -0.35     # les rameaux du bouleau retombent
	for s in segs:
		d = (d + Vector3(r.randf_range(-1, 1), r.randf_range(-1, 1), r.randf_range(-1, 1)) * float(p["tortu"]) + tend).normalized()
		pos += d * longueur / float(segs)
		pts.append(pos)
		ray.append(maxf(0.008, lerpf(rayon, rayon * (0.5 if niveau < 3 else 0.25), float(s + 1) / float(segs))))
	g.tube(pts, ray, cotes, "ecorce", teinte * r.randf_range(0.8, 1.1), false)
	if niveau >= 3:
		if r.randf() < float(p["garde"]) + 0.25:
			_paquet(g, r, pos, d, p, feuilles)
		return
	var enfants := r.randi_range(3, 4) if niveau == 1 else r.randi_range(2, 3)
	for k in enfants:
		var t := 1.0 if k == 0 else r.randf_range(0.35, 0.95)
		var fi := minf(t, 0.999) * float(segs)
		var i0 := int(fi)
		var q := pts[i0].lerp(pts[i0 + 1], fi - float(i0))
		var rq := lerpf(ray[i0], ray[i0 + 1], fi - float(i0))
		var perp := d.cross(Vector3(r.randf_range(-1, 1), r.randf_range(-1, 1), r.randf_range(-1, 1))).normalized()
		var ecart := r.randf_range(0.15, 0.35) if k == 0 else r.randf_range(0.5, 1.0)
		var nd := (d * cos(ecart) + perp * sin(ecart)).normalized()
		_rameau(g, r, q, nd, longueur * r.randf_range(0.5, 0.72), maxf(0.01, rq * (0.75 if k == 0 else 0.55)), niveau + 1, p, feuilles, teinte)
	if niveau == 2 and r.randf() < float(p["garde"]):
		_paquet(g, r, pos, d, p, feuilles)


## Un paquet de feuilles : une carte tournée vers le ciel, découpée en feuilles par la matière.
func _paquet(g: Geo, r: RandomNumberGenerator, ou: Vector3, dir: Vector3, p: Dictionary, feuilles: Array) -> void:
	var taille := float(p["carte"]) * r.randf_range(0.7, 1.2)
	var nrm := (Vector3.UP * 0.9 + Vector3(r.randf_range(-1, 1), r.randf_range(-0.2, 0.4), r.randf_range(-1, 1)) * 0.7).normalized()
	var u := nrm.cross(Vector3(r.randf_range(-1, 1), 0.1, r.randf_range(-1, 1))).normalized()
	var w := nrm.cross(u)
	var c := ou + dir * taille * 0.15
	var col: Color = feuilles[r.randi() % feuilles.size()]
	col = col * r.randf_range(0.8, 1.2)
	_carte(g, c, u * taille * 0.5, w * taille * 0.5, (nrm * 0.6 + Vector3.UP * 0.4).normalized(), col, r.randf())


func _carte(g: Geo, c: Vector3, u: Vector3, w: Vector3, nrm: Vector3, col: Color, alea: float) -> void:
	var s: Dictionary = g._surface("feuille")
	var base: int = s.v.size()
	for coin: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		s.v.append(c + u * coin.x + w * coin.y)
		s.n.append(nrm)
		s.uv.append(coin * 0.5 + Vector2(0.5, 0.5))
		s.c.append(Color(col.r, col.g, col.b, alea))
	s.i.append_array([base, base + 1, base + 2, base, base + 2, base + 3])


## Un épicéa : un fût droit, des branches mortes en bas, puis des étages qui retombent.
func _epicea(graine: int, h: float, r0: float, etages: int, cotes: int) -> ArrayMesh:
	var g := Geo.new(graine)
	var r := RandomNumberGenerator.new()
	r.seed = graine * 5 + 1
	g.tube(PackedVector3Array([Vector3(0, -0.35, 0), Vector3(0, h * 0.5, 0), Vector3(0, h * 0.97, 0)]), PackedFloat32Array([r0 * 1.3, r0 * 0.6, 0.02]), 7 if cotes > 8 else 4, "ecorce", Color(1.25, 1.0, 0.85), false)
	if cotes > 8:
		for k in 7:
			var az := r.randf() * TAU
			var y := h * r.randf_range(0.08, 0.2)
			var dir := Vector3(cos(az), -0.12, sin(az))
			g.tube(PackedVector3Array([Vector3(0, y, 0), Vector3(0, y, 0) + dir * h * 0.05, Vector3(0, y, 0) + dir * h * r.randf_range(0.07, 0.11) + Vector3(0, -0.15, 0)]), PackedFloat32Array([0.035, 0.022, 0.008]), 3, "ecorce", Color(0.9, 0.8, 0.7), false)
	var s: Dictionary = g._surface("feuille")
	for e in etages:
		var t := float(e) / float(etages - 1)
		var y := lerpf(0.2, 0.95, t) * h
		var rayon := lerpf(0.2, 0.02, pow(t, 0.85)) * h * r.randf_range(0.85, 1.12)
		var tombe := h * 0.075 * (1.0 - t * 0.6)
		var base: int = s.v.size()
		var alea := r.randf()
		var tour := r.randf() * TAU
		s.v.append(Vector3(0, y + tombe * 0.9, 0))
		s.n.append(Vector3.UP)
		s.uv.append(Vector2(0.5, 0.0))
		s.c.append(Color(1, 1, 1, alea))
		for k in cotes + 1:
			var a := TAU * float(k) / float(cotes) + tour
			var rr := rayon * (1.0 if k % 2 == 0 else 0.7)
			var dehors := Vector3(cos(a), 0, sin(a))
			s.v.append(dehors * rr + Vector3(0, y - (tombe if k % 2 == 0 else tombe * 0.4), 0))
			s.n.append((dehors * 0.6 + Vector3.UP * 0.8).normalized())
			s.uv.append(Vector2(float(k) / float(cotes), 1.0))
			s.c.append(Color(1, 1, 1, alea))
		for k in cotes:
			s.i.append_array([base, base + 2 + k, base + 1 + k])
	return _mesh_of(g, {"ecorce": "ecorce", "feuille": "aiguilles"})


## Un feuillu vu de loin, haut de 1 : un fût, quelques branches, des cartes pour la couronne.
func _feuillu_loin() -> ArrayMesh:
	var g := Geo.new(3)
	var r := RandomNumberGenerator.new()
	r.seed = 12
	g.tube(PackedVector3Array([Vector3(0, -0.02, 0), Vector3(0.01, 0.35, 0), Vector3(-0.01, 0.62, 0.01)]), PackedFloat32Array([0.022, 0.014, 0.005]), 4, "ecorce", Color(0.9, 0.85, 0.8), false)
	for k in 6:
		var az := TAU * float(k) / 6.0 + 0.4
		var q := Vector3(0, r.randf_range(0.32, 0.55), 0)
		var bout := q + Vector3(cos(az) * 0.24, r.randf_range(0.2, 0.4), sin(az) * 0.24)
		g.tube(PackedVector3Array([q, q.lerp(bout, 0.5) + Vector3(0, 0.03, 0), bout]), PackedFloat32Array([0.008, 0.005, 0.002]), 3, "ecorce", Color(0.85, 0.8, 0.75), false)
		var u := Vector3(cos(az + 1.3), 0.25, sin(az + 1.3)).normalized() * 0.24
		var w := Vector3(-sin(az) * 0.3, 0.85, cos(az) * 0.3).normalized() * 0.2
		_carte(g, bout + Vector3(0, 0.02, 0), u, w, (Vector3(cos(az), 0.8, sin(az))).normalized(), Color.WHITE, r.randf())
	for k in 3:
		var az := TAU * float(k) / 3.0
		_carte(g, Vector3(cos(az) * 0.06, 0.74, sin(az) * 0.06), Vector3(cos(az + 0.9), 0, sin(az + 0.9)) * 0.3, Vector3(0, 0.26, 0), Vector3(cos(az), 0.7, sin(az)).normalized(), Color.WHITE, r.randf())
	return _mesh_of(g, {"ecorce": "ecorce", "feuille": "feuillage_loin"})


func _multi(parent: Node3D, mesh: Mesh, xfs: Array, cols: Array, centre: Vector3, de: float, a: float, ombres: bool, par_arbre := false) -> void:
	if xfs.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not cols.is_empty() and not par_arbre
	mm.use_custom_data = par_arbre
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i in xfs.size():
		var xf: Transform3D = xfs[i]
		xf.origin -= centre
		mm.set_instance_transform(i, xf)
		if par_arbre:
			mm.set_instance_custom_data(i, cols[i])
		elif mm.use_colors:
			mm.set_instance_color(i, cols[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.position = centre
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if ombres else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if de > 0.0:
		mmi.visibility_range_begin = de
		mmi.visibility_range_begin_margin = 6.0
	if a > 0.0:
		mmi.visibility_range_end = a
		mmi.visibility_range_end_margin = 6.0
	parent.add_child(mmi)


## Arbres, rochers, souches et sous-bois de toute la vallée, dalle par dalle. De près, chaque
## essence a ses modèles ; de loin, une silhouette simple teintée par arbre.
func _build_trees() -> void:
	var groupe := Node3D.new()
	groupe.name = "Arbres"
	add_child(groupe)
	# Les modèles : hauteur de référence 16 m, rayon de référence selon l'essence.
	var modeles := {}
	for genre: int in [Forest.K_CHENE, Forest.K_HETRE, Forest.K_BOULEAU, Forest.K_CHATAIGNIER, Forest.K_PIN]:
		modeles[genre] = []
		for k in VARIANTES:
			modeles[genre].append(_feuillu(31 + genre * 10 + k, 16.0, 16.0 * float(Forest.RAYONS[genre]), genre))
	modeles[Forest.K_EPICEA] = []
	for k in VARIANTES:
		modeles[Forest.K_EPICEA].append(_epicea(77 + k, 16.0, 16.0 * float(Forest.RAYONS[Forest.K_EPICEA]), 11, 12))
	var loin_feuillu := _feuillu_loin()
	var loin_epicea := _epicea(5, 1.0, 0.0125, 6, 7)
	var roches: Array = [_rocher(1), _rocher(2)]
	_galet = roches[1]
	var souche := _souche()
	var tronc_couche := _tronc_couche()
	var fougere := _fougere()
	var buisson: Array = [_buisson(1, false), _buisson(2, true)]
	var noisetier := _noisetier()
	var touffe: Mesh = _veg._touffe(8, 0.013, 0.2)
	var r := RandomNumberGenerator.new()
	for cle: Vector2i in Forest.all_tiles():
		var t := Forest.tile_trees(cle.x, cle.y)
		var centre := Vector3((float(cle.x) + 0.5) * Forest.TILE, 0.0, (float(cle.y) + 0.5) * Forest.TILE)
		r.seed = (cle.x + 100) * 1000 + cle.y + 100
		var pres := {}
		var loin_f: Array = []
		var loin_fc: Array = []
		var loin_e: Array = []
		var divers := {"roche0": [], "roche1": [], "souche": []}
		var i := 0
		while i < t.size():
			var x := t[i]
			var z := t[i + 1]
			var rayon := t[i + 2]
			var h := t[i + 3]
			var genre := int(t[i + 4])
			var graine := int(t[i + 5])
			i += Forest.STRIDE
			var tour := Basis(Vector3.UP, float(graine % 628) / 100.0)
			var ou := Vector3(x, 0.0, z)
			if genre == Forest.K_ROCHER:
				divers["roche%d" % (graine % 2)].append(Transform3D(tour.scaled(Vector3(rayon, h, rayon)), ou))
				continue
			if genre == Forest.K_SOUCHE:
				divers["souche"].append(Transform3D(tour.scaled(Vector3(rayon / 0.3, h / 0.5, rayon / 0.3)), ou))
				continue
			# L'épaisseur suit le rayon du tronc (celui de l'obstacle), la hauteur celle de l'arbre.
			var e := rayon / (16.0 * float(Forest.RAYONS[genre]))
			var cle_pres := genre * 10 + graine % VARIANTES
			if not pres.has(cle_pres):
				pres[cle_pres] = []
			pres[cle_pres].append(Transform3D(tour.scaled(Vector3(e, h / 16.0, e)), ou))
			var large := h * (0.62 if genre == Forest.K_BOULEAU else 1.0)
			if genre == Forest.K_EPICEA:
				loin_e.append(Transform3D(tour.scaled(Vector3(h, h, h)), ou))
			else:
				loin_f.append(Transform3D(tour.scaled(Vector3(large, h, large)), ou))
				var c: Color = TEINTES_LOIN[genre]
				loin_fc.append(c * (0.8 + 0.4 * float(graine % 97) / 97.0))
		for cle_pres: int in pres:
			_multi(groupe, modeles[cle_pres / 10][cle_pres % 10], pres[cle_pres], [], centre, 0.0, PRES, true)
		_multi(groupe, loin_feuillu, loin_f, loin_fc, centre, PRES, LOIN, false, true)
		_multi(groupe, loin_epicea, loin_e, [], centre, PRES, LOIN, false)
		_multi(groupe, roches[0], divers["roche0"], [], centre, 0.0, 160.0, true)
		_multi(groupe, roches[1], divers["roche1"], [], centre, 0.0, 160.0, true)
		_multi(groupe, souche, divers["souche"], [], centre, 0.0, 110.0, true)
		_undergrowth(groupe, cle, centre, r, fougere, buisson, noisetier, tronc_couche, touffe)


## Le sous-bois d'une dalle : fougères rousses, buissons, troncs couchés, herbe des clairières
## et des berges. Les ronciers et les noisetiers poussent là où l'on cueille.
func _undergrowth(parent: Node3D, cle: Vector2i, centre: Vector3, r: RandomNumberGenerator, fougere: Mesh, buisson: Array, noisetier: Mesh, tronc_couche: Mesh, touffe: Mesh) -> void:
	var x0 := float(cle.x) * Forest.TILE
	var z0 := float(cle.y) * Forest.TILE
	var f_xf: Array = []
	var f_col: Array = []
	var b_xf: Array = [[], []]
	var n_xf: Array = []
	var t_xf: Array = []
	var h_xf: Array = []
	var h_col: Array = []
	var roux := Color(0.36, 0.19, 0.06)
	var jaune := Color(0.4, 0.33, 0.1)
	var vert := Color(0.12, 0.17, 0.06)
	for k in 150:
		var x := x0 + r.randf() * Forest.TILE
		var z := z0 + r.randf() * Forest.TILE
		var tirage := r.randf()
		var taille := r.randf_range(0.7, 1.4)
		var tour := r.randf() * TAU
		var dens := Forest.density(x, z)
		if dens <= 0.02:
			continue
		if tirage < dens * 0.75:
			f_xf.append(Transform3D(Basis(Vector3.UP, tour).scaled(Vector3(taille, taille * r.randf_range(0.8, 1.2), taille)), Vector3(x, -0.02, z)))
			var c := roux.lerp(jaune, r.randf())
			if r.randf() < 0.25:
				c = c.lerp(vert, 0.7)
			f_col.append(c * r.randf_range(0.7, 1.2))
		elif tirage > 0.93 and not _in_trunk(x, z, 0.7):
			b_xf[0].append(Transform3D(Basis(Vector3.UP, tour).scaled(Vector3.ONE * taille), Vector3(x, -0.03, z)))
		elif tirage > 0.915 and dens > 0.3 and not _in_trunk(x, z, 1.0):
			var couche := Basis(Vector3.UP, tour) * Basis(Vector3.RIGHT, PI / 2.0 - r.randf_range(0.0, 0.08))
			t_xf.append(Transform3D(couche * Basis.from_scale(Vector3(taille, r.randf_range(0.6, 1.3), taille)), Vector3(x, 0.12 * taille, z)))
	for s: Dictionary in Forest.tile_spots(cle.x, cle.y):
		var p: Vector3 = s["pos"]
		var a := Forest._h(int(s["id"]), 1, 71) * TAU
		var pied := Vector3(p.x + cos(a) * 0.9, -0.03, p.z + sin(a) * 0.9)
		if s["type"] == "baies":
			b_xf[1].append(Transform3D(Basis(Vector3.UP, a).scaled(Vector3.ONE * 1.25), pied))
		elif s["type"] == "noisettes":
			n_xf.append(Transform3D(Basis(Vector3.UP, a), Vector3(p.x + cos(a) * 1.3, -0.05, p.z + sin(a) * 1.3)))
	# Herbe : clairières, bords de route et de sentier, berges.
	var paille := Color(0.33, 0.28, 0.14)
	var olive := Color(0.15, 0.17, 0.07)
	for k in 420:
		var x := x0 + r.randf() * Forest.TILE
		var z := z0 + r.randf() * Forest.TILE
		var chance := r.randf()
		var haut := r.randf_range(0.5, 1.2)
		var large := r.randf_range(1.8, 3.4)
		var tour := r.randf() * TAU
		var az := absf(z)
		if az < Forest.ROAD_HALF + 0.4 or az > Forest.LIMIT_Z + 2.0 or _in_rects(x, z):
			continue
		var veut := maxf(Forest.clearing(x, z), 1.0 - smoothstep(4.5, 9.0, az))
		var rd := absf(z - Forest.river_z(x))
		if rd < Forest.RIVER_HALF + 0.3:
			continue
		var berge := 1.0 - smoothstep(Forest.RIVER_HALF + 1.5, Forest.RIVER_HALF + 4.5, rd)
		veut = maxf(veut, berge)
		veut = maxf(veut, 0.5 * (1.0 - Forest.density(x, z) * 2.0))
		if Forest.path_distance(x, z) < 0.8 or chance > veut:
			continue
		var hauteur := 0.34 * haut * (1.0 + berge * 1.4)
		h_xf.append(Transform3D(Basis(Vector3.UP, tour).scaled(Vector3(large, hauteur, large)), Vector3(x, Forest.ground_y(x, z) - 0.01, z)))
		h_col.append(paille.lerp(olive, clampf(r.randf() + berge * 0.4, 0.0, 1.0)) * r.randf_range(0.75, 1.2))
	# La rivière : des roseaux secs au bord de l'eau, des pierres dans le courant et sur la grève.
	var g_xf: Array = []
	if z0 + Forest.TILE > Forest.BAND_Z0 and z0 < Forest.BAND_Z1:
		var x := x0 + r.randf() * 0.5
		while x < x0 + Forest.TILE:
			var rz := Forest.river_z(x)
			for cote: float in [-1.0, 1.0]:
				if Forest.ford(x) < 0.5 and r.randf() < 0.62:
					for brin in r.randi_range(2, 5):
						var zr := rz + cote * (Forest.RIVER_HALF + r.randf_range(0.15, 1.5))
						var xr := x + r.randf_range(-0.4, 0.4)
						if zr >= z0 and zr < z0 + Forest.TILE:
							h_xf.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(1.5, r.randf_range(1.3, 2.3), 1.5)), Vector3(xr, Forest.ground_y(xr, zr) - 0.03, zr)))
							h_col.append(paille.lerp(Color(0.2, 0.2, 0.08), r.randf() * 0.7) * r.randf_range(0.8, 1.15))
				if r.randf() < 0.3:
					var zg := rz + cote * r.randf_range(0.3, Forest.RIVER_HALF + 1.7)
					if zg >= z0 and zg < z0 + Forest.TILE:
						var s := r.randf_range(0.14, 0.42)
						g_xf.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(s * r.randf_range(0.9, 1.6), s * r.randf_range(0.5, 0.9), s)), Vector3(x + r.randf_range(-0.5, 0.5), Forest.ground_y(x, zg) - s * 0.2, zg)))
			x += r.randf_range(0.5, 1.1)
	_multi(parent, _galet, g_xf, [], centre, 0.0, 120.0, false)
	_multi(parent, fougere, f_xf, f_col, centre, 0.0, SOUS_BOIS, false)
	_multi(parent, buisson[0], b_xf[0], [], centre, 0.0, SOUS_BOIS + 20.0, true)
	_multi(parent, buisson[1], b_xf[1], [], centre, 0.0, SOUS_BOIS + 20.0, true)
	_multi(parent, noisetier, n_xf, [], centre, 0.0, 120.0, true)
	_multi(parent, tronc_couche, t_xf, [], centre, 0.0, 110.0, true)
	_multi(parent, touffe, h_xf, h_col, centre, 0.0, SOUS_BOIS + 30.0, false)


func _in_trunk(x: float, z: float, marge: float) -> bool:
	for t: Array in Forest.trees_near(x, z, 2.5):
		if Vector2(x - float(t[0]), z - float(t[1])).length() < float(t[2]) + marge:
			return true
	return false


## Les versants au-delà de la vallée où l'on marche : des silhouettes d'arbres, pour que la
## forêt ne s'arrête pas au mur invisible. Près du lotissement, decor.gd s'en charge.
func _build_slopes() -> void:
	var groupe := Node3D.new()
	groupe.name = "Versants"
	add_child(groupe)
	var loin_feuillu := _feuillu_loin()
	var loin_epicea := _epicea(5, 1.0, 0.0125, 6, 7)
	var r := RandomNumberGenerator.new()
	r.seed = 404
	var pente := tan(deg_to_rad(20.0))
	for cote: float in [-1.0, 1.0]:
		var x := 400.0
		while x < Layout.WORLD_X + 60.0:
			for versant: float in [-1.0, 1.0]:
				var f: Array = []
				var fc: Array = []
				var e: Array = []
				var centre := Vector3(cote * (x + 40.0), 20.0, versant * (Forest.LIMIT_Z + 60.0))
				for k in 150:
					var px := cote * (x + r.randf() * 80.0)
					var pz := Forest.LIMIT_Z + 1.0 + r.randf() * 118.0
					if absf(px) < 432.0:
						continue
					var h := r.randf_range(11.0, 22.0)
					var ou := Vector3(px, (pz - Forest.LIMIT_Z) * pente - 0.6, versant * pz)
					var tour := Basis(Vector3.UP, r.randf() * TAU)
					if r.randf() < smoothstep(10.0, 90.0, pz - Forest.LIMIT_Z) * 0.8 + 0.1:
						e.append(Transform3D(tour.scaled(Vector3(h, h, h)), ou))
					else:
						f.append(Transform3D(tour.scaled(Vector3(h, h, h)), ou))
						var c: Color = TEINTES_LOIN[r.randi() % 4]
						fc.append(c * r.randf_range(0.8, 1.2))
				_multi(groupe, loin_feuillu, f, fc, centre, 0.0, LOIN + 200.0, false, true)
				_multi(groupe, loin_epicea, e, [], centre, 0.0, LOIN + 200.0, false)
			x += 80.0


# --- Ce qui se voit : le sous-bois ---

## Un rocher de rayon 1 et de hauteur 1, moussu sur le dessus.
func _rocher(graine: int) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = graine * 91
	var v := PackedVector3Array()
	var idx := PackedInt32Array()
	var anneaux := 5
	var cotes := 9
	var bosses: Array = []
	for k in 6:
		bosses.append([Vector3(r.randf_range(-1, 1), r.randf_range(0.0, 1.0), r.randf_range(-1, 1)).normalized(), r.randf_range(-0.22, 0.28)])
	for a in anneaux + 1:
		var lat := float(a) / float(anneaux)
		for k in cotes:
			var az := TAU * float(k) / float(cotes)
			var p := Vector3(cos(az) * sin(lat * PI * 0.62), cos(lat * PI * 0.62), sin(az) * sin(lat * PI * 0.62))
			var e := 1.0
			for b: Array in bosses:
				e += float(b[1]) * maxf(0.0, p.dot(b[0]))
			p *= e
			v.append(Vector3(p.x * 0.95, p.y * 1.0 - 0.1 * lat, p.z * 0.95))
	for a in anneaux:
		for k in cotes:
			var p0 := a * cotes + k
			var p1 := a * cotes + (k + 1) % cotes
			idx.append_array([p0, p1, p0 + cotes, p1, p1 + cotes, p0 + cotes])
	# Facettes : chaque triangle a ses sommets et sa normale.
	var fv := PackedVector3Array()
	var fn := PackedVector3Array()
	var i := 0
	while i < idx.size():
		var a := v[idx[i]]
		var b := v[idx[i + 1]]
		var c := v[idx[i + 2]]
		var nrm := (c - a).cross(b - a).normalized()
		if nrm.dot((a + b + c) / 3.0 - Vector3(0, 0.2, 0)) < 0.0:
			nrm = -nrm
			fv.append_array([a, c, b])
		else:
			fv.append_array([a, b, c])
		var doux := ((a + b + c) / 3.0).normalized()
		fn.append_array([nrm.lerp(doux, 0.35).normalized(), nrm.lerp(doux, 0.35).normalized(), nrm.lerp(doux, 0.35).normalized()])
		i += 3
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = fv
	arrays[Mesh.ARRAY_NORMAL] = fn
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _mat("roche"))
	return mesh


## Une souche de rayon 0,3 et de hauteur 0,5.
func _souche() -> ArrayMesh:
	var g := Geo.new(8)
	g.tube(PackedVector3Array([Vector3(0, -0.3, 0), Vector3(0, 0.1, 0), Vector3(0.01, 0.5, 0)]), PackedFloat32Array([0.4, 0.31, 0.28]), 9, "ecorce", Color(0.9, 0.85, 0.8), true)
	for k in 4:
		var az := TAU * float(k) / 4.0 + 0.5
		var d := Vector3(cos(az), 0, sin(az))
		g.tube(PackedVector3Array([d * 0.2 + Vector3(0, 0.12, 0), d * 0.5 + Vector3(0, -0.02, 0), d * 0.8 + Vector3(0, -0.15, 0)]), PackedFloat32Array([0.1, 0.07, 0.03]), 5, "ecorce", Color(0.85, 0.8, 0.75), false)
	return _mesh_of(g, {"ecorce": "ecorce"})


## Un tronc tombé, long de 5 m, debout dans son repère (on le couche en le posant).
func _tronc_couche() -> ArrayMesh:
	var g := Geo.new(18)
	g.tube(PackedVector3Array([Vector3(0, -2.5, 0), Vector3(0.03, -0.8, 0), Vector3(-0.02, 1.0, 0.02), Vector3(0, 2.5, 0)]), PackedFloat32Array([0.19, 0.17, 0.14, 0.1]), 8, "ecorce", Color(0.8, 0.75, 0.7), true)
	for k in 3:
		var y := -1.0 + 1.3 * float(k)
		var az := 1.0 + 2.1 * float(k)
		var d := Vector3(cos(az), 0.5, sin(az)).normalized()
		g.tube(PackedVector3Array([Vector3(0, y, 0), Vector3(0, y, 0) + d * 0.5, Vector3(0, y, 0) + d * 1.0 + Vector3(0, 0.1, 0)]), PackedFloat32Array([0.05, 0.035, 0.012]), 4, "ecorce", Color(0.8, 0.75, 0.7), false)
	return _mesh_of(g, {"ecorce": "ecorce"})


## Une fougère : des frondes arquées, effilées. UV.y = hauteur le long de la fronde (pour le vent).
func _fougere() -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var r := RandomNumberGenerator.new()
	r.seed = 55
	for f in 7:
		var az := TAU * float(f) / 7.0 + r.randf_range(-0.3, 0.3)
		var dehors := Vector3(cos(az), 0, sin(az))
		var cote := dehors.cross(Vector3.UP)
		var longueur := r.randf_range(0.55, 0.85)
		var segs := 5
		var i0 := v.size()
		for s in segs + 1:
			var t := float(s) / float(segs)
			var c := dehors * longueur * t + Vector3.UP * (0.5 * sin(t * 2.2) - 0.12 * t * t) * longueur
			var w := 0.13 * sin(minf(1.0, t * 1.15 + 0.08) * PI) * (1.0 if s % 2 == 0 else 0.72)
			var nrm := (Vector3.UP + dehors * (t - 0.4)).normalized()
			v.append(c - cote * w); v.append(c + cote * w)
			n.append(nrm); n.append(nrm)
			uv.append(Vector2(0, t * 0.6)); uv.append(Vector2(1, t * 0.6))
		for s in segs:
			var a := i0 + s * 2
			idx.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _mat("herbe"))
	return mesh


## Un buisson : une gerbe de tiges arquées. Le roncier garde quelques feuilles sombres.
func _buisson(graine: int, roncier: bool) -> ArrayMesh:
	var g := Geo.new(60 + graine)
	var r := RandomNumberGenerator.new()
	r.seed = 300 + graine
	for tige in 15:
		var az := r.randf() * TAU
		var base := Vector3(cos(az), 0, sin(az)) * r.randf_range(0.0, 0.4)
		var d := Vector3(cos(az) * r.randf_range(0.2, 0.9), 1.0, sin(az) * r.randf_range(0.2, 0.9)).normalized()
		var pts := PackedVector3Array([base])
		var ray := PackedFloat32Array([0.012])
		var p := base
		var long := r.randf_range(0.9, 1.9)
		for s in 5:
			d = (d + Vector3(r.randf_range(-0.2, 0.2), -0.32, r.randf_range(-0.2, 0.2))).normalized()
			p += d * long / 5.0
			pts.append(p)
			ray.append(lerpf(0.012, 0.004, float(s + 1) / 5.0))
			if s >= 1 and r.randf() < 0.6:
				var d2 := (d + Vector3(r.randf_range(-0.9, 0.9), r.randf_range(-0.1, 0.7), r.randf_range(-0.9, 0.9))).normalized()
				var l2 := r.randf_range(0.2, 0.5)
				g.tube(PackedVector3Array([p, p + d2 * l2 * 0.5 + Vector3(0, 0.03, 0), p + d2 * l2]), PackedFloat32Array([0.006, 0.004, 0.002]), 3, "ecorce", Color(0.9, 0.7, 0.55), false)
				if roncier or r.randf() < 0.3:
					var col := Color(0.2, 0.09, 0.07) if r.randf() < 0.5 else Color(0.1, 0.14, 0.05)
					if not roncier:
						col = Color(0.5, 0.36, 0.1)
					var nrm := Vector3(r.randf_range(-0.5, 0.5), 1.0, r.randf_range(-0.5, 0.5)).normalized()
					var u := nrm.cross(d2).normalized() * 0.28
					_carte(g, p + d2 * l2, u, nrm.cross(u).normalized() * 0.28, nrm, col, r.randf())
		g.tube(pts, ray, 3, "ecorce", Color(1.0, 0.75, 0.6) * r.randf_range(0.7, 1.1), false)
	return _mesh_of(g, {"ecorce": "ecorce", "feuille": "feuillage"})


## Un noisetier : une cépée de tiges droites, hautes de quatre mètres, aux feuilles jaunes.
func _noisetier() -> ArrayMesh:
	var g := Geo.new(71)
	var r := RandomNumberGenerator.new()
	r.seed = 71
	var feuilles: Array = [Color(0.62, 0.5, 0.12), Color(0.5, 0.4, 0.1), Color(0.3, 0.3, 0.08)]
	var p := {"carte": 1.3, "tortu": 0.2, "garde": 0.7, "mat": "ecorce"}
	for tige in 8:
		var az := TAU * float(tige) / 8.0 + r.randf_range(-0.3, 0.3)
		var base := Vector3(cos(az), 0, sin(az)) * r.randf_range(0.1, 0.35)
		var d := (Vector3(cos(az), 0, sin(az)) * r.randf_range(0.15, 0.45) + Vector3.UP).normalized()
		_rameau(g, r, base + Vector3(0, -0.1, 0), d, r.randf_range(2.6, 4.2), r.randf_range(0.025, 0.045), 2, p, feuilles, Color(1.1, 0.95, 0.8))
	return _mesh_of(g, {"ecorce": "ecorce", "feuille": "feuillage"})


# --- Ce qui suit le joueur : pénombre du sous-bois, bruit de l'eau ---

## Sous le couvert, il fait plus sombre ; près de la rivière, on l'entend.
func _follow_camera() -> void:
	var cam := get_viewport().get_camera_3d()
	var monde := get_parent()
	if cam == null or monde == null:
		return
	var pos := cam.global_position
	var decor: Node = monde.get("decor")
	if decor != null and decor.get("ambiance") != null:
		var env: Environment = decor.ambiance.env
		var base := env.ambient_light_energy
		if is_equal_approx(base, _ambiance_ecrite) and _ambiance_facteur > 0.0:
			base /= _ambiance_facteur     # personne n'y a touché depuis : on retrouve la valeur d'origine
		_ambiance_facteur = lerpf(_ambiance_facteur, lerpf(1.0, 0.6, Forest.canopy(pos)), 0.25)
		_ambiance_ecrite = base * _ambiance_facteur
		env.ambient_light_energy = _ambiance_ecrite
	var pres := absf(pos.z - Forest.river_z(pos.x)) < 26.0
	if pres != _riviere_son or pres:
		_riviere_son = pres
		var d := absf(pos.z - Forest.river_z(pos.x))
		monde.sound_loop("riviere", pres, lerpf(-9.0, -30.0, clampf(d / 26.0, 0.0, 1.0)))


# --- Les objets de la forêt, pour qu'on les reconnaisse à l'œil ---

## Modèle d'un objet cueilli : champignon, grappe de baies, poignée de fruits secs, feuilles.
static func item_mesh(type: String, info: Dictionary) -> MeshInstance3D:
	var taille: Vector3 = info["taille"]
	var couleur: Color = info["couleur"]
	var racine := MeshInstance3D.new()
	match type:
		"cepe", "amanite":
			var cepe := type == "cepe"
			var pied := CylinderMesh.new()
			pied.height = taille.y * 0.7
			pied.top_radius = taille.x * (0.16 if cepe else 0.09)
			pied.bottom_radius = taille.x * (0.3 if cepe else 0.12)
			pied.radial_segments = 8
			pied.material = _flat(Color(0.86, 0.8, 0.68) if cepe else Color(0.92, 0.92, 0.86))
			racine.mesh = pied
			racine.position.y = -taille.y * 0.15
			var chapeau := SphereMesh.new()
			chapeau.radius = taille.x * 0.5
			chapeau.height = taille.y * (0.55 if cepe else 0.4)
			chapeau.is_hemisphere = true
			chapeau.radial_segments = 10
			chapeau.rings = 4
			chapeau.material = _flat(couleur)
			var haut := MeshInstance3D.new()
			haut.mesh = chapeau
			haut.position.y = taille.y * 0.3
			racine.add_child(haut)
			if not cepe:
				# La collerette, sous le chapeau, et le sac d'où sort le pied.
				for bague: Array in [[0.12, 0.2, taille.x * 0.2], [-0.3, 0.12, taille.x * 0.22]]:
					var c := CylinderMesh.new()
					c.height = taille.y * 0.06
					c.top_radius = float(bague[2]) * 0.7
					c.bottom_radius = float(bague[2])
					c.radial_segments = 8
					c.material = _flat(Color(0.95, 0.95, 0.9))
					var mi := MeshInstance3D.new()
					mi.mesh = c
					mi.position.y = taille.y * float(bague[0])
					racine.add_child(mi)
		"baies", "noisettes", "chataignes", "chataignes_grillees":
			var grain := SphereMesh.new()
			var rg := taille.y * 0.5
			grain.radius = rg
			grain.height = rg * 2.0
			grain.radial_segments = 6
			grain.rings = 3
			grain.material = _flat(couleur)
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = grain
			var n := 9 if type == "baies" else 6
			mm.instance_count = n
			for k in n:
				var a := float(k) * 2.4
				var d := (taille.x * 0.5 - rg) * sqrt(float(k) / float(n))
				mm.set_instance_transform(k, Transform3D(Basis.IDENTITY, Vector3(cos(a) * d, 0.0, sin(a) * d)))
			var tas := MultiMeshInstance3D.new()
			tas.multimesh = mm
			racine.add_child(tas)
		_:
			# Des feuilles larges, à plat.
			var feuille := BoxMesh.new()
			feuille.size = Vector3(taille.x * 0.55, taille.y * 0.3, taille.z)
			feuille.material = _flat(couleur)
			racine.mesh = feuille
			racine.rotation.y = 0.4
			var autre := MeshInstance3D.new()
			autre.mesh = feuille
			autre.rotation.y = -1.0
			autre.position = Vector3(taille.x * 0.2, taille.y * 0.3, 0.0)
			racine.add_child(autre)
	return racine


static func _flat(couleur: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = couleur
	m.roughness = 0.8
	return m
