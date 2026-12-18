extends RefCounted
## Fabrique d'un personnage de la vitrine : un squelette et un maillage unique, tous deux
## générés par le code. Le corps est fait de « manches » (des anneaux reliés entre eux) ;
## la silhouette vient du vêtement, pas de l'anatomie.
##
## Repère : le personnage regarde vers -Z, sa droite est +X, le haut est +Y, en mètres.
## Les os n'ont pas de parent : chacun reçoit directement sa pose dans le repère du squelette.

enum { BASSIN, VENTRE, POITRINE, COU, TETE, BRAS_G, BRAS_D, AVANT_G, AVANT_D, MAIN_G, MAIN_D,
		CUISSE_G, CUISSE_D, TIBIA_G, TIBIA_D, PIED_G, PIED_D, BATTE }
const NOMS := ["bassin", "ventre", "poitrine", "cou", "tete", "bras_g", "bras_d", "avant_g", "avant_d",
		"main_g", "main_d", "cuisse_g", "cuisse_d", "tibia_g", "tibia_d", "pied_g", "pied_d", "batte"]
const COTES := 14

var m: Dictionary = {}            # mesures du corps
var repos: Array[Transform3D] = []  # pose de repos de chaque os
var squelette: Skeleton3D
var corps: MeshInstance3D

var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _b := PackedInt32Array()
var _w := PackedFloat32Array()
var _i := PackedInt32Array()
var _type := ""
var _rng := RandomNumberGenerator.new()


## Repère d'un os : son axe Y suit "y", son axe Z s'approche de "vers".
static func base(y: Vector3, vers: Vector3) -> Basis:
	y = y.normalized()
	var x := y.cross(vers)
	if x.length() < 0.0001:
		x = y.cross(Vector3.RIGHT)
		if x.length() < 0.0001:
			x = y.cross(Vector3.UP)
	x = x.normalized()
	return Basis(x, y, x.cross(y))


static func mesures(type: String, graine: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([type, graine])
	var s := 1.0 if graine == 0 else rng.randf_range(0.94, 1.05)   # taille
	var c := 1.0 if graine == 0 else rng.randf_range(0.92, 1.16)   # corpulence
	if type == "zombie":
		c *= 0.96
	var out := {
		"s": s, "c": c,
		"cheville": 0.085 * s, "tibia": 0.425 * s, "cuisse": 0.43 * s,
		"hanche_x": 0.092 * s * c, "hanche_bas": 0.06 * s,
		"ventre": 0.12 * s, "poitrine": 0.16 * s, "cou": 0.25 * s, "tete": 0.07 * s,
		"epaule": Vector3(0.185 * s * c, 0.19 * s, 0.0),
		"bras": 0.29 * s, "avant": 0.255 * s, "main": 0.08 * s,
		"talon": 0.065 * s, "avant_pied": 0.165 * s, "pointe": 0.2 * s,
		"batte": 0.8,
	}
	out["bassin_y"] = out["cheville"] + out["tibia"] + out["cuisse"] + out["hanche_bas"]
	out["jambe"] = out["tibia"] + out["cuisse"]
	return out


## "sac" : le survivant porte son sac et sa couverture roulée (le jeu, lui, montre le vrai sac
## du joueur, ou rien : voir player.gd).
func construire(type: String, graine: int, sac := true) -> void:
	_avec_sac = sac
	_type = type
	_rng.seed = hash([type, graine, 7])
	m = mesures(type, graine)
	_poses_de_repos()
	if type == "zombie":
		_corps_zombie()
	else:
		_corps_survivant()
	_normales()

	squelette = Skeleton3D.new()
	for k in NOMS.size():
		squelette.add_bone(NOMS[k])
		squelette.set_bone_rest(k, repos[k])
		squelette.set_bone_pose_position(k, repos[k].origin)
		squelette.set_bone_pose_rotation(k, repos[k].basis.get_rotation_quaternion())

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _v
	arrays[Mesh.ARRAY_NORMAL] = _n
	arrays[Mesh.ARRAY_COLOR] = _c
	arrays[Mesh.ARRAY_BONES] = _b
	arrays[Mesh.ARRAY_WEIGHTS] = _w
	arrays[Mesh.ARRAY_INDEX] = _i
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.93
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, mat)
	# Le maillage suit des os qui s'éloignent de leur pose de repos (chute, coups) :
	# une boîte englobante large évite qu'il disparaisse au bord de l'écran.
	mesh.custom_aabb = AABB(Vector3(-2.2, -0.6, -2.2), Vector3(4.4, 3.2, 4.4))
	corps = MeshInstance3D.new()
	corps.mesh = mesh
	squelette.add_child(corps)
	corps.skin = squelette.create_skin_from_rest_transforms()
	corps.skeleton = NodePath("..")


# --- Squelette ---

func _poses_de_repos() -> void:
	repos.resize(NOMS.size())
	var by: float = m["bassin_y"]
	var y := by
	repos[BASSIN] = Transform3D(Basis.IDENTITY, Vector3(0, y, 0))
	y += m["ventre"]
	repos[VENTRE] = Transform3D(Basis.IDENTITY, Vector3(0, y, 0))
	y += m["poitrine"]
	repos[POITRINE] = Transform3D(Basis.IDENTITY, Vector3(0, y, 0))
	var py := y
	y += m["cou"]
	repos[COU] = Transform3D(Basis.IDENTITY, Vector3(0, y, 0))
	y += m["tete"]
	repos[TETE] = Transform3D(Basis.IDENTITY, Vector3(0, y, 0))
	for k in 2:
		var cote := -1.0 if k == 0 else 1.0
		var ep: Vector3 = m["epaule"]
		var epaule := Vector3(cote * ep.x, py + ep.y, 0)
		var d := dir_bras(cote)
		var bb := base(d, Vector3.BACK)
		repos[BRAS_G + k] = Transform3D(bb, epaule)
		repos[AVANT_G + k] = Transform3D(bb, epaule + d * m["bras"])
		repos[MAIN_G + k] = Transform3D(bb, epaule + d * (m["bras"] + m["avant"]))
		var hanche := Vector3(cote * m["hanche_x"], by - m["hanche_bas"], 0)
		var bj := base(Vector3.DOWN, Vector3.FORWARD)
		repos[CUISSE_G + k] = Transform3D(bj, hanche)
		repos[TIBIA_G + k] = Transform3D(bj, hanche + Vector3.DOWN * m["cuisse"])
		repos[PIED_G + k] = Transform3D(Basis.IDENTITY, Vector3(hanche.x, m["cheville"], 0))
	repos[BATTE] = Transform3D(Basis.IDENTITY, Vector3(0.5, 0.6, -0.5))


static func dir_bras(cote: float) -> Vector3:
	return Vector3(cote * 0.1, -1.0, 0.0).normalized()


# --- Corps ---

func _corps_survivant() -> void:
	var veste := Color(0.2, 0.205, 0.155)
	var pantalon := Color(0.125, 0.135, 0.16)
	var cuir := Color(0.085, 0.07, 0.058)
	var peau := Color(0.62, 0.47, 0.38)    # assez claire pour qu'on lise un visage sous la capuche, même par temps gris
	var toile := Color(0.29, 0.25, 0.18)
	_jambes(pantalon, pantalon.darkened(0.25), 1.12, 0.0)
	_chaussure(0, cuir, false)
	_chaussure(1, cuir, false)
	_tronc(veste, 0.0, 1.0)
	_bras(0, veste, veste, Color(0.11, 0.105, 0.1), 1.08)
	_bras(1, veste, veste, Color(0.11, 0.105, 0.1), 1.08)
	_tete(peau, peau.darkened(0.55), Color(0.12, 0.115, 0.11))
	_capuche(veste.darkened(0.12))
	if _avec_sac:
		_sac(toile)
	_batte()


func _corps_zombie() -> void:
	var peau := Color(0.45, 0.48, 0.41)
	var chemise := Color(0.37, 0.38, 0.39)
	var pantalon := Color(0.2, 0.185, 0.165)
	var cuir := Color(0.1, 0.085, 0.075)
	_jambes(pantalon, pantalon.darkened(0.4), 1.0, 0.035)
	_chaussure(0, peau.darkened(0.25), true)   # un pied nu
	_chaussure(1, cuir, false)
	_tronc(chemise, 0.05, 0.94)
	_bras(0, chemise, peau, peau.darkened(0.1), 0.95, true)   # manche arrachée au coude
	_bras(1, chemise, chemise, peau.darkened(0.3), 0.95)
	_tete(peau, Color(0.085, 0.078, 0.07), peau)
	# Sang séché : la seule teinte rouge du personnage.
	var sang := Color(0.2, 0.045, 0.04)
	var py: float = repos[POITRINE].origin.y
	_tache(Vector3(0.07, py + 0.17, -0.12), 0.1, sang, 0.8)
	_tache(Vector3(0.02, py + 0.06, -0.14), 0.075, sang, 0.6)
	_tache(Vector3(0.1, py - 0.03, -0.13), 0.06, sang, 0.45)
	_tache(Vector3(-0.1, py - 0.12, -0.12), 0.09, Color(0.14, 0.13, 0.11), 0.6)
	_tache(Vector3(-0.02, repos[TETE].origin.y + 0.0, -0.1), 0.07, sang, 0.8)
	_tache(repos[MAIN_D].origin + Vector3(0, -0.05, 0), 0.1, sang, 0.75)
	_tache(Vector3(-0.14, repos[BASSIN].origin.y + 0.05, -0.08), 0.12, Color(0.12, 0.11, 0.09), 0.7)


func _jambes(couleur: Color, bas: Color, ample: float, frange: float) -> void:
	var by: float = m["bassin_y"]
	var c: float = m["c"]
	# Bassin : le fond du pantalon, qui relie les deux jambes.
	var fond := []
	fond.append(_anneau(Vector3(0, by - m["hanche_bas"] - 0.07, 0.005), Vector3(0.135 * c, 0, 0), Vector3(0, 0, 0.09), {BASSIN: 1.0}, couleur, 0.75))
	fond.append(_anneau(Vector3(0, by - 0.03, 0.01), Vector3(0.172 * c, 0, 0), Vector3(0, 0, 0.115 * c), {BASSIN: 1.0}, couleur, 0.8))
	fond.append(_anneau(Vector3(0, by + 0.07, 0.005), Vector3(0.16 * c, 0, 0), Vector3(0, 0, 0.108 * c), {BASSIN: 1.0}, couleur, 0.85))
	_peau(fond, true, true)
	for k in 2:
		var cote := -1.0 if k == 0 else 1.0
		var h: Vector3 = repos[CUISSE_G + k].origin
		var genou: float = h.y - m["cuisse"]
		var chev: float = m["cheville"]
		var cu := CUISSE_G + k
		var ti := TIBIA_G + k
		var a := ample * c
		var sec := [
			[h.y + 0.06, 0.08, 0.092, {BASSIN: 1.0}, couleur],
			[h.y - 0.03, 0.086, 0.098, {BASSIN: 0.5, cu: 0.5}, couleur],
			[h.y - 0.13, 0.08, 0.09, {cu: 1.0}, couleur],
			[genou + 0.11, 0.067, 0.072, {cu: 1.0}, couleur],
			[genou + 0.035, 0.062, 0.068, {cu: 0.72, ti: 0.28}, couleur],
			[genou - 0.035, 0.06, 0.066, {cu: 0.28, ti: 0.72}, couleur],
			[genou - 0.12, 0.058, 0.066, {ti: 1.0}, couleur],
			[chev + 0.16, 0.05, 0.056, {ti: 1.0}, couleur.lerp(bas, 0.5)],
			[chev + 0.045, 0.054, 0.06, {ti: 1.0}, bas],
		]
		var anneaux := []
		for s in sec:
			var y: float = s[0]
			var dx := -cote * 0.012 if y > genou else 0.0
			var fr := Vector3(0, frange, 0) if s == sec[-1] else Vector3.ZERO
			anneaux.append(_anneau(Vector3(h.x + dx, y, 0.004), Vector3(s[1] * a, 0, 0), Vector3(0, 0, s[2] * a), s[3], s[4], 1.0, fr))
		_peau(anneaux, true, false)


func _chaussure(k: int, couleur: Color, nu: bool) -> void:
	var a: Vector3 = repos[PIED_G + k].origin
	var pi := PIED_G + k
	var s: float = m["s"]
	var g := 0.86 if nu else 1.0
	var sec := [
		[0.078, 0.03, 0.028, 0.026],
		[0.05, 0.046, 0.041, 0.046],
		[0.0, 0.056, 0.046, 0.056],
		[-0.07, 0.043, 0.05, 0.043],
		[-0.14, 0.033, 0.052, 0.033],
		[-0.19, 0.026, 0.043, 0.026],
		[-0.207, 0.02, 0.026, 0.018],
	]
	var anneaux := []
	for e in sec:
		var teinte := couleur.darkened(0.2) if e[0] < -0.1 else couleur
		anneaux.append(_anneau(Vector3(a.x, e[1] * s * g, e[0] * s), Vector3(e[2] * s * g, 0, 0), Vector3(0, e[3] * s * g, 0), {pi: 1.0}, teinte, 0.62))
	_peau(anneaux, true, true)
	# Tige (ou cheville nue), à cheval sur le pied et le tibia.
	var tige := []
	tige.append(_anneau(Vector3(a.x, a.y - 0.03, 0.005), Vector3(0.043 * g, 0, 0), Vector3(0, 0, 0.05 * g), {pi: 1.0}, couleur))
	tige.append(_anneau(Vector3(a.x, a.y + 0.03, 0.005), Vector3(0.042 * g, 0, 0), Vector3(0, 0, 0.046 * g), {pi: 0.5, TIBIA_G + k: 0.5}, couleur))
	tige.append(_anneau(Vector3(a.x, a.y + 0.1, 0.004), Vector3(0.04 * g, 0, 0), Vector3(0, 0, 0.044 * g), {TIBIA_G + k: 1.0}, couleur))
	_peau(tige, false, false)


## Le haut du corps : veste ou chemise, du bas des hanches jusqu'au col.
func _tronc(couleur: Color, frange: float, ampleur: float) -> void:
	var by: float = m["bassin_y"]
	var vy: float = repos[VENTRE].origin.y
	var py: float = repos[POITRINE].origin.y
	var cy: float = repos[COU].origin.y
	var c: float = m["c"] * ampleur
	var sombre := couleur.darkened(0.18)
	var sec := [
		[by - 0.115, 0.004, 0.19, 0.138, {BASSIN: 1.0}, sombre, 0.85, frange],
		[by + 0.0, 0.004, 0.182, 0.132, {BASSIN: 0.75, VENTRE: 0.25}, couleur, 0.85, 0.0],
		[vy, 0.002, 0.168, 0.122, {VENTRE: 0.8, BASSIN: 0.2}, couleur, 0.85, 0.0],
		[vy + 0.08, 0.0, 0.176, 0.126, {VENTRE: 0.5, POITRINE: 0.5}, couleur, 0.85, 0.0],
		[py + 0.02, -0.004, 0.19, 0.134, {POITRINE: 1.0}, couleur, 0.85, 0.0],
		[py + 0.12, 0.0, 0.196, 0.128, {POITRINE: 1.0}, couleur, 0.85, 0.0],
		[py + 0.19, 0.006, 0.172, 0.105, {POITRINE: 1.0}, couleur, 0.9, 0.0],
		[cy - 0.02, 0.01, 0.1, 0.088, {POITRINE: 0.6, COU: 0.4}, couleur, 1.0, 0.0],
		[cy + 0.025, 0.012, 0.066, 0.07, {COU: 1.0}, sombre, 1.0, 0.0],
	]
	var anneaux := []
	for j in sec.size():
		var s: Array = sec[j]
		anneaux.append(_anneau(Vector3(0, s[0], s[1]), Vector3(s[2] * c, 0, 0), Vector3(0, 0, s[3] * c), s[4], s[5], s[6], Vector3(0, s[7], 0)))
		if j < sec.size() - 1:
			# Un anneau intermédiaire : plus de sommets pour les plis et les taches.
			var t: Array = sec[j + 1]
			var poids := {}
			for o in s[4]:
				poids[o] = s[4][o] * 0.5
			for o in t[4]:
				poids[o] = poids.get(o, 0.0) + t[4][o] * 0.5
			var coul: Color = (s[5] as Color).lerp(t[5], 0.5)
			anneaux.append(_anneau(Vector3(0, (s[0] + t[0]) * 0.5, (s[1] + t[1]) * 0.5), Vector3((s[2] + t[2]) * 0.5 * c, 0, 0), Vector3(0, 0, (s[3] + t[3]) * 0.5 * c), poids, coul, (s[6] + t[6]) * 0.5))
	_peau(anneaux, false, true)


func _bras(k: int, manche: Color, avant_bras: Color, main: Color, ample: float, arrachee := false) -> void:
	var cote := -1.0 if k == 0 else 1.0
	var ep: Vector3 = repos[BRAS_G + k].origin
	var d := dir_bras(cote)
	var bb: Basis = repos[BRAS_G + k].basis
	var lb: float = m["bras"]
	var la: float = m["avant"]
	var br := BRAS_G + k
	var av := AVANT_G + k
	var ma := MAIN_G + k
	var c: float = m["c"] * ample
	var sec := [
		[-0.07, 0.022, {POITRINE: 0.85, br: 0.15}, manche],
		[-0.045, 0.047, {POITRINE: 0.75, br: 0.25}, manche],
		[-0.005, 0.06, {POITRINE: 0.55, br: 0.45}, manche],
		[0.045, 0.062, {br: 0.75, POITRINE: 0.25}, manche],
		[0.11, 0.056, {br: 1.0}, manche],
		[lb - 0.06, 0.05, {br: 1.0}, manche],
		[lb - 0.015, 0.048, {br: 0.65, av: 0.35}, manche],
		[lb + 0.03, 0.047, {br: 0.25, av: 0.75}, avant_bras],
		[lb + 0.09, 0.045, {av: 1.0}, avant_bras],
		[lb + la - 0.035, 0.038, {av: 1.0}, avant_bras],
	]
	var anneaux := []
	for idx in sec.size():
		var s: Array = sec[idx]
		var r: float = s[1] * c
		if arrachee and idx >= 7:
			r *= 0.78   # bras nu, plus fin que la manche
		var fr := d * 0.03 if arrachee and idx == 6 else Vector3.ZERO
		anneaux.append(_anneau(ep + d * s[0], bb.x * r, bb.z * r, s[2], s[3], 1.0, fr))
	_peau(anneaux, true, true)
	# Main : une moufle plate, paume vers la cuisse.
	var p := ep + d * (lb + la)
	var m_sec := [
		[-0.03, 0.024, 0.03, {av: 0.5, ma: 0.5}],
		[0.02, 0.022, 0.042, {ma: 1.0}],
		[0.065, 0.021, 0.04, {ma: 1.0}],
		[0.1, 0.014, 0.024, {ma: 1.0}],
	]
	var doigts := []
	for s in m_sec:
		doigts.append(_anneau(p + d * s[0], bb.x * s[1], bb.z * s[2], s[3], main))
	_peau(doigts, true, true)


func _tete(peau: Color, dessus: Color, bas: Color) -> void:
	var t: Vector3 = repos[TETE].origin
	var cy: float = repos[COU].origin.y
	var s: float = m["s"]
	# Cou.
	var cou := []
	cou.append(_anneau(Vector3(0, cy - 0.03, 0.012), Vector3(0.05, 0, 0), Vector3(0, 0, 0.052), {COU: 1.0}, bas))
	cou.append(_anneau(Vector3(0, t.y + 0.02, 0.006), Vector3(0.047, 0, 0), Vector3(0, 0, 0.05), {COU: 0.5, TETE: 0.5}, bas))
	_peau(cou, false, false)
	# Crâne : un ovoïde, plus étroit au menton.
	var centre := t + Vector3(0, 0.075 * s, -0.012)
	var crane := []
	var n := 12                           # assez d'anneaux pour qu'un visage s'y lise
	var survivant := _type != "zombie"
	for j in n + 1:
		var a := PI * float(j) / n            # du menton au sommet
		var y := -cos(a) * 0.12 * s
		var r := sin(a)
		var menton := 0.8 if a < PI * 0.45 else 1.0
		var teinte := bas if a < PI * (0.2 if survivant else 0.3) else peau
		if a > PI * (0.7 if survivant else 0.62):
			teinte = dessus
		crane.append(_anneau(centre + Vector3(0, y, 0.01 * (1.0 - r)), Vector3(0.079 * s * r * menton + 0.001, 0, 0), Vector3(0, 0, 0.097 * s * r + 0.001), {TETE: 1.0}, teinte))
	_peau(crane, true, true)
	if _type == "zombie":
		# Orbites et bouche : des ombres, pas des traits.
		var creux := Color(0.06, 0.055, 0.05)
		_tache(centre + Vector3(-0.034, 0.012, -0.088), 0.026, creux, 0.9, TETE)
		_tache(centre + Vector3(0.034, 0.012, -0.088), 0.026, creux, 0.9, TETE)
		_tache(centre + Vector3(0.006, -0.055, -0.08), 0.03, Color(0.1, 0.03, 0.03), 0.9, TETE)
	else:
		# Un visage qu'on lit sous la capuche : sourcils et bouche en ombres légères, deux yeux.
		_tache(centre + Vector3(0.0, 0.038 * s, -0.09 * s), 0.04, peau.darkened(0.3), 0.55, TETE)
		_tache(centre + Vector3(0.0, -0.05 * s, -0.085 * s), 0.022, peau.darkened(0.35), 0.6, TETE)
		for cote: float in [-1.0, 1.0]:
			var oeil := centre + Vector3(cote * 0.031 * s, 0.014 * s, -0.093 * s)
			var yeux := []
			yeux.append(_anneau(oeil + Vector3(0, 0, 0.006), Vector3(0.011 * s, 0, 0), Vector3(0, 0.0065 * s, 0), {TETE: 1.0}, Color(0.05, 0.045, 0.04), 1.0, Vector3.ZERO, 0.0))
			yeux.append(_anneau(oeil + Vector3(0, 0, -0.004), Vector3(0.011 * s, 0, 0), Vector3(0, 0.0065 * s, 0), {TETE: 1.0}, Color(0.05, 0.045, 0.04), 1.0, Vector3.ZERO, 0.0))
			_peau(yeux, true, true)


func _capuche(couleur: Color) -> void:
	var t: Vector3 = repos[TETE].origin
	var s: float = m["s"]
	var cy := t.y + 0.07 * s
	var sec := [
		[-0.13, cy + 0.016, 0.1, 0.13, couleur.darkened(0.2)],    # le bord, peu avancé : le visage reste au jour
		[-0.118, cy + 0.014, 0.107, 0.139, couleur],
		[-0.06, cy + 0.006, 0.112, 0.146, couleur],
		[0.03, cy + 0.0, 0.112, 0.148, couleur],
		[0.1, cy - 0.016, 0.094, 0.126, couleur],
		[0.142, cy - 0.04, 0.05, 0.07, couleur],
	]
	var anneaux := []
	for e in sec:
		anneaux.append(_anneau(Vector3(0, e[1], e[0] * s), Vector3(e[2] * s, 0, 0), Vector3(0, e[3] * s, 0), {TETE: 0.85, COU: 0.15}, e[4]))
	_peau(anneaux, false, true)


var _avec_sac := true

func _sac(couleur: Color) -> void:
	var vy: float = repos[VENTRE].origin.y
	var py: float = repos[POITRINE].origin.y
	var z := 0.215
	var sec := [
		[vy - 0.02, 0.11, 0.06, {VENTRE: 0.5, POITRINE: 0.5}],
		[vy + 0.03, 0.15, 0.088, {VENTRE: 0.35, POITRINE: 0.65}],
		[py + 0.13, 0.15, 0.085, {POITRINE: 1.0}],
		[py + 0.19, 0.115, 0.06, {POITRINE: 1.0}],
	]
	var anneaux := []
	for e in sec:
		anneaux.append(_anneau(Vector3(0, e[0], z), Vector3(e[1], 0, 0), Vector3(0, 0, e[2]), e[3], couleur, 0.55))
	_peau(anneaux, true, true)
	# Une couverture roulée, sanglée au-dessus du sac.
	var rouleau := []
	var gris := Color(0.23, 0.24, 0.22)
	for x: float in [-0.17, -0.15, 0.15, 0.17]:
		var r := 0.035 if absf(x) > 0.16 else 0.056
		rouleau.append(_anneau(Vector3(x, py + 0.235, z - 0.01), Vector3(0, r, 0), Vector3(0, 0, r), {POITRINE: 1.0}, gris))
	_peau(rouleau, true, true)
	# Bretelles : deux bandes qui passent par-dessus l'épaule.
	for cote: float in [-1.0, 1.0]:
		var bande := []
		for e: Array in [[py + 0.0, -0.127], [py + 0.1, -0.128], [py + 0.17, -0.1], [py + 0.212, -0.02], [py + 0.19, 0.08], [py + 0.14, 0.14]]:
			bande.append(_anneau(Vector3(cote * 0.118, e[0], e[1]), Vector3(0.02, 0, 0), Vector3(0, 0.009, 0.009), {POITRINE: 1.0}, couleur.darkened(0.45), 0.6))
		_peau(bande, true, true)


func _batte() -> void:
	var o: Vector3 = repos[BATTE].origin
	var bois := Color(0.5, 0.41, 0.28)
	var bande := Color(0.12, 0.115, 0.11)
	var sec := [[0.0, 0.019, bande], [0.016, 0.021, bande], [0.032, 0.0135, bande], [0.27, 0.0145, bande],
			[0.28, 0.0145, bois], [0.52, 0.026, bois], [0.74, 0.0325, bois.darkened(0.12)], [0.79, 0.027, bois.darkened(0.2)]]
	var anneaux := []
	for e in sec:
		anneaux.append(_anneau(o + Vector3(0, e[0], 0), Vector3(e[1], 0, 0), Vector3(0, 0, e[1]), {BATTE: 1.0}, e[2], 1.0, Vector3.ZERO, 0.0))
	_peau(anneaux, true, true)


# --- Outils de maillage ---

## Ajoute un anneau de sommets. "carre" < 1 équarrit la section ; "frange" décale chaque
## sommet au hasard le long d'un vecteur (ourlet déchiré).
func _anneau(centre: Vector3, ax: Vector3, az: Vector3, poids: Dictionary, couleur: Color,
		carre := 1.0, frange := Vector3.ZERO, grain := 0.07) -> Dictionary:
	var debut := _v.size()
	var os := poids.keys()
	var total := 0.0
	for o in os:
		total += poids[o]
	for k in COTES:
		var a := TAU * float(k) / COTES
		var ca := cos(a)
		var sa := sin(a)
		if carre != 1.0:
			ca = signf(ca) * pow(absf(ca), carre)
			sa = signf(sa) * pow(absf(sa), carre)
		var p := centre + ax * ca + az * sa
		if frange != Vector3.ZERO:
			p += frange * _rng.randf_range(-1.0, 1.0)
		_v.append(p)
		_n.append(Vector3.ZERO)
		var f := 1.0 + _rng.randf_range(-grain, grain)
		_c.append(Color(couleur.r * f, couleur.g * f, couleur.b * f))
		for j in 4:
			if j < os.size():
				_b.append(os[j])
				_w.append(poids[os[j]] / total)
			else:
				_b.append(0)
				_w.append(0.0)
	return {"debut": debut, "centre": centre, "poids": poids, "couleur": couleur}


## Relie des anneaux successifs en une manche, avec ou sans bouchons.
func _peau(anneaux: Array, bouchon_debut: bool, bouchon_fin: bool) -> void:
	for j in anneaux.size() - 1:
		var a: Dictionary = anneaux[j]
		var b: Dictionary = anneaux[j + 1]
		var milieu: Vector3 = (a["centre"] + b["centre"]) * 0.5
		for k in COTES:
			var k2 := (k + 1) % COTES
			var a0: int = a["debut"] + k
			var a1: int = a["debut"] + k2
			var b0: int = b["debut"] + k
			var b1: int = b["debut"] + k2
			var ext := (_v[a0] + _v[a1] + _v[b0] + _v[b1]) * 0.25 - milieu
			_tri(a0, b0, a1, ext)
			_tri(a1, b0, b1, ext)
	if bouchon_debut:
		_bouchon(anneaux[0], anneaux[0]["centre"] - anneaux[1]["centre"])
	if bouchon_fin:
		_bouchon(anneaux[-1], anneaux[-1]["centre"] - anneaux[-2]["centre"])


func _bouchon(a: Dictionary, ext: Vector3) -> void:
	var centre := _v.size()
	_v.append(a["centre"])
	_n.append(Vector3.ZERO)
	_c.append(a["couleur"])
	var os: Array = a["poids"].keys()
	var total := 0.0
	for o in os:
		total += a["poids"][o]
	for j in 4:
		if j < os.size():
			_b.append(os[j])
			_w.append(a["poids"][os[j]] / total)
		else:
			_b.append(0)
			_w.append(0.0)
	for k in COTES:
		_tri(centre, a["debut"] + k, a["debut"] + (k + 1) % COTES, ext)


## Un triangle dont la face avant regarde vers "ext" (Godot : sens horaire = face avant).
func _tri(a: int, b: int, c: int, ext: Vector3) -> void:
	var n := (_v[b] - _v[a]).cross(_v[c] - _v[a])
	if n.dot(ext) > 0.0:
		var t := b
		b = c
		c = t
		n = -n
	_i.append(a)
	_i.append(b)
	_i.append(c)
	_n[a] -= n
	_n[b] -= n
	_n[c] -= n


func _normales() -> void:
	for k in _n.size():
		_n[k] = _n[k].normalized() if _n[k].length() > 0.0 else Vector3.UP


## Teinte les sommets proches d'un point (tache, orbite). "os" >= 0 : seulement ceux de cet os.
func _tache(centre: Vector3, rayon: float, couleur: Color, force: float, os := -1) -> void:
	for k in _v.size():
		var d := _v[k].distance_to(centre)
		if d < rayon:
			if os >= 0 and _b[k * 4] != os:
				continue
			var f := force * smoothstep(rayon, rayon * 0.35, d)
			_c[k] = _c[k].lerp(couleur, f)
