extends RefCounted
## Fabrique d'un personnage de la vitrine : un squelette et un maillage unique, tous deux
## générés par le code. Le corps est fait de « manches » (des anneaux reliés entre eux) ;
## la silhouette vient du vêtement, pas de l'anatomie.
##
## Repère : le personnage regarde vers -Z, sa droite est +X, le haut est +Y, en mètres.
## Les os n'ont pas de parent : chacun reçoit directement sa pose dans le repère du squelette.

const Matieres := preload("res://scripts/vitrine/matieres.gd")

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
var _r := PackedFloat32Array()    # par sommet : position de repos et matière (CUSTOM0), corps venu d'un modèle
var _rn := PackedFloat32Array()   # par sommet : normale de repos (CUSTOM1)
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
	tenue = tenue_de(type, graine)
	if _depuis_modele(tenue, graine):
		# Le corps vient du modèle (modeles/perso_<tenue>.glb) ; le sac et la batte restent dessinés.
		if type != "zombie":
			if _avec_sac:
				_sac(Color(0.29, 0.25, 0.18))
			_batte()
	elif type == "zombie":
		tenue = ""
		_corps_zombie()
	else:
		tenue = ""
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
	var drapeaux := 0
	if tenue != "":
		# Ce que le code ajoute au modèle (sac, batte) : toile épaisse, sans ombre de plis.
		var region_ajout := float(Matieres.REGIONS["haut"])
		for k in range(_r.size() / 4, _v.size()):
			_r.append_array([_v[k].x, _v[k].y, _v[k].z, region_ajout])
			_rn.append_array([_n[k].x, _n[k].y, _n[k].z, 0.0])
		arrays[Mesh.ARRAY_CUSTOM0] = _r
		arrays[Mesh.ARRAY_CUSTOM1] = _rn
		drapeaux = (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, drapeaux)
	if tenue != "":
		# La même matière calculée que le décor : grain du tissu, peau, terre, pluie.
		mesh.surface_set_material(0, Matieres.get_mat("vivant"))
	else:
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
	if tenue != "":
		corps.set_instance_shader_parameter("salete", 0.75 if type == "zombie" else 0.3)


# --- Corps fait avec Blender (modeles/perso_<tenue>.glb, source modeles/sources/personnages.py) ---
# Le modèle est fait pour le gabarit de référence (graine 0), sur ce même squelette. Chaque sommet
# suit ses os : de leur pose de référence à celle de ce personnage, étiré à sa taille (le long de
# l'os) et à sa corpulence (en travers). Chaque partie porte sa « région » (le nom de sa matière) :
# le haut, le bas, les cheveux, la peau, les chaussures prennent des couleurs propres à la graine.

const TENUES_SURVIVANT := ["survivant", "civil_pull", "civil_veste"]
const TENUES_ZOMBIE := ["zombie", "zombie_sweat"]
## Les os d'un animal souple, dans l'ordre du fichier (modeles/sources/animaux_libres.py) :
## des pivots sans parent ; pattes 0 à 3 : avant gauche, arrière gauche, avant droite, arrière droite.
const OS_ANIMAL := ["corps", "tete", "patte_0", "patte_1", "patte_2", "patte_3", "queue"]
const PALETTES := {
	"haut": [Color(0.2, 0.205, 0.155), Color(0.12, 0.17, 0.3), Color(0.45, 0.16, 0.14), Color(0.3, 0.3, 0.32),
		Color(0.16, 0.25, 0.2), Color(0.5, 0.42, 0.3), Color(0.1, 0.1, 0.11), Color(0.55, 0.5, 0.42), Color(0.35, 0.22, 0.3)],
	"bas": [Color(0.125, 0.135, 0.16), Color(0.16, 0.22, 0.36), Color(0.55, 0.48, 0.36), Color(0.2, 0.2, 0.2),
		Color(0.3, 0.28, 0.2), Color(0.12, 0.12, 0.13), Color(0.24, 0.3, 0.42)],
	"dessous": [Color(0.85, 0.85, 0.82), Color(0.6, 0.7, 0.8), Color(0.8, 0.75, 0.6), Color(0.3, 0.3, 0.32)],
	"cheveux": [Color(0.05, 0.045, 0.04), Color(0.12, 0.09, 0.06), Color(0.22, 0.14, 0.08), Color(0.45, 0.33, 0.18),
		Color(0.5, 0.5, 0.48), Color(0.3, 0.12, 0.06)],
	"peau": [Color(0.78, 0.6, 0.5), Color(0.66, 0.5, 0.4), Color(0.62, 0.47, 0.38), Color(0.5, 0.36, 0.27),
		Color(0.36, 0.25, 0.18), Color(0.27, 0.18, 0.13)],
	"chaussure": [Color(0.085, 0.07, 0.058), Color(0.2, 0.12, 0.07), Color(0.85, 0.85, 0.82), Color(0.1, 0.1, 0.1)],
}
const TEINT_MORT := Color(0.45, 0.48, 0.41)

var tenue := ""      # la tenue du modèle, ou "" si le corps est dessiné par le code
static var _modeles: Dictionary = {}   # tenue -> {v, n, c, b, w, i, r} (gabarit de référence), ou {} si absent


## La tenue d'un personnage : la graine 0 (référence de la vitrine) garde la première.
static func tenue_de(type: String, graine: int) -> String:
	var liste: Array = TENUES_ZOMBIE if type == "zombie" else TENUES_SURVIVANT
	return liste[absi(graine) % liste.size()]


## Les poses de repos d'un gabarit (voir _poses_de_repos).
static func poses(mes: Dictionary) -> Array[Transform3D]:
	var r: Array[Transform3D] = []
	r.resize(NOMS.size())
	var by: float = mes["bassin_y"]
	var y := by
	r[BASSIN] = Transform3D(Basis.IDENTITY, Vector3(0, y, 0))
	y += mes["ventre"]
	r[VENTRE] = Transform3D(Basis.IDENTITY, Vector3(0, y, 0))
	y += mes["poitrine"]
	r[POITRINE] = Transform3D(Basis.IDENTITY, Vector3(0, y, 0))
	var py := y
	y += mes["cou"]
	r[COU] = Transform3D(Basis.IDENTITY, Vector3(0, y, 0))
	y += mes["tete"]
	r[TETE] = Transform3D(Basis.IDENTITY, Vector3(0, y, 0))
	for k in 2:
		var cote := -1.0 if k == 0 else 1.0
		var ep: Vector3 = mes["epaule"]
		var epaule := Vector3(cote * ep.x, py + ep.y, 0)
		var d := dir_bras(cote)
		var bb := base(d, Vector3.BACK)
		r[BRAS_G + k] = Transform3D(bb, epaule)
		r[AVANT_G + k] = Transform3D(bb, epaule + d * mes["bras"])
		r[MAIN_G + k] = Transform3D(bb, epaule + d * (mes["bras"] + mes["avant"]))
		var hanche := Vector3(cote * mes["hanche_x"], by - mes["hanche_bas"], 0)
		var bj := base(Vector3.DOWN, Vector3.FORWARD)
		r[CUISSE_G + k] = Transform3D(bj, hanche)
		r[TIBIA_G + k] = Transform3D(bj, hanche + Vector3.DOWN * mes["cuisse"])
		r[PIED_G + k] = Transform3D(Basis.IDENTITY, Vector3(hanche.x, mes["cheville"], 0))
	r[BATTE] = Transform3D(Basis.IDENTITY, Vector3(0.5, 0.6, -0.5))
	return r


## Le modèle de référence d'une tenue, lu une fois : sommets, normales, couleurs, os (dans l'ordre
## de NOMS), poids, triangles et région de chaque sommet. {} si le fichier manque (ou --sans-modeles).
static func modele(nom: String, prefixe := "perso_", noms: Array = NOMS) -> Dictionary:
	if _modeles.has(prefixe + nom):
		return _modeles[prefixe + nom]
	var out := {}
	var chemin := "res://modeles/%s%s.glb" % [prefixe, nom]
	var arbre := Engine.get_main_loop() as SceneTree
	var sans: bool = arbre != null and arbre.root.has_node("Net") and arbre.root.get_node("Net").options.has("sans-modeles")
	if not sans and FileAccess.file_exists(chemin):
		out = _lire(chemin, noms)
	_modeles[prefixe + nom] = out
	return out


static func _lire(chemin: String, noms: Array = NOMS) -> Dictionary:
	var doc := GLTFDocument.new()
	var etat := GLTFState.new()
	if doc.append_from_file(chemin, etat) != OK:
		push_warning("Personnage illisible : %s" % chemin)
		return {}
	var scene := doc.generate_scene(etat)
	if scene == null:
		return {}
	var mi: MeshInstance3D = null
	var pile: Array[Node] = [scene]
	while not pile.is_empty():
		var n: Node = pile.pop_back()
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			mi = n
		pile.append_array(n.get_children())
	var out := {}
	if mi != null:
		# Les os du fichier, rangés dans l'ordre de « noms » (aucun pour une pièce rigide), et leur
		# place au repos (les pivots d'un animal).
		var sq := mi.get_node_or_null(mi.skeleton) as Skeleton3D
		var vers := PackedInt32Array()
		var pivots := {}
		for i in (mi.skin.get_bind_count() if mi.skin != null else 0):
			var nom := mi.skin.get_bind_name(i)
			if nom == "" and sq != null:
				nom = sq.get_bone_name(mi.skin.get_bind_bone(i))
			vers.append(maxi(0, noms.find(nom)))
			pivots[nom] = mi.skin.get_bind_pose(i).affine_inverse().origin
		var v := PackedVector3Array()
		var nn := PackedVector3Array()
		var c := PackedColorArray()
		var b := PackedInt32Array()
		var w := PackedFloat32Array()
		var ix := PackedInt32Array()
		var r := PackedStringArray()
		for s in mi.mesh.get_surface_count():
			var a: Array = mi.mesh.surface_get_arrays(s)
			var mat := mi.mesh.surface_get_material(s)
			var region: String = mat.resource_name if mat != null else "detail"
			var debut := v.size()
			var sv: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var sb: PackedInt32Array = a[Mesh.ARRAY_BONES] if a[Mesh.ARRAY_BONES] != null else PackedInt32Array()
			var sw: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS] if a[Mesh.ARRAY_WEIGHTS] != null else PackedFloat32Array()
			var par := sb.size() / maxi(1, sv.size())
			v.append_array(sv)
			nn.append_array(a[Mesh.ARRAY_NORMAL])
			for col: Color in (a[Mesh.ARRAY_COLOR] as PackedColorArray):
				c.append(col.linear_to_srgb())     # glTF range les couleurs en linéaire
			for k in sv.size():
				for j in 4:
					var ok := j < par
					b.append(vers[sb[k * par + j]] if ok else 0)
					w.append(sw[k * par + j] if ok else (1.0 if j == 0 and par == 0 else 0.0))
				r.append(region)
			for i: int in (a[Mesh.ARRAY_INDEX] as PackedInt32Array):
				ix.append(debut + i)
		out = {"v": v, "n": nn, "c": c, "b": b, "w": w, "i": ix, "r": r, "pivots": pivots}
	scene.free()
	return out


## Une pièce rigide faite avec Blender (un animal : modeles/anim_<nom>.glb), avec la matière
## vivante. « teintes » : région -> facteur de couleur (la robe). null si le fichier manque.
static func maillage_rigide(nom: String, teintes: Dictionary, noms: Array = []) -> ArrayMesh:
	var mod := modele(nom, "anim_", noms if not noms.is_empty() else NOMS)
	if mod.is_empty():
		return null
	var mv: PackedVector3Array = mod["v"]
	var mn: PackedVector3Array = mod["n"]
	var mc: PackedColorArray = mod["c"]
	var mr: PackedStringArray = mod["r"]
	var c := PackedColorArray()
	var r := PackedFloat32Array()
	var rn := PackedFloat32Array()
	for k in mv.size():
		var col := mc[k]
		if teintes.has(mr[k]):
			var ombre := col.a
			col = col * (teintes[mr[k]] as Color)
			col.a = ombre
		c.append(col)
		r.append_array([mv[k].x, mv[k].y, mv[k].z, float(Matieres.REGIONS.get(mr[k], 9))])
		rn.append_array([mn[k].x, mn[k].y, mn[k].z, 0.0])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = mv
	arrays[Mesh.ARRAY_NORMAL] = mn
	arrays[Mesh.ARRAY_COLOR] = c
	arrays[Mesh.ARRAY_INDEX] = mod["i"]
	if not noms.is_empty():
		arrays[Mesh.ARRAY_BONES] = mod["b"]
		arrays[Mesh.ARRAY_WEIGHTS] = mod["w"]
	arrays[Mesh.ARRAY_CUSTOM0] = r
	arrays[Mesh.ARRAY_CUSTOM1] = rn
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
		(Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
	mesh.surface_set_material(0, Matieres.get_mat("vivant"))
	return mesh


## Un animal souple (modeles/anim_<espèce>.glb) : maillage lié aux os « noms » (des pivots sans
## parent), matière vivante, couleurs teintes par région. {} si le fichier manque.
## Rend {"mesh": ArrayMesh, "pivots": Array[Vector3] dans l'ordre de « noms »}.
static func maillage_anime(nom: String, noms: Array, teintes: Dictionary) -> Dictionary:
	var mod := modele(nom, "anim_", noms)
	if mod.is_empty() or (mod["pivots"] as Dictionary).size() != noms.size():
		return {}
	var mesh := maillage_rigide(nom, teintes, noms)
	var pv: Array[Vector3] = []
	for n: String in noms:
		pv.append(mod["pivots"][n])
	return {"mesh": mesh, "pivots": pv}


## Une bête morte couchée sur le flanc (dépouille posée au sol) : le modèle « anim_<nom> », sans
## os, centré, posé sur y = 0 puis descendu de « bas » (le repère des objets). null s'il manque.
static func couche(nom: String, teintes: Dictionary, bas: float) -> ArrayMesh:
	var mesh := maillage_rigide(nom, teintes)
	if mesh == null:
		return null
	var arrays := mesh.surface_get_arrays(0)
	var tourne := Basis(Vector3.BACK, PI / 2.0)
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var mn := Vector3(INF, INF, INF)
	var mx := -mn
	for i in v.size():
		v[i] = tourne * v[i]
		n[i] = tourne * n[i]
		mn = mn.min(v[i])
		mx = mx.max(v[i])
	var decale := Vector3(-(mn.x + mx.x) / 2.0, -mn.y - bas, -(mn.z + mx.z) / 2.0)
	for i in v.size():
		v[i] += decale
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
		(Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
	out.surface_set_material(0, mesh.surface_get_material(0))
	return out


## Remplit le chantier avec le corps de la tenue, porté à ce gabarit et à ces couleurs.
func _depuis_modele(nom: String, graine: int) -> bool:
	var mod := modele(nom)
	if mod.is_empty():
		return false
	var ref := mesures(_type, 0)
	var r0 := poses(ref)
	var etire := Basis.from_scale(Vector3(float(m["c"]) / float(ref["c"]), float(m["s"]) / float(ref["s"]), float(m["c"]) / float(ref["c"])))
	var passe: Array[Transform3D] = []
	for k in NOMS.size():
		passe.append(repos[k] * Transform3D(etire, Vector3.ZERO) * r0[k].affine_inverse())
	var teintes := _teintes(mod, graine)
	var moyennes := _moyennes(mod)
	var mv: PackedVector3Array = mod["v"]
	var mn: PackedVector3Array = mod["n"]
	var mc: PackedColorArray = mod["c"]
	var mb: PackedInt32Array = mod["b"]
	var mw: PackedFloat32Array = mod["w"]
	var mr: PackedStringArray = mod["r"]
	var debut := _v.size()
	for k in mv.size():
		var p := Vector3.ZERO
		var n := Vector3.ZERO
		for j in 4:
			var poids := mw[k * 4 + j]
			if poids <= 0.0:
				continue
			var t := passe[mb[k * 4 + j]]
			p += (t * mv[k]) * poids
			n += (t.basis * mn[k]) * poids
		_v.append(p)
		_n.append(n)
		var col := mc[k]
		if teintes.has(mr[k]):
			# La teinte ne prend que sur la couleur de la région (pas sur un liseré, une
			# fermeture ou une tache d'une autre couleur) ; l'alpha porte l'ombre des plis.
			var ombre := col.a
			var moy: Color = moyennes[mr[k]]
			var proche := clampf(1.0 - Vector3(col.r - moy.r, col.g - moy.g, col.b - moy.b).length() / 0.25, 0.0, 1.0)
			var f: Color = Color(1, 1, 1).lerp(teintes[mr[k]], proche)
			col = Color(minf(col.r * f.r, 1.0), minf(col.g * f.g, 1.0), minf(col.b * f.b, 1.0), ombre)
		_c.append(col)
		_r.append_array([p.x, p.y, p.z, float(_code_region(nom, mr[k]))])
		_rn.append_array([n.x, n.y, n.z, 0.0])
		for j in 4:
			_b.append(mb[k * 4 + j])
			_w.append(mw[k * 4 + j])
	for i: int in (mod["i"] as PackedInt32Array):
		_i.append(debut + i)
	return true


## La matière d'une région, selon la tenue : la peau des morts, le pull en tricot, la parka en nylon.
func _code_region(nom: String, region: String) -> int:
	if region == "peau" and _type == "zombie":
		region = "peau_morte"
	return int(Matieres.REGIONS.get(region, Matieres.REGIONS["haut"]))


## La couleur principale de chaque région du modèle.
static func _moyennes(mod: Dictionary) -> Dictionary:
	if mod.has("moyennes"):
		return mod["moyennes"]
	# La médiane de chaque canal : la couleur du tissu, pas tirée par une fermeture ou une tache.
	var canaux := {}
	var mc: PackedColorArray = mod["c"]
	var mr: PackedStringArray = mod["r"]
	for k in mc.size():
		if not canaux.has(mr[k]):
			canaux[mr[k]] = [[], [], []]
		var c: Array = canaux[mr[k]]
		(c[0] as Array).append(mc[k].r)
		(c[1] as Array).append(mc[k].g)
		(c[2] as Array).append(mc[k].b)
	var out := {}
	for reg: String in canaux:
		var med := []
		for i in 3:
			var a: Array = canaux[reg][i]
			a.sort()
			med.append(a[a.size() / 2])
		out[reg] = Color(med[0], med[1], med[2])
	mod["moyennes"] = out
	return out


## Le facteur de couleur de chaque région : la couleur tirée pour ce personnage, divisée par la
## couleur moyenne de la région dans le modèle (les nuances du modèle restent). Graine 0 : aucun.
func _teintes(mod: Dictionary, graine: int) -> Dictionary:
	var out := {}
	if graine == 0:
		return out
	var de := RandomNumberGenerator.new()
	de.seed = hash(["couleurs", _type, graine])
	var moyennes := _moyennes(mod)
	for reg: String in PALETTES:
		if not moyennes.has(reg):
			continue
		var moy: Color = moyennes[reg]
		var liste: Array = PALETTES[reg]
		var voulu: Color = liste[de.randi() % liste.size()]
		if _type == "zombie" and reg == "peau":
			voulu = voulu.lerp(TEINT_MORT, 0.65)
		elif _type == "zombie":
			voulu = voulu.lerp(Color(0.3, 0.3, 0.28), 0.35)     # passé, sali
		out[reg] = Color(voulu.r / maxf(moy.r, 0.02), voulu.g / maxf(moy.g, 0.02), voulu.b / maxf(moy.b, 0.02))
	return out


# --- Squelette ---

func _poses_de_repos() -> void:
	repos = poses(m)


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
