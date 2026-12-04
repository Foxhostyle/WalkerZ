extends Node3D
## Le corps visible d'un animal (voir faune.gd) : il suit la fiche que l'hôte tient à jour dans
## Net.animals, et en déduit son allure. Les pattes avancent avec la distance parcourue.

const Faune := preload("res://scripts/faune.gd")

## Gabarits, en mètres. long : du poitrail à la croupe ; garrot : hauteur du dos ; ventre : rayon
## du corps ; patte : longueur ; foulee : distance d'un cycle de pattes au pas.
const GABARITS := {
	"lapin": {"long": 0.3, "garrot": 0.17, "ventre": 0.075, "patte": 0.1, "foulee": 0.45,
		"robe": Color(0.47, 0.4, 0.31), "sombre": Color(0.36, 0.3, 0.24), "clair": Color(0.9, 0.88, 0.82)},
	"chevreuil": {"long": 0.85, "garrot": 0.72, "ventre": 0.17, "patte": 0.52, "foulee": 1.2,
		"robe": Color(0.5, 0.33, 0.2), "sombre": Color(0.3, 0.2, 0.14), "clair": Color(0.9, 0.87, 0.8)},
	"sanglier": {"long": 1.05, "garrot": 0.72, "ventre": 0.27, "patte": 0.4, "foulee": 1.0,
		"robe": Color(0.2, 0.17, 0.15), "sombre": Color(0.12, 0.1, 0.09), "clair": Color(0.75, 0.72, 0.65)},
}

static var _maillages: Dictionary = {}   # espèce -> {corps, tete, patte}
static var _matiere: StandardMaterial3D = null

var animal_id := -1
var espece := "chevreuil"

var _g: Dictionary = {}
var _tronc: Node3D = null
var _tete: Node3D = null
var _pattes: Array[Node3D] = []
var _phase := 0.0
var _allure := 0.0
var _couche := 0.0    # 0 debout, 1 couché
var _mort := 0.0      # 0 vivant, 1 étendu sur le flanc
var _sursaut := 0.0
var _carcasse: StaticBody3D = null


func _ready() -> void:
	_g = GABARITS[espece]
	var m := _modeles(espece)
	_tronc = Node3D.new()
	add_child(_tronc)
	_tronc.add_child(_piece(m["corps"]))
	_tete = Node3D.new()
	_tete.position = Vector3(0, float(_g["garrot"]) - float(_g["ventre"]) * 0.5, -float(_g["long"]) * 0.5)
	_tronc.add_child(_tete)
	_tete.add_child(_piece(m["tete"]))
	var hanche := float(_g["patte"])
	for i in 4:
		var patte := Node3D.new()
		patte.position = Vector3((-1.0 if i % 2 == 0 else 1.0) * float(_g["ventre"]) * 0.55, hanche,
			(-0.38 if i < 2 else 0.38) * float(_g["long"]))
		_tronc.add_child(patte)
		patte.add_child(_piece(m["patte"]))
		_pattes.append(patte)
	if Net.animals.has(animal_id) and Net.animals[animal_id]["mode"] == "mort":
		_mort = 1.0


func _piece(mesh: Mesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.visibility_range_end = 170.0
	return mi


func evenement(kind: String) -> void:
	if kind == "touche":
		_sursaut = 0.25


func _process(delta: float) -> void:
	if not Net.animals.has(animal_id):
		return
	var a: Dictionary = Net.animals[animal_id]
	var but: Vector3 = a["pos"]
	var avant := position
	if position.distance_to(but) > 25.0:
		position = but
	else:
		position = position.lerp(but, 1.0 - exp(-12.0 * delta))
	rotation.y = lerp_angle(rotation.y, a["yaw"], 1.0 - exp(-10.0 * delta))
	var fait := Vector2(position.x - avant.x, position.z - avant.z).length()
	_allure = lerpf(_allure, fait / maxf(delta, 0.001), 1.0 - exp(-8.0 * delta))
	var mode: String = a["mode"]
	_mort = move_toward(_mort, 1.0 if mode == "mort" else 0.0, delta * 2.5)
	_couche = move_toward(_couche, 1.0 if mode == "couche" else 0.0, delta * 1.5)
	_sursaut = maxf(0.0, _sursaut - delta)
	if mode == "mort" and _carcasse == null:
		_poser_carcasse()
	# Les pattes : au pas, en diagonale ; au galop, l'avant puis l'arrière, et le corps bondit.
	var galop := clampf((_allure - 3.0) / 3.0, 0.0, 1.0)
	_phase += fait / (float(_g["foulee"]) * lerpf(1.0, 2.4, galop)) * TAU
	var ampleur := clampf(_allure / 1.2, 0.0, 1.0) * lerpf(0.45, 0.95, galop) * (1.0 - _mort)
	for i in 4:
		var decale := (PI if (i == 1 or i == 2) else 0.0) * (1.0 - galop) + (0.0 if i < 2 else PI * 0.6) * galop
		var angle := sin(_phase + decale) * ampleur
		angle = lerpf(angle, 1.35 if i < 2 else -1.35, _couche)   # couché : les pattes repliées sous lui
		_pattes[i].rotation.x = lerpf(angle, 0.25 if i < 2 else -0.25, _mort)
	var bond := absf(sin(_phase)) * 0.09 * galop * float(_g["garrot"]) / 0.7
	var bas := (float(_g["patte"]) - float(_g["ventre"]) * 0.2) * _couche
	# Mort : étendu sur le flanc.
	_tronc.rotation.z = _mort * PI * 0.5
	_tronc.position = Vector3(float(_g["garrot"]) * 0.5 * _mort, bond - bas + (float(_g["ventre"]) * 0.75 - float(_g["patte"]) * 0.2) * _mort + _sursaut * 0.3, 0)
	# La tête : au sol quand il broute, haute quand il guette.
	var port := 0.0
	if mode == "broute":
		port = {"lapin": -0.2, "sanglier": -0.5}.get(espece, -1.5)
	elif mode == "guet":
		port = 0.3
	elif mode == "fuite" or mode == "charge":
		port = -0.25
	elif mode == "couche":
		port = -0.4
	_tete.rotation.x = lerpf(_tete.rotation.x, port * (1.0 - _mort), 1.0 - exp(-4.0 * delta))


## Une carcasse se vise du regard (pour la dépecer), comme un objet.
func _poser_carcasse() -> void:
	_carcasse = StaticBody3D.new()
	_carcasse.collision_layer = 2
	_carcasse.collision_mask = 0
	_carcasse.set_meta("carcasse_id", animal_id)
	var forme := BoxShape3D.new()
	forme.size = Vector3(float(_g["garrot"]) + 0.3, float(_g["ventre"]) * 2.0 + 0.2, float(_g["long"]) + 0.5)
	var col := CollisionShape3D.new()
	col.shape = forme
	col.position = Vector3(float(_g["garrot"]) * 0.4, float(_g["ventre"]), 0)
	_carcasse.add_child(col)
	add_child(_carcasse)


# --- Les maillages : quelques volumes simples, fondus en trois pièces par espèce ---

static func _modeles(e: String) -> Dictionary:
	if _maillages.has(e):
		return _maillages[e]
	if _matiere == null:
		_matiere = StandardMaterial3D.new()
		_matiere.vertex_color_use_as_albedo = true
		_matiere.roughness = 0.95
	var g: Dictionary = GABARITS[e]
	var long := float(g["long"])
	var garrot := float(g["garrot"])
	var ventre := float(g["ventre"])
	var patte := float(g["patte"])
	var robe: Color = g["robe"]
	var sombre: Color = g["sombre"]
	var clair: Color = g["clair"]
	var dos := garrot - ventre   # hauteur de l'axe du corps
	var corps := SurfaceTool.new()
	corps.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tete := SurfaceTool.new()
	tete.begin(Mesh.PRIMITIVE_TRIANGLES)
	var jambe := SurfaceTool.new()
	jambe.begin(Mesh.PRIMITIVE_TRIANGLES)
	match e:
		"chevreuil":
			_boule(corps, Vector3(0, dos, 0), Vector3(ventre, ventre, long * 0.62), robe)
			_boule(corps, Vector3(0, dos + 0.02, long * 0.42), Vector3(ventre * 0.95, ventre * 0.98, ventre * 1.1), robe)
			_boule(corps, Vector3(0, dos + 0.04, long * 0.6), Vector3(ventre * 0.6, ventre * 0.7, 0.04), clair)   # le miroir, blanc
			_tube(tete, Vector3(0, 0, 0.05), Vector3(0, 0.3, -0.16), 0.075, 0.05, robe)   # le cou
			_boule(tete, Vector3(0, 0.34, -0.22), Vector3(0.055, 0.06, 0.1), robe)
			_boule(tete, Vector3(0, 0.31, -0.32), Vector3(0.032, 0.035, 0.05), sombre)   # le museau
			for cote: float in [-1.0, 1.0]:
				_boule(tete, Vector3(cote * 0.065, 0.42, -0.17), Vector3(0.022, 0.065, 0.035), sombre)   # les oreilles
			_tube(jambe, Vector3.ZERO, Vector3(0, -patte * 0.5, 0.01), 0.04, 0.024, robe)
			_tube(jambe, Vector3(0, -patte * 0.5, 0.01), Vector3(0, -patte, 0), 0.022, 0.016, sombre)
		"sanglier":
			_boule(corps, Vector3(0, dos, 0.05), Vector3(ventre * 0.9, ventre * 0.95, long * 0.55), robe)
			_boule(corps, Vector3(0, dos + 0.06, -long * 0.25), Vector3(ventre * 0.95, ventre * 1.15, long * 0.33), sombre)   # le garrot, massif
			_tube(corps, Vector3(0, dos + 0.05, long * 0.52), Vector3(0, dos - 0.12, long * 0.6), 0.015, 0.01, sombre)   # la queue
			_tube(tete, Vector3(0, 0.0, 0.1), Vector3(0, -0.1, -0.3), 0.19, 0.075, sombre)   # la hure, en coin
			_boule(tete, Vector3(0, -0.11, -0.32), Vector3(0.06, 0.055, 0.04), robe.lightened(0.15))   # le groin
			for cote: float in [-1.0, 1.0]:
				_boule(tete, Vector3(cote * 0.11, 0.14, -0.02), Vector3(0.035, 0.07, 0.04), sombre)
				_tube(tete, Vector3(cote * 0.05, -0.12, -0.26), Vector3(cote * 0.075, -0.05, -0.27), 0.012, 0.004, clair)   # les défenses
			_tube(jambe, Vector3.ZERO, Vector3(0, -patte * 0.55, 0), 0.065, 0.035, sombre)
			_tube(jambe, Vector3(0, -patte * 0.55, 0), Vector3(0, -patte, 0), 0.032, 0.024, sombre)
		_:
			_boule(corps, Vector3(0, dos, 0.02), Vector3(ventre, ventre, long * 0.5), robe)
			_boule(corps, Vector3(0, dos + 0.02, long * 0.22), Vector3(ventre * 1.05, ventre * 1.1, long * 0.3), robe)   # l'arrière-train, rond
			_boule(corps, Vector3(0, dos + 0.03, long * 0.5), Vector3(0.03, 0.03, 0.03), clair)   # la queue
			_boule(tete, Vector3(0, 0.04, -0.05), Vector3(0.042, 0.045, 0.06), robe)
			for cote: float in [-1.0, 1.0]:
				_boule(tete, Vector3(cote * 0.022, 0.13, -0.02), Vector3(0.014, 0.065, 0.022), sombre)   # les oreilles
			_tube(jambe, Vector3.ZERO, Vector3(0, -patte, -0.02), 0.022, 0.016, robe)
	var out := {}
	for piece: Array in [["corps", corps], ["tete", tete], ["patte", jambe]]:
		var st: SurfaceTool = piece[1]
		st.generate_normals()
		var mesh := st.commit()
		mesh.surface_set_material(0, _matiere)
		out[piece[0]] = mesh
	_maillages[e] = out
	return out


## Un ellipsoïde grossier.
static func _boule(st: SurfaceTool, centre: Vector3, rayons: Vector3, couleur: Color) -> void:
	var tours := 8
	var rangs := 5
	st.set_color(couleur)
	for j in rangs:
		var a0 := PI * float(j) / rangs
		var a1 := PI * float(j + 1) / rangs
		for i in tours:
			var b0 := TAU * float(i) / tours
			var b1 := TAU * float(i + 1) / tours
			var p00 := centre + Vector3(sin(a0) * cos(b0), cos(a0), sin(a0) * sin(b0)) * rayons
			var p01 := centre + Vector3(sin(a0) * cos(b1), cos(a0), sin(a0) * sin(b1)) * rayons
			var p10 := centre + Vector3(sin(a1) * cos(b0), cos(a1), sin(a1) * sin(b0)) * rayons
			var p11 := centre + Vector3(sin(a1) * cos(b1), cos(a1), sin(a1) * sin(b1)) * rayons
			if j > 0:
				st.add_vertex(p00)
				st.add_vertex(p01)
				st.add_vertex(p11)
			if j < rangs - 1:
				st.add_vertex(p00)
				st.add_vertex(p11)
				st.add_vertex(p10)


## Un tronc de cône entre deux points.
static func _tube(st: SurfaceTool, a: Vector3, b: Vector3, ra: float, rb: float, couleur: Color) -> void:
	var axe := (b - a).normalized()
	var u := axe.cross(Vector3.RIGHT if absf(axe.x) < 0.8 else Vector3.UP).normalized()
	var v := axe.cross(u)
	var tours := 7
	st.set_color(couleur)
	for i in tours:
		var b0 := TAU * float(i) / tours
		var b1 := TAU * float(i + 1) / tours
		var d0 := u * cos(b0) + v * sin(b0)
		var d1 := u * cos(b1) + v * sin(b1)
		st.add_vertex(a + d0 * ra)
		st.add_vertex(a + d1 * ra)
		st.add_vertex(b + d1 * rb)
		st.add_vertex(a + d0 * ra)
		st.add_vertex(b + d1 * rb)
		st.add_vertex(b + d0 * rb)
		st.add_vertex(b)
		st.add_vertex(b + d0 * rb)
		st.add_vertex(b + d1 * rb)
