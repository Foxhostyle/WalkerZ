extends Node3D
## Ville factice pour l'essai technique (docs/essai-ville.md). Déterministe, fabriquée par le code.
## Principes mesurés ici, qui préfigurent le grand monde :
##  - quelques modèles de bâtiments, répétés par instances (MultiMesh), un lot par pâté ;
##  - deux niveaux de détail : le modèle complet de près, un volume simple au loin ;
##  - herbe et arbres par pâté, masqués au-delà d'une portée.

const Geo := preload("res://scripts/vitrine/geo.gd")
const Matieres := preload("res://scripts/vitrine/matieres.gd")
const Vegetation := preload("res://scripts/vitrine/vegetation.gd")
const MaisonJeu := preload("res://scripts/decor_maison.gd")

const PATES := 7            # pâtés par côté
const PATE := 80.0          # côté d'un pâté
const RUE := 10.0           # largeur d'une rue
const PAS := PATE + RUE
const PORTEE_DETAIL := 110.0
const MARGE := 12.0

var nb_batiments := 0
var nb_pavillons := 0
var nb_immeubles := 0

var _veg := Vegetation.new()
var _modeles_maison: Array = []     # [[maillages détaillés], maillage simple]
var _modeles_immeuble: Array = []


static func cote() -> float:
	return PATES * PAS + RUE


## Coordonnée de l'axe de la rue n (0 à PATES), sur x ou sur z.
static func axe_rue(n: int) -> float:
	return -cote() * 0.5 + RUE * 0.5 + float(n) * PAS


static func centre_pate(i: int) -> float:
	return axe_rue(i) + PAS * 0.5


static func _centre_ville(i: int, j: int) -> bool:
	return absi(i - PATES / 2) <= 1 and absi(j - PATES / 2) <= 1


func _ready() -> void:
	name = "Ville"
	Matieres.regler("sol_y", 0.0)
	_sol()
	_fabriquer_modeles()
	var r := RandomNumberGenerator.new()
	r.seed = 2024
	for j in PATES:
		for i in PATES:
			_pate(i, j, r)
	nb_batiments = nb_pavillons + nb_immeubles


# --- Sol : une chaussée continue, et une dalle de terre et d'herbe par pâté ---

func _sol() -> void:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	var demi := cote() * 0.5 + 300.0
	_quad(v, n, c, idx, Vector2(-demi, -demi), Vector2(demi, demi), 0.0, Color(0, 0, 0, 1))
	var d := cote() * 0.5
	_quad(v, n, c, idx, Vector2(-d, -d), Vector2(d, d), 0.02, Color(1, 0, 0.3, 1))
	for j in PATES:
		for i in PATES:
			var cx := centre_pate(i)
			var cz := centre_pate(j)
			var h := PATE * 0.5
			# Trottoir de terre battue, puis l'intérieur du pâté.
			_quad(v, n, c, idx, Vector2(cx - h, cz - h), Vector2(cx + h, cz + h), 0.05, Color(0, 0.8, 0.2, 1))
			var hi := h - 2.0
			var teinte := Color(0, 0.75, 0.1, 1) if _centre_ville(i, j) else Color(0, 0, 0, 1)
			_quad(v, n, c, idx, Vector2(cx - hi, cz - hi), Vector2(cx + hi, cz + hi), 0.07, teinte)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_COLOR] = c
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, Matieres.get_mat("sol_jeu"))
	var mi := MeshInstance3D.new()
	mi.name = "Sol"
	mi.mesh = mesh
	add_child(mi)


func _quad(v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray, idx: PackedInt32Array, a: Vector2, b: Vector2, y: float, col: Color) -> void:
	var base := v.size()
	v.append(Vector3(a.x, y, a.y)); v.append(Vector3(b.x, y, a.y)); v.append(Vector3(b.x, y, b.y)); v.append(Vector3(a.x, y, b.y))
	for k in 4:
		n.append(Vector3.UP)
		c.append(col)
	idx.append_array([base, base + 1, base + 2, base, base + 2, base + 3])


# --- Modèles de bâtiments ---

func _fabriquer_modeles() -> void:
	var atelier := Node3D.new()
	for k in 5:
		var g := Geo.new(50 + k)
		var m := MaisonJeu.new()
		# Centre juste au nord de l'axe : la façade du modèle regarde vers +z.
		m.construire(g, Vector3(0, 0, -0.0001), k)
		_modeles_maison.append([_maillages(g.poser(atelier, "m%d" % k)), _volume_simple(8.4, 3.0, 8.4, 36.0, Color(0.9, 0.86, 0.78))])
	for k in 4:
		var etages := 3 + k
		var g := Geo.new(80 + k)
		var larg := 16.0 + 2.0 * float(k % 2)
		_immeuble(g, larg, 12.0, etages, k)
		_modeles_immeuble.append([_maillages(g.poser(atelier, "i%d" % k)), _volume_simple(larg, 3.0 * float(etages) + 0.6, 12.0, 0.0, Color(0.8, 0.8, 0.8))])
	atelier.free()


func _maillages(groupe: Node3D) -> Array:
	var out := []
	for enfant in groupe.get_children():
		out.append((enfant as MeshInstance3D).mesh)
	return out


## Volume grossier vu de loin : des murs, et un toit à deux pans si "pente" n'est pas nulle.
func _volume_simple(l: float, h: float, p: float, pente: float, teinte: Color) -> ArrayMesh:
	var g := Geo.new(1)
	g.boite(Vector3(l, h, p), Transform3D(Basis.IDENTITY, Vector3(0, h * 0.5, 0)), "crepi", teinte, 0.0)
	if pente > 0.0:
		var hf := (p * 0.5) * tan(deg_to_rad(pente))
		var profil := PackedVector2Array([Vector2(-p * 0.5 - 0.5, 0), Vector2(p * 0.5 + 0.5, 0), Vector2(0, hf + 0.3)])
		g.extrusion(profil, l + 1.0, Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(0, h, 0)), "crepi", Color(0.45, 0.4, 0.36))
	return g.maillage("crepi")


## Immeuble simple : façades enduites, rangées de fenêtres, toit plat, porte. Façade vers +z.
func _immeuble(g: Geo, l: float, p: float, etages: int, graine: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 300 + graine
	var he := 3.0
	var h := he * float(etages)
	var k := r.randf_range(0.8, 1.1)
	var teinte := Color(k, k * r.randf_range(0.92, 1.0), k * r.randf_range(0.82, 0.98))
	g.boite(Vector3(l, h, p), Transform3D(Basis.IDENTITY, Vector3(0, h * 0.5, 0)), "crepi", teinte, 0.03)
	g.boite(Vector3(l + 0.1, 0.9, p + 0.1), Transform3D(Basis.IDENTITY, Vector3(0, 0.45, 0)), "pierre", Color.WHITE, 0.03)
	g.boite(Vector3(l + 0.5, 0.35, p + 0.5), Transform3D(Basis.IDENTITY, Vector3(0, h + 0.17, 0)), "beton", Color(0.8, 0.8, 0.8), 0.03)
	g.boite(Vector3(1.6, 1.2, 1.6), Transform3D(Basis.IDENTITY, Vector3(l * 0.25, h + 0.9, 0)), "beton", Color(0.7, 0.7, 0.7), 0.03)
	var blanc := Color(0.6, 0.58, 0.54)
	# Quatre façades : (repère, longueur).
	var faces := [
		[Transform3D(Basis.IDENTITY, Vector3(0, 0, p * 0.5)), l],
		[Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -p * 0.5)), l],
		[Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(l * 0.5, 0, 0)), p],
		[Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(-l * 0.5, 0, 0)), p],
	]
	for f in faces.size():
		var w: Transform3D = faces[f][0]
		var lon: float = faces[f][1]
		var baies := int(lon / 3.0)
		for e in etages:
			for b in baies:
				var x := -lon * 0.5 + lon * (float(b) + 0.5) / float(baies)
				var y := he * float(e) + 1.7
				if f == 0 and e == 0 and b == baies / 2:
					# Porte d'entrée.
					g.boite(Vector3(1.5, 2.3, 0.08), w * Transform3D(Basis.IDENTITY, Vector3(x, 1.15, 0.02)), "bois_volet", Color(0.7, 0.75, 0.8), 0.01)
					g.boite(Vector3(2.4, 0.12, 1.0), w * Transform3D(Basis.IDENTITY, Vector3(x, 2.5, 0.5)), "beton", Color(0.8, 0.8, 0.8), 0.02)
					continue
				g.boite(Vector3(1.3, 1.5, 0.05), w * Transform3D(Basis.IDENTITY, Vector3(x, y, 0.0)), "verre_sale", Color(0.5, 0.55, 0.6) * r.randf_range(0.6, 1.1), 0.0)
				g.boite(Vector3(1.42, 0.07, 0.1), w * Transform3D(Basis.IDENTITY, Vector3(x, y + 0.78, 0.02)), "peint", blanc, 0.005)
				g.boite(Vector3(1.5, 0.07, 0.18), w * Transform3D(Basis.IDENTITY, Vector3(x, y - 0.78, 0.05)), "beton", Color.WHITE, 0.01)
				g.boite(Vector3(0.05, 1.5, 0.08), w * Transform3D(Basis.IDENTITY, Vector3(x, y, 0.02)), "peint", blanc, 0.004)
				if r.randf() < 0.25:
					g.boite(Vector3(1.6, 0.9, 0.5), w * Transform3D(Basis.IDENTITY, Vector3(x, y - 1.2, 0.3)), "fer", Color.WHITE, 0.01)


# --- Un pâté ---

func _pate(i: int, j: int, r: RandomNumberGenerator) -> void:
	var centre := Vector3(centre_pate(i), 0, centre_pate(j))
	var noeud := Node3D.new()
	noeud.name = "Pate_%d_%d" % [i, j]
	noeud.position = centre
	add_child(noeud)
	var ville := _centre_ville(i, j)
	var modeles: Array = _modeles_immeuble if ville else _modeles_maison
	var par_modele: Array = []
	for k in modeles.size():
		par_modele.append([])
	var h := PATE * 0.5
	var recul := 9.0 if ville else 8.0
	var pas := 21.0 if ville else 13.0
	var nb := int((PATE - 2.0 * recul - 6.0) / pas) + 1
	# Quatre côtés : chaque bâtiment tourne sa façade vers sa rue.
	for cote_i in 4:
		var rot := Basis(Vector3.UP, [0.0, PI / 2.0, PI, -PI / 2.0][cote_i])
		for b in nb:
			var t := (float(b) - float(nb - 1) * 0.5) * pas
			var local := rot * Vector3(t, 0, h - recul + r.randf_range(-0.6, 0.6))
			var cap := Basis(Vector3.UP, r.randf_range(-0.03, 0.03))
			par_modele[r.randi() % modeles.size()].append(Transform3D(rot * cap, local))
			if ville:
				nb_immeubles += 1
			else:
				nb_pavillons += 1
	for k in modeles.size():
		var xfs: Array = par_modele[k]
		if xfs.is_empty():
			continue
		for mesh: Mesh in modeles[k][0]:
			var mmi := _lot(mesh, xfs, true)
			mmi.visibility_range_end = PORTEE_DETAIL
			mmi.visibility_range_end_margin = MARGE
			noeud.add_child(mmi)
		var loin := _lot(modeles[k][1], xfs, false)
		loin.visibility_range_begin = PORTEE_DETAIL
		loin.visibility_range_begin_margin = MARGE
		noeud.add_child(loin)
	_verdure(noeud, centre, ville, r)


func _lot(mesh: Mesh, xfs: Array, ombres: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for k in xfs.size():
		mm.set_instance_transform(k, xfs[k])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if ombres else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mmi


var _touffe: Mesh
var _arbres: Array[ArrayMesh] = []


func _verdure(noeud: Node3D, centre: Vector3, ville: bool, r: RandomNumberGenerator) -> void:
	if _touffe == null:
		_touffe = _veg._touffe(8, 0.013, 0.2)
		for k in 3:
			var g := Geo.new(40 + k)
			_veg._arbre(g, 70 + k, 1.0, "chene", 3)
			_arbres.append(g.maillage("ecorce"))
	var h := PATE * 0.5 - 2.5
	# Arbres : dans les jardins, ou en alignement en ville.
	var listes: Array = [[], [], []]
	for a in (3 if ville else 6):
		var p := Vector3(r.randf_range(-h * 0.45, h * 0.45), -0.1, r.randf_range(-h * 0.45, h * 0.45))
		var s := r.randf_range(8.0, 13.0)
		listes[r.randi() % 3].append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(s, s, s)), p))
	for k in 3:
		if not (listes[k] as Array).is_empty():
			var mmi := _lot(_arbres[k], listes[k], true)
			mmi.visibility_range_end = 260.0
			noeud.add_child(mmi)
	if ville:
		return
	# Herbe des jardins, masquée de loin.
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _touffe
	var xfs: Array = []
	var cols: Array = []
	var paille := Color(0.33, 0.28, 0.14)
	var olive := Color(0.15, 0.17, 0.07)
	for t in 2600:
		var x := r.randf_range(-h, h)
		var z := r.randf_range(-h, h)
		# Pas d'herbe sous les maisons (bande des façades), sauf entre deux maisons.
		var bord := maxf(absf(x), absf(z))
		if bord > h - 10.5 and bord < h - 1.5 and r.randf() < 0.7:
			continue
		var haut := r.randf_range(0.2, 0.6)
		var large := r.randf_range(2.0, 3.6)
		xfs.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(large, haut, large)), Vector3(x, 0.06, z)))
		cols.append(paille.lerp(olive, r.randf()) * r.randf_range(0.75, 1.2))
	mm.instance_count = xfs.size()
	for k in xfs.size():
		mm.set_instance_transform(k, xfs[k])
		mm.set_instance_color(k, cols[k])
	var herbe := MultiMeshInstance3D.new()
	herbe.multimesh = mm
	herbe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	herbe.visibility_range_end = 70.0
	herbe.visibility_range_end_margin = 6.0
	noeud.add_child(herbe)
