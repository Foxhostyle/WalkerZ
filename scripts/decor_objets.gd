extends RefCounted
## La forme de chaque objet du jeu : quelques pièces simples assemblées pour qu'on reconnaisse
## l'objet de loin (une bouteille a un goulot, un marteau un manche et une tête…).
##
## Économie : un seul maillage par genre d'objet, fabriqué la première fois qu'on en a besoin et
## partagé ensuite par tous les exemplaires ; cinq matières en tout, communes à tous les objets
## (la couleur est portée par les sommets).
##
## Repère : l'objet tient dans sa boîte (Items.TYPES[…]["taille"]), centrée sur l'origine, posé
## sur le fond de la boîte. Les objets longs ("allonge") sont debout, la poignée en bas : c'est
## le monde qui les couche. Les formes ci-dessous sont décrites à partir du sol (y = 0 en bas).

const Geo := preload("res://scripts/vitrine/geo.gd")

static var _formes: Dictionary = {}     # "type" ou "type:main" -> ArrayMesh
static var _matieres: Dictionary = {}   # nom -> StandardMaterial3D


## Les cinq matières des objets : "mat", "lisse", "metal", "verre", "lueur".
static func matiere(nom: String) -> StandardMaterial3D:
	if _matieres.has(nom):
		return _matieres[nom]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.88
	match nom:
		"lisse":
			m.roughness = 0.35
		"metal":
			m.roughness = 0.38
			m.metallic = 0.7
		"verre":
			m.roughness = 0.08
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color = Color(1.0, 1.0, 1.0, 0.5)
		"lueur":
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_matieres[nom] = m
	return m


## Le modèle d'un objet posé ou porté. "en_main" : tourné pour être tenu (les armes à feu sont
## couchées sur le flanc quand on les pose, droites quand on les tient).
static func creer(type: String, info: Dictionary, en_main := false) -> MeshInstance3D:
	var visual := MeshInstance3D.new()
	if type == "feu":
		# La flamme reste une forme à part : le monde lui donne sa matière qui éclaire.
		var flamme := CylinderMesh.new()
		flamme.top_radius = 0.0
		flamme.bottom_radius = 0.11
		flamme.height = 0.3
		flamme.radial_segments = 6
		flamme.rings = 1
		visual.mesh = flamme
		var foyer := MeshInstance3D.new()
		foyer.mesh = forme(type, info, false)
		visual.add_child(foyer)
		return visual
	if type == "groupe":
		# Le groupe électrogène a déjà son dessin, d'après son état (scripts/autonomie_view.gd).
		visual.free()
		return (load("res://scripts/autonomie_view.gd") as Script).build({"type": type})
	visual.mesh = forme(type, info, en_main)
	return visual


static func forme(type: String, info: Dictionary, en_main := false) -> ArrayMesh:
	var cle := type + ":main" if en_main and info.has("feu") else type
	if _formes.has(cle):
		return _formes[cle]
	var taille: Vector3 = info["taille"]
	# Une bête tuée : son modèle (modeles/anim_<espèce>.glb), couché sur le flanc.
	if DEPOUILLES.has(type) and modele_de(type) == null:
		var c: Color = DEPOUILLES[type]
		var bete: ArrayMesh = (load("res://scripts/vitrine/perso_maillage.gd") as Script).couche(type,
			{"poil": c / 0.5, "poil_long": c.lerp(Color(0.9, 0.88, 0.84), 0.7) / 0.62}, taille.y / 2.0)
		if bete != null:
			_formes[cle] = bete
			return bete
	var f := Forme.new()
	var modele := modele_de(type)
	if modele == null:
		_dessiner(f, type, info)
	var debout: bool = info.has("allonge")
	var xf := Transform3D(Basis.IDENTITY, Vector3(0.0, -(taille.z if debout else taille.y) / 2.0, 0.0))
	if info.has("feu") and en_main and not debout:
		# Tenu : le dessin tel quel, la crosse à la hauteur de la main (la boîte, elle, est couchée).
		xf = Transform3D(Basis.IDENTITY, Vector3(0.0, -0.07, 0.0))
	elif info.has("feu") and not en_main:
		# Une arme posée repose sur le flanc, au fond de sa boîte (couchée elle aussi).
		if debout:
			# Le monde couche ce qui est long : l'épaisseur du dessin va sur z, le profil sur x.
			xf = Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(0.0175, -taille.z / 2.0, taille.y / 2.0 - 0.02))
		else:
			# Le canon (y du dessin) le long de z, la crosse (z du dessin) le long de x, à plat.
			xf = Transform3D(Basis(Vector3.UP, Vector3.BACK, Vector3.RIGHT), Vector3(0.053, -taille.y / 2.0 + 0.016, -taille.z / 2.0))
	if modele != null:
		_formes[cle] = _deplace(modele, xf)
		return _formes[cle]
	var fait := f.maillage(xf)
	var mesh: ArrayMesh = fait[0]
	for i in (fait[1] as Array).size():
		mesh.surface_set_material(i, matiere(fait[1][i]))
	_formes[cle] = mesh
	return mesh


# --- Modèles faits avec Blender (modeles/*.glb, leurs sources dans modeles/sources/) ---
# Un modèle remplace le dessin de son objet : même repère (debout, posé sur y = 0), mêmes
# dimensions, les mêmes cinq matières (le nom de la matière dans Blender) et la couleur dans les
# sommets. Il est lu au lancement, sans passer par l'importation de l'éditeur (le dossier porte
# un .gdignore). Sans fichier, ou avec l'option --sans-modeles, c'est le dessin qui sert.

## Les bêtes tuées et la teinte de leur pelage (le reste du modèle garde ses couleurs).
const DEPOUILLES := {"lapin": Color(0.46, 0.38, 0.29), "rat": Color(0.33, 0.3, 0.27), "corbeau": Color(0.07, 0.07, 0.08), "chevreuil": Color(0.5, 0.33, 0.19)}

const MODELES := "res://modeles/"
static var _modeles: Dictionary = {}   # type -> ArrayMesh dans le repère du dessin, ou null


static func modele_de(type: String) -> ArrayMesh:
	if _modeles.has(type):
		return _modeles[type]
	var mesh: ArrayMesh = null
	var chemin := MODELES + type + ".glb"
	var sans: bool = Engine.get_main_loop() != null and (Engine.get_main_loop() as SceneTree).root.has_node("Net") \
		and (Engine.get_main_loop() as SceneTree).root.get_node("Net").options.has("sans-modeles")
	if not sans and FileAccess.file_exists(chemin):
		mesh = _lire_modele(chemin)
	_modeles[type] = mesh
	return mesh


static func _lire_modele(chemin: String) -> ArrayMesh:
	var doc := GLTFDocument.new()
	var etat := GLTFState.new()
	if doc.append_from_file(chemin, etat) != OK:
		push_warning("Modèle illisible : %s" % chemin)
		return null
	var scene := doc.generate_scene(etat)
	if scene == null:
		return null
	# Les pièces, regroupées par matière : une surface par matière, comme les dessins.
	var outils: Dictionary = {}
	var pile: Array = [[scene, Transform3D.IDENTITY]]
	while not pile.is_empty():
		var paire: Array = pile.pop_back()
		var n: Node = paire[0]
		var xf: Transform3D = paire[1]
		if n is Node3D and n != scene:
			xf = xf * (n as Node3D).transform
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			var m: Mesh = (n as MeshInstance3D).mesh
			for s in m.get_surface_count():
				var mat := m.surface_get_material(s)
				var nom: String = mat.resource_name if mat != null else "mat"
				if not nom in ["mat", "lisse", "metal", "verre", "lueur"]:
					nom = "mat"
				if not outils.has(nom):
					outils[nom] = SurfaceTool.new()
				(outils[nom] as SurfaceTool).append_from(m, s, xf)
		for c in n.get_children():
			pile.append([c, xf])
	scene.free()
	var out := ArrayMesh.new()
	for nom: String in outils:
		var arrays: Array = (outils[nom] as SurfaceTool).commit_to_arrays()
		# glTF range les couleurs des sommets en linéaire ; les matières des objets les lisent en sRGB.
		var couleurs: PackedColorArray = arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR] != null else PackedColorArray()
		for i in couleurs.size():
			couleurs[i] = couleurs[i].linear_to_srgb()
		if not couleurs.is_empty():
			arrays[Mesh.ARRAY_COLOR] = couleurs
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.surface_set_material(out.get_surface_count() - 1, matiere(nom))
	return out


## Le modèle porté à sa place dans la boîte de l'objet (même transformation que le dessin).
static func _deplace(modele: ArrayMesh, xf: Transform3D) -> ArrayMesh:
	var out := ArrayMesh.new()
	for s in modele.get_surface_count():
		var st := SurfaceTool.new()
		st.append_from(modele, s, xf)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays())
		out.surface_set_material(s, modele.surface_get_material(s))
	return out


## Nombre de triangles d'un genre d'objet (pour surveiller le coût).
static func triangles(type: String, info: Dictionary) -> int:
	var mesh := forme(type, info)
	var n := 0
	for s in mesh.get_surface_count():
		n += (mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	return n


# --- Pièces du décor qui servent au jeu : battant de porte, planches, éclats de verre ---

const PLANCHE := Color(0.6, 0.47, 0.3)


static func _piece(cle: String, f: Forme) -> ArrayMesh:
	var fait := f.maillage(Transform3D.IDENTITY)
	var mesh: ArrayMesh = fait[0]
	for i in (fait[1] as Array).size():
		mesh.surface_set_material(i, matiere(fait[1][i]))
	_formes[cle] = mesh
	return mesh


## Vrai si ce maillage a déjà été fabriqué (voir maillage_de).
static func connu(cle: String) -> bool:
	return _formes.has(cle)


## Le maillage d'un chantier fini, aux matières des objets. Avec une "cle", il est gardé et
## rendu tel quel la fois suivante (le chantier peut alors être nul).
static func maillage_de(f: Forme, cle := "") -> ArrayMesh:
	if cle != "" and _formes.has(cle):
		return _formes[cle]
	var fait := f.maillage(Transform3D.IDENTITY)
	var mesh: ArrayMesh = fait[0]
	for i in (fait[1] as Array).size():
		mesh.surface_set_material(i, matiere(fait[1][i]))
	if cle != "":
		_formes[cle] = mesh
	return mesh


## Le battant d'une porte, centré : un cadre, deux panneaux en creux, une poignée de chaque côté.
static func porte(largeur: float, hauteur: float) -> ArrayMesh:
	var cle := "porte:%.2f:%.2f" % [largeur, hauteur]
	if _formes.has(cle):
		return _formes[cle]
	var f := Forme.new()
	var bois := Color(0.36, 0.25, 0.16)
	f.b(Vector3(largeur, hauteur, 0.032), Vector3.ZERO, bois.darkened(0.18), "mat", Vector3.ZERO, 0.002)
	# Les montants, les traverses : ce qui reste entre eux fait les panneaux.
	for sx: float in [-1.0, 1.0]:
		f.b(Vector3(0.13, hauteur, 0.05), Vector3(sx * (largeur / 2.0 - 0.065), 0.0, 0.0), bois, "mat", Vector3.ZERO, 0.006)
	for y: float in [-hauteur / 2.0 + 0.1, -hauteur * 0.06, hauteur / 2.0 - 0.07]:
		f.b(Vector3(largeur - 0.26, 0.2 if y < -hauteur / 4.0 else 0.14, 0.05), Vector3(0.0, y, 0.0), bois, "mat", Vector3.ZERO, 0.006)
	for sz: float in [-1.0, 1.0]:
		var x := largeur / 2.0 - 0.07
		f.b(Vector3(0.05, 0.2, 0.006), Vector3(x, -hauteur / 2.0 + 1.02, sz * 0.027), LAITON.darkened(0.35), "metal", Vector3.ZERO, 0.002)
		f.c(Vector3(x, -hauteur / 2.0 + 1.05, sz * 0.027), Vector3(x, -hauteur / 2.0 + 1.05, sz * 0.07), 0.009, LAITON.darkened(0.2), "metal", 5)
		f.c(Vector3(x + 0.012, -hauteur / 2.0 + 1.05, sz * 0.066), Vector3(x - 0.11, -hauteur / 2.0 + 1.05, sz * 0.066), 0.009, LAITON.darkened(0.2), "metal", 5)
	return _piece(cle, f)


## Une planche d'un mètre, centrée. Clouée : couchée le long de x, des têtes de clous aux deux
## bouts. Nue : debout le long de y (simplement posée). On l'étire à la longueur voulue.
static func planche(clouee: bool) -> ArrayMesh:
	var cle := "planche:clouee" if clouee else "planche:nue"
	if _formes.has(cle):
		return _formes[cle]
	var f := Forme.new()
	var long := Vector3(1.0, 0.16, 0.035) if clouee else Vector3(0.16, 1.0, 0.035)
	f.b(long, Vector3.ZERO, PLANCHE, "mat", Vector3.ZERO, 0.004)
	for v: float in [-0.045, 0.02, 0.055]:
		# Le fil du bois, sur les deux faces.
		f.b(Vector3(0.92, 0.004, 0.036) if clouee else Vector3(0.004, 0.92, 0.036), Vector3(0.0, v, 0.0) if clouee else Vector3(v, 0.0, 0.0), PLANCHE.darkened(0.16), "mat", Vector3.ZERO, 0.0)
	if clouee:
		for sx: float in [-1.0, 1.0]:
			for y: float in [-0.04, 0.04]:
				f.c(Vector3(sx * 0.44, y, -0.021), Vector3(sx * 0.44, y, 0.021), 0.009, FER, "metal", 5)
	return _piece(cle, f)


## Un éclat de vitre : un triangle mince, d'un décimètre, qu'on étire.
static func eclat() -> ArrayMesh:
	if _formes.has("eclat"):
		return _formes["eclat"]
	var f := Forme.new()
	f.e([Vector2(-0.5, -0.4), Vector2(0.5, -0.25), Vector2(-0.1, 0.5)], 1.0, Color(0.6, 0.72, 0.76), "verre", Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3.ZERO))
	return _piece("eclat", f)


## L'éclair de bouche d'une arme à feu : un cœur clair et six pointes, sans ombre ni éclairage.
static func eclair_de_bouche() -> ArrayMesh:
	if _formes.has("eclair"):
		return _formes["eclair"]
	var f := Forme.new()
	f.s(Vector3.ZERO, Vector3(0.04, 0.04, 0.04), Color(1.0, 0.95, 0.8), "lueur", 6)
	f.s(Vector3.ZERO, Vector3(0.07, 0.07, 0.07), Color(0.55, 0.36, 0.12), "lueur", 6)   # le halo autour
	for axe: Vector3 in [Vector3.RIGHT, Vector3.UP, Vector3.BACK]:
		f.s(Vector3.ZERO, Vector3(0.018, 0.018, 0.018) + axe * 0.1, Color(0.9, 0.55, 0.18), "lueur", 5)
	var mesh := _piece("eclair", f)
	# Une lueur qui s'ajoute à ce qu'il y a derrière : du feu, pas une étoile de papier.
	var feu := StandardMaterial3D.new()
	feu.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	feu.vertex_color_use_as_albedo = true
	feu.vertex_color_is_srgb = true
	feu.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	feu.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i in mesh.get_surface_count():
		mesh.surface_set_material(i, feu)
	return mesh


## Une dent de verre restée dans le cadre d'une vitre brisée : un triangle d'un mètre de base
## et d'un mètre de haut, posé sur y = 0, qu'on étire. Plus laiteux qu'une vitre : il se voit.
static func dent() -> ArrayMesh:
	if _formes.has("dent"):
		return _formes["dent"]
	var f := Forme.new()
	f.e([Vector2(-0.5, 0.0), Vector2(0.5, 0.0), Vector2(0.28, 0.45), Vector2(-0.12, 1.0), Vector2(-0.3, 0.35)], 0.012, Color(0.78, 0.88, 0.9), "verre")
	return _piece("dent", f)


## Un rideau tiré, d'un mètre sur un mètre, centré, qu'on étire en largeur et en hauteur : des
## plis qui tombent d'une tringle.
static func rideau() -> ArrayMesh:
	if _formes.has("rideau"):
		return _formes["rideau"]
	var f := Forme.new()
	var tissu := Color(0.3, 0.4, 0.42)
	var plis := 14
	var pas := 1.0 / float(plis)
	for i in plis:
		var sens := 1.0 if i % 2 == 0 else -1.0
		f.b(Vector3(pas / cos(0.6) + 0.004, 0.97, 0.004), Vector3(-0.5 + pas * (float(i) + 0.5), -0.015, 0.0), tissu.darkened(0.22) if i % 2 == 0 else tissu, "mat", Vector3(0.0, 0.6 * sens, 0.0), 0.0)
	f.c(Vector3(-0.53, 0.485, 0.0), Vector3(0.53, 0.485, 0.0), 0.012, Color(0.2, 0.15, 0.1), "mat", 5)
	return _piece("rideau", f)


# --- Le chantier : des pièces qu'on empile, rangées par matière ---

class Forme:
	extends RefCounted
	var g := Geo.new(7)

	## Boîte (arêtes adoucies). "rot" : angles en radians.
	func b(taille: Vector3, pos: Vector3, col: Color, mat := "mat", rot := Vector3.ZERO, chanfrein := 0.004) -> void:
		g.boite(taille, Transform3D(Basis.from_euler(rot), pos), mat, col, chanfrein)

	## Pièce tournée autour de l'axe Y : "profil" = [y, rayon, y, rayon, …]. Les normales suivent
	## la pente, ce qui permet les parois intérieures (profil qui redescend).
	func t(profil: Array, col: Color, mat := "mat", cotes := 10, xf := Transform3D.IDENTITY, bouchons := true) -> void:
		var su: Dictionary = g._surface(mat)
		var base: int = su.v.size()
		var n := profil.size() / 2
		var nb := xf.basis.inverse().transposed()
		for i in n:
			var y := float(profil[i * 2])
			var r := float(profil[i * 2 + 1])
			var avant := maxi(i - 1, 0)
			var apres := mini(i + 1, n - 1)
			var pente := Vector2(float(profil[apres * 2]) - float(profil[avant * 2]), float(profil[avant * 2 + 1]) - float(profil[apres * 2 + 1]))
			pente = pente.normalized() if pente.length() > 0.00001 else Vector2(1.0, 0.0)
			for k in cotes + 1:
				var ang := TAU * float(k) / float(cotes)
				var dir := Vector3(cos(ang), 0.0, sin(ang))
				su.v.append(xf * (dir * r + Vector3(0.0, y, 0.0)))
				su.n.append((nb * (dir * pente.x + Vector3(0.0, pente.y, 0.0))).normalized())
				su.uv.append(Vector2(float(k) / float(cotes), y))
				su.c.append(col)
		var tour := cotes + 1
		for i in n - 1:
			for k in cotes:
				var coin := base + i * tour + k
				_tri(su, coin, coin + 1, coin + tour)
				_tri(su, coin + 1, coin + tour + 1, coin + tour)
		if bouchons:
			if float(profil[1]) > 0.0005:
				d(float(profil[0]), float(profil[1]), col, mat, false, cotes, xf)
			if float(profil[n * 2 - 1]) > 0.0005:
				d(float(profil[n * 2 - 2]), float(profil[n * 2 - 1]), col, mat, true, cotes, xf)

	## Disque horizontal à la hauteur y, tourné vers le haut ou vers le bas.
	func d(y: float, r: float, col: Color, mat := "mat", vers_haut := true, cotes := 10, xf := Transform3D.IDENTITY) -> void:
		var su: Dictionary = g._surface(mat)
		var base: int = su.v.size()
		var nrm := (xf.basis.inverse().transposed() * Vector3(0.0, 1.0 if vers_haut else -1.0, 0.0)).normalized()
		su.v.append(xf * Vector3(0.0, y, 0.0)); su.n.append(nrm); su.uv.append(Vector2.ZERO); su.c.append(col)
		for k in cotes:
			var ang := TAU * float(k) / float(cotes)
			su.v.append(xf * Vector3(cos(ang) * r, y, sin(ang) * r)); su.n.append(nrm); su.uv.append(Vector2.ZERO); su.c.append(col)
		for k in cotes:
			_tri(su, base, base + 1 + k, base + 1 + (k + 1) % cotes)

	## Triangle tourné du côté de ses normales.
	func _tri(su: Dictionary, i0: int, i1: int, i2: int) -> void:
		var p0: Vector3 = su.v[i0]
		var n: Vector3 = ((su.v[i1] as Vector3) - p0).cross((su.v[i2] as Vector3) - p0)
		if n.length_squared() < 1.0e-16:
			return
		if n.dot((su.n[i0] as Vector3) + (su.n[i1] as Vector3) + (su.n[i2] as Vector3)) > 0.0:
			su.i.append(i0); su.i.append(i2); su.i.append(i1)
		else:
			su.i.append(i0); su.i.append(i1); su.i.append(i2)

	static func vers(de: Vector3, a: Vector3) -> Transform3D:
		var y := (a - de).normalized()
		var ref := Vector3.RIGHT if absf(y.dot(Vector3.UP)) > 0.9 else Vector3.UP
		var x := y.cross(ref).normalized()
		return Transform3D(Basis(x, y, x.cross(y)), de)

	## Cylindre (ou cône, avec "r2") d'un point à un autre.
	func c(de: Vector3, a: Vector3, r: float, col: Color, mat := "mat", cotes := 8, r2 := -1.0) -> void:
		t([0.0, r, de.distance_to(a), r if r2 < 0.0 else r2], col, mat, cotes, vers(de, a))

	## Boule ou œuf : "rayons" sur chaque axe.
	func s(centre: Vector3, rayons: Vector3, col: Color, mat := "mat", cotes := 8, rot := Vector3.ZERO) -> void:
		var p := []
		for i in 6:
			var a := -PI / 2.0 + PI * float(i) / 5.0
			p.append(sin(a)); p.append(maxf(cos(a), 0.0))
		t(p, col, mat, cotes, Transform3D(Basis.from_euler(rot) * Basis.from_scale(rayons), centre), false)

	## Anneau : rayon "grand", épaisseur "petit", autour de l'axe donné. "arc" : part du tour.
	func o(centre: Vector3, grand: float, petit: float, col: Color, mat := "mat", axe := Vector3.UP, cotes := 12, section := 5, arc := 1.0, depart := 0.0) -> void:
		var base := vers(Vector3.ZERO, axe).basis
		var pts := PackedVector3Array()
		var rs := PackedFloat32Array()
		var pas := int(ceil(float(cotes) * arc))
		for k in pas + 1:
			var ang := depart + TAU * arc * float(k) / float(pas)
			pts.append(centre + base * Vector3(cos(ang) * grand, 0.0, sin(ang) * grand))
			rs.append(petit)
		g.tube(pts, rs, section, mat, col, arc < 0.999)

	## Fil ou tige qui suit des points.
	func fil(pts: Array, r: float, col: Color, mat := "mat", cotes := 5) -> void:
		var rs := PackedFloat32Array()
		rs.resize(pts.size())
		rs.fill(r)
		g.tube(PackedVector3Array(pts), rs, cotes, mat, col)

	## Plaque découpée : profil dans le plan (x, y), épaisseur sur z, placée par xf.
	func e(profil: Array, epaisseur: float, col: Color, mat := "mat", xf := Transform3D.IDENTITY) -> void:
		g.extrusion(PackedVector2Array(profil), epaisseur, xf, mat, col)

	## Le maillage, une surface par matière, et le nom de ces matières dans l'ordre.
	func maillage(xf: Transform3D) -> Array:
		var mesh := ArrayMesh.new()
		var noms := []
		for mat: String in g._surfaces:
			var su: Dictionary = g._surfaces[mat]
			if (su.i as PackedInt32Array).is_empty():
				continue
			var pts: PackedVector3Array = su.v
			var nrm: PackedVector3Array = su.n
			var cols: PackedColorArray = su.c
			for k in pts.size():
				pts[k] = xf * pts[k]
				nrm[k] = xf.basis * nrm[k]
				cols[k].a = 1.0
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = pts
			arrays[Mesh.ARRAY_NORMAL] = nrm
			arrays[Mesh.ARRAY_COLOR] = cols
			arrays[Mesh.ARRAY_INDEX] = su.i
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			noms.append(mat)
		return [mesh, noms]


# --- Couleurs qui reviennent ---

const BOIS := Color(0.56, 0.4, 0.22)
const BOIS_SOMBRE := Color(0.33, 0.22, 0.12)
const ACIER := Color(0.72, 0.73, 0.76)
const FER := Color(0.3, 0.31, 0.33)
const NOIR := Color(0.07, 0.07, 0.08)
const BLANC := Color(0.93, 0.93, 0.9)
const PAPIER := Color(0.88, 0.84, 0.72)
const ROUGE := Color(0.75, 0.14, 0.1)
const LAITON := Color(0.78, 0.6, 0.22)
const VERT := Color(0.22, 0.45, 0.16)
const CORDE := Color(0.72, 0.63, 0.42)

const HX := Vector3(PI / 2.0, 0.0, 0.0)     # couche le long de z


## Dessine l'objet, posé sur y = 0. Pour un objet long : debout, la poignée en bas.
static func _dessiner(f: Forme, type: String, info: Dictionary) -> void:
	var T: Vector3 = info["taille"]
	var k: Color = info["couleur"]
	match type:
		# --- Manger ---
		"conserve", "conserve_ouverte", "boite_vide":
			var plein := type == "conserve"
			f.t([0.0, 0.052, 0.006, 0.055, 0.124, 0.055, 0.13, 0.052], ACIER if type != "boite_vide" else Color(0.5, 0.5, 0.52), "metal", 12, Transform3D.IDENTITY, plein)
			if not plein:
				f.d(0.0, 0.052, ACIER.darkened(0.3), "metal", false, 12)
				f.d(0.105 if type == "conserve_ouverte" else 0.01, 0.051, k if type == "conserve_ouverte" else Color(0.25, 0.25, 0.26), "mat", true, 12)
				# Le couvercle découpé, relevé.
				f.t([0.0, 0.048, 0.003, 0.048], ACIER, "metal", 10, Transform3D(Basis(Vector3.RIGHT, 1.1), Vector3(0.0, 0.135, -0.052)).translated_local(Vector3(0.0, 0.0, 0.048)))
			if type != "boite_vide":
				f.t([0.02, 0.0565, 0.11, 0.0565], Color(0.72, 0.16, 0.1), "mat", 12, Transform3D.IDENTITY, false)
				f.t([0.045, 0.0572, 0.085, 0.0572], Color(0.93, 0.88, 0.7), "mat", 12, Transform3D.IDENTITY, false)
		"pain":
			f.s(Vector3(0.0, 0.05, 0.0), Vector3(0.15, 0.05, 0.06), k, "mat", 10)
			for x: float in [-0.07, 0.0, 0.07]:
				f.b(Vector3(0.012, 0.012, 0.075), Vector3(x, 0.093, 0.0), k.lightened(0.45), "mat", Vector3(0.0, 0.5, 0.0), 0.003)
		"pomme":
			f.s(Vector3(0.0, 0.038, 0.0), Vector3(0.04, 0.038, 0.04), k, "lisse", 10)
			f.c(Vector3(0.0, 0.068, 0.0), Vector3(0.006, 0.088, 0.0), 0.003, BOIS_SOMBRE, "mat", 4)
			f.b(Vector3(0.022, 0.002, 0.012), Vector3(0.016, 0.082, 0.0), VERT, "mat", Vector3(0.0, 0.0, 0.4), 0.0)
		"barre":
			f.b(Vector3(0.1, 0.022, 0.036), Vector3(0.0, 0.012, 0.0), k, "lisse", Vector3.ZERO, 0.006)
			for x: float in [-0.055, 0.055]:
				f.b(Vector3(0.012, 0.004, 0.04), Vector3(x, 0.012, 0.0), k.darkened(0.15), "lisse", Vector3.ZERO, 0.0)
			f.b(Vector3(0.04, 0.0235, 0.037), Vector3(0.0, 0.012, 0.0), Color(0.5, 0.25, 0.1), "lisse", Vector3.ZERO, 0.006)
		"riz", "croquettes", "sel":
			# Un paquet debout : le corps, le haut pincé, une étiquette.
			var bande := {"riz": Color(0.2, 0.45, 0.25), "croquettes": Color(0.85, 0.65, 0.2), "sel": Color(0.2, 0.35, 0.7)}[type] as Color
			f.b(Vector3(T.x, T.y * 0.86, T.z), Vector3(0.0, T.y * 0.43, 0.0), k, "mat", Vector3.ZERO, 0.012)
			f.b(Vector3(T.x * 0.9, T.y * 0.14, T.z * 0.25), Vector3(0.0, T.y * 0.92, 0.0), k.darkened(0.08), "mat", Vector3.ZERO, 0.003)
			f.b(Vector3(T.x * 0.8, T.y * 0.3, T.z + 0.003), Vector3(0.0, T.y * 0.45, 0.0), bande, "mat", Vector3.ZERO, 0.002)
			if type == "croquettes":
				f.s(Vector3(0.0, T.y * 0.45, T.z / 2.0 + 0.002), Vector3(0.04, 0.03, 0.003), Color(0.3, 0.2, 0.12), "mat", 8)
		"riz_cuit", "casserole", "casserole_eau", "soupe", "ragout":
			var dedans := {"riz_cuit": Color(0.95, 0.94, 0.88), "casserole": Color(0.16, 0.16, 0.17), "casserole_eau": Color(0.3, 0.5, 0.75),
				"soupe": Color(0.82, 0.5, 0.15), "ragout": Color(0.42, 0.24, 0.12)}[type] as Color
			var fer := Color(0.42, 0.42, 0.44)
			f.t([0.0, 0.085, 0.006, 0.095, 0.1, 0.1, 0.1, 0.092, 0.012, 0.088], fer, "metal", 14, Transform3D.IDENTITY, false)
			f.d(0.0, 0.085, fer, "metal", false, 14)
			f.d(0.012 if type == "casserole" else 0.08, 0.092, dedans, "mat" if type in ["casserole", "riz_cuit", "ragout"] else "lisse", true, 14)
			f.b(Vector3(0.13, 0.014, 0.024), Vector3(0.16, 0.088, 0.0), NOIR, "lisse", Vector3.ZERO, 0.005)
			if type == "ragout":
				for p: Vector3 in [Vector3(0.03, 0.084, 0.02), Vector3(-0.04, 0.084, -0.01), Vector3(0.0, 0.084, -0.05), Vector3(-0.02, 0.084, 0.05)]:
					f.s(p, Vector3(0.018, 0.008, 0.015), Color(0.62, 0.42, 0.2), "mat", 6)
			elif type == "riz_cuit":
				f.s(Vector3(0.0, 0.08, 0.0), Vector3(0.075, 0.022, 0.075), dedans, "mat", 10)
		"viande", "viande_cuite", "viande_salee":
			f.s(Vector3(0.0, 0.02, 0.0), Vector3(0.09, 0.02, 0.065), k, "lisse" if type == "viande" else "mat", 10)
			# Le gras sur un bord, l'os au milieu.
			f.s(Vector3(-0.045, 0.02, 0.03), Vector3(0.05, 0.016, 0.035), Color(0.92, 0.85, 0.75) if type != "viande_cuite" else Color(0.62, 0.45, 0.25), "mat", 8)
			f.t([0.0, 0.014, 0.004, 0.014], BLANC, "mat", 8, Transform3D(Basis.IDENTITY, Vector3(0.03, 0.037, -0.01)))
			if type == "viande_cuite":
				for x: float in [-0.03, 0.01, 0.05]:
					f.b(Vector3(0.008, 0.004, 0.08), Vector3(x, 0.038, 0.0), Color(0.14, 0.08, 0.05), "mat", Vector3(0.0, 0.5, 0.0), 0.0)
			elif type == "viande_salee":
				for p: Vector3 in [Vector3(0.02, 0.04, 0.02), Vector3(-0.02, 0.04, -0.02), Vector3(0.05, 0.036, -0.01), Vector3(-0.05, 0.036, 0.0), Vector3(0.0, 0.041, -0.03)]:
					f.b(Vector3(0.01, 0.004, 0.01), p, BLANC, "mat", Vector3(0.0, 0.6, 0.0), 0.0)
		"viande_sechee":
			for i in 3:
				f.b(Vector3(0.15, 0.008, 0.028), Vector3(0.0, 0.006 + 0.007 * float(i), -0.038 + 0.038 * float(i)), k.lightened(0.06 * float(i)), "mat", Vector3(0.0, 0.12 * float(i - 1), 0.05), 0.003)
		# --- La forêt ---
		"cepe", "amanite":
			var cepe := type == "cepe"
			var pied := Color(0.86, 0.8, 0.68) if cepe else Color(0.93, 0.93, 0.87)
			if cepe:
				f.t([0.0, 0.03, 0.03, 0.04, 0.085, 0.024], pied, "mat", 8)
				f.t([0.075, 0.07, 0.085, 0.07, 0.12, 0.045, 0.138, 0.0], k, "mat", 10)
			else:
				f.t([0.0, 0.026, 0.015, 0.03, 0.03, 0.016, 0.1, 0.012], pied, "mat", 8)
				f.t([0.075, 0.012, 0.07, 0.028], pied, "mat", 8, Transform3D.IDENTITY, false)
				f.t([0.1, 0.07, 0.105, 0.07, 0.132, 0.04, 0.148, 0.0], k, "mat", 10)
				f.d(0.1, 0.07, pied, "mat", false, 10)
		"baies", "noisettes", "chataignes", "chataignes_grillees":
			var n := 10 if type == "baies" else 7
			var rg := 0.016 if type == "baies" else (0.02 if type == "noisettes" else 0.024)
			for i in n:
				var a := float(i) * 2.4
				var dd := (T.x * 0.5 - rg) * sqrt(float(i) / float(n))
				f.s(Vector3(cos(a) * dd, rg * (0.9 if i > 2 else 1.7), sin(a) * dd), Vector3(rg, rg * 0.9, rg), k.lightened(0.05 * float(i % 3)), "lisse" if type != "chataignes_grillees" else "mat", 6)
			if type == "baies":
				f.b(Vector3(0.06, 0.002, 0.04), Vector3(0.03, 0.004, 0.03), VERT, "mat", Vector3(0.0, 0.6, 0.0), 0.0)
			elif type == "chataignes":
				for i in n:
					var a := float(i) * 2.4
					var dd := (T.x * 0.5 - rg) * sqrt(float(i) / float(n))
					f.s(Vector3(cos(a) * dd + 0.008, rg * (0.75 if i > 2 else 1.55), sin(a) * dd), Vector3(rg * 0.55, rg * 0.4, rg * 0.55), Color(0.72, 0.6, 0.42), "mat", 5)
		"plantain":
			for i in 3:
				var a := -0.5 + 0.5 * float(i)
				f.s(Vector3(sin(a) * 0.04, 0.006 + 0.005 * float(i), 0.0), Vector3(0.035, 0.005, 0.095), k.lightened(0.08 * float(i)), "mat", 8, Vector3(0.0, a, 0.0))
				f.b(Vector3(0.004, 0.003, 0.17), Vector3(sin(a) * 0.04, 0.012 + 0.005 * float(i), 0.0), k.lightened(0.35), "mat", Vector3(0.0, a, 0.0), 0.0)
		# --- Boire ---
		"eau", "bouteille", "filtre":
			var plastique := Color(0.62, 0.8, 0.95)
			f.t([0.0, 0.05, 0.008, 0.056, 0.19, 0.056, 0.235, 0.02, 0.27, 0.018], plastique, "verre", 12)
			if type == "eau":
				f.t([0.004, 0.049, 0.17, 0.051], Color(0.25, 0.55, 0.9), "lisse", 12)
				f.t([0.09, 0.0575, 0.15, 0.0575], Color(0.92, 0.94, 0.98), "mat", 12, Transform3D.IDENTITY, false)
				f.t([0.105, 0.058, 0.135, 0.058], Color(0.15, 0.35, 0.75), "mat", 12, Transform3D.IDENTITY, false)
			elif type == "filtre":
				# Les couches qu'on voit à travers : charbon, sable, gravier, et un tissu noué au goulot.
				f.t([0.004, 0.049, 0.06, 0.051], Color(0.08, 0.08, 0.08), "mat", 12)
				f.t([0.06, 0.051, 0.12, 0.051], Color(0.78, 0.68, 0.45), "mat", 12)
				f.t([0.12, 0.051, 0.17, 0.051], Color(0.5, 0.5, 0.48), "mat", 12)
				f.t([0.25, 0.03, 0.262, 0.036, 0.3, 0.03, 0.3, 0.0], Color(0.8, 0.78, 0.7), "mat", 8)
			if type != "filtre":
				f.t([0.268, 0.021, 0.298, 0.021], Color(0.2, 0.4, 0.85) if type == "eau" else BLANC, "lisse", 10)
		"soda":
			f.t([0.0, 0.026, 0.008, 0.033, 0.105, 0.033, 0.116, 0.027, 0.12, 0.027], k, "lisse", 12)
			f.d(0.1205, 0.025, ACIER, "metal", true, 12)
			f.t([0.04, 0.0336, 0.07, 0.0336], BLANC, "lisse", 12, Transform3D.IDENTITY, false)
			f.b(Vector3(0.012, 0.003, 0.02), Vector3(0.0, 0.122, 0.006), ACIER, "metal", Vector3.ZERO, 0.0)
		"alcool":
			f.t([0.0, 0.038, 0.006, 0.043, 0.16, 0.043, 0.2, 0.016, 0.27, 0.014], Color(0.62, 0.4, 0.12), "verre", 12)
			f.t([0.004, 0.037, 0.13, 0.039], Color(0.7, 0.45, 0.1), "lisse", 10)
			f.t([0.05, 0.0445, 0.13, 0.0445], Color(0.9, 0.86, 0.7), "mat", 12, Transform3D.IDENTITY, false)
			f.t([0.075, 0.045, 0.105, 0.045], Color(0.12, 0.1, 0.1), "mat", 12, Transform3D.IDENTITY, false)
			f.t([0.265, 0.017, 0.3, 0.017], Color(0.1, 0.1, 0.1), "lisse", 8)
		# --- Soigner ---
		"bandage":
			# Un rouleau de gaze couché, le bout qui dépasse, et la croix rouge de son emballage.
			f.t([-0.045, 0.045, 0.045, 0.045], k, "mat", 12, Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(0.0, 0.046, 0.0)))
			f.t([-0.046, 0.014, 0.046, 0.014], Color(0.6, 0.6, 0.58), "mat", 8, Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(0.0, 0.046, 0.0)))
			f.b(Vector3(0.088, 0.003, 0.07), Vector3(0.0, 0.004, 0.05), k, "mat", Vector3.ZERO, 0.0)
			f.t([-0.012, 0.0455, 0.012, 0.0455], ROUGE, "mat", 12, Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(0.0, 0.046, 0.0)), false)
		"bandes", "bandes_sales":
			for i in 3:
				var x := -0.045 + 0.045 * float(i)
				f.t([-0.018, 0.026, 0.018, 0.026], k.lightened(0.05 * float(i)), "mat", 9, Transform3D(Basis(Vector3.RIGHT, PI / 2.0) * Basis(Vector3.BACK, 0.25 * float(i - 1)), Vector3(x, 0.027, 0.01 * float(i - 1))))
			f.b(Vector3(0.15, 0.003, 0.035), Vector3(0.0, 0.003, 0.05), k, "mat", Vector3(0.0, 0.2, 0.0), 0.0)
			if type == "bandes_sales":
				for p: Vector3 in [Vector3(-0.045, 0.05, 0.0), Vector3(0.045, 0.045, 0.02), Vector3(0.03, 0.005, 0.05)]:
					f.s(p, Vector3(0.016, 0.004, 0.014), Color(0.38, 0.1, 0.06), "mat", 6)
		"desinfectant":
			f.t([0.0, 0.034, 0.006, 0.038, 0.1, 0.038, 0.118, 0.016, 0.13, 0.016], k, "lisse", 10)
			f.t([0.128, 0.019, 0.16, 0.017], BLANC, "lisse", 8)
			f.t([0.03, 0.039, 0.085, 0.039], BLANC, "mat", 10, Transform3D.IDENTITY, false)
			f.b(Vector3(0.03, 0.008, 0.002), Vector3(0.0, 0.058, 0.039), ROUGE, "mat", Vector3.ZERO, 0.0)
			f.b(Vector3(0.008, 0.03, 0.002), Vector3(0.0, 0.058, 0.039), ROUGE, "mat", Vector3.ZERO, 0.0)
		"antibiotiques", "antidouleur":
			if type == "antibiotiques":
				f.t([0.0, 0.03, 0.004, 0.033, 0.095, 0.033], Color(0.9, 0.5, 0.15), "verre", 10)
				f.t([0.003, 0.029, 0.04, 0.029], BLANC, "mat", 8)
				f.t([0.092, 0.036, 0.13, 0.036], BLANC, "lisse", 10)
				f.t([0.03, 0.0338, 0.075, 0.0338], k, "mat", 10, Transform3D.IDENTITY, false)
			else:
				f.b(Vector3(0.1, 0.03, 0.06), Vector3(0.0, 0.016, 0.0), BLANC, "mat", Vector3.ZERO, 0.004)
				f.b(Vector3(0.101, 0.012, 0.061), Vector3(0.0, 0.016, 0.0), k, "mat", Vector3.ZERO, 0.0)
				f.b(Vector3(0.05, 0.004, 0.03), Vector3(0.02, 0.033, 0.0), ACIER, "metal", Vector3(0.0, 0.3, 0.0), 0.0)
		"thermometre":
			f.c(Vector3(-0.06, 0.008, 0.0), Vector3(0.05, 0.008, 0.0), 0.007, k, "lisse", 6)
			f.c(Vector3(0.05, 0.008, 0.0), Vector3(0.068, 0.008, 0.0), 0.004, ACIER, "metal", 6)
			f.b(Vector3(0.07, 0.003, 0.004), Vector3(-0.01, 0.015, 0.0), ROUGE, "lisse", Vector3.ZERO, 0.0)
		"attelle":
			for x: float in [-0.028, 0.028]:
				f.b(Vector3(0.04, 0.012, 0.48), Vector3(x, 0.02, 0.0), k, "mat", Vector3.ZERO, 0.003)
			for z: float in [-0.16, 0.0, 0.16]:
				f.b(Vector3(0.1, 0.03, 0.045), Vector3(0.0, 0.02, z), Color(0.85, 0.83, 0.75), "mat", Vector3.ZERO, 0.006)
		# --- Outils ---
		"couteau":
			f.b(Vector3(0.026, 0.115, 0.018), Vector3(0.0, 0.058, 0.0), NOIR, "lisse", Vector3.ZERO, 0.006)
			f.e([Vector2(-0.016, 0.115), Vector2(0.018, 0.115), Vector2(0.018, 0.25), Vector2(0.004, 0.31), Vector2(-0.016, 0.32)], 0.003, k, "metal")
			for y: float in [0.03, 0.085]:
				f.c(Vector3(0.0, y, -0.0095), Vector3(0.0, y, 0.0095), 0.004, ACIER, "metal", 5)
		"ouvre_boite":
			for x: float in [-0.012, 0.012]:
				f.b(Vector3(0.014, 0.012, 0.1), Vector3(x * 1.3, 0.012, -0.028), ROUGE.darkened(0.1), "lisse", Vector3(0.0, x * 4.0, 0.0), 0.004)
			f.b(Vector3(0.03, 0.012, 0.04), Vector3(0.0, 0.012, 0.04), k, "metal", Vector3.ZERO, 0.003)
			f.c(Vector3(0.0, 0.004, 0.05), Vector3(0.0, 0.026, 0.05), 0.014, ACIER, "metal", 8)
			f.b(Vector3(0.05, 0.006, 0.014), Vector3(0.0, 0.027, 0.05), k, "metal", Vector3(0.0, 0.5, 0.0), 0.002)
		"marteau":
			f.t([0.0, 0.014, 0.1, 0.012, 0.27, 0.01], BOIS, "mat", 8)
			f.t([0.0, 0.0145, 0.09, 0.0125], Color(0.12, 0.12, 0.13), "mat", 8, Transform3D.IDENTITY, false)
			f.b(Vector3(0.045, 0.036, 0.03), Vector3(0.012, 0.292, 0.0), FER, "metal", Vector3.ZERO, 0.005)
			f.t([0.0, 0.016, 0.02, 0.017], FER.lightened(0.2), "metal", 8, Transform3D(Basis(Vector3.BACK, -PI / 2.0), Vector3(0.03, 0.292, 0.0)))
			# La panne fendue, de l'autre côté.
			for z: float in [-0.008, 0.008]:
				f.b(Vector3(0.038, 0.012, 0.009), Vector3(-0.027, 0.3, z), FER, "metal", Vector3(0.0, 0.0, -0.35), 0.002)
		"pied_de_biche":
			var bleu := k
			f.fil([Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.5, 0.0), Vector3(0.0, 0.56, 0.0), Vector3(-0.012, 0.6, 0.0), Vector3(-0.04, 0.615, 0.0), Vector3(-0.058, 0.59, 0.0)], 0.011, bleu, "lisse", 6)
			f.b(Vector3(0.012, 0.035, 0.024), Vector3(-0.06, 0.575, 0.0), ACIER, "metal", Vector3(0.0, 0.0, 0.25), 0.002)
			f.b(Vector3(0.008, 0.07, 0.026), Vector3(0.004, 0.03, 0.0), ACIER, "metal", Vector3(0.0, 0.0, -0.18), 0.002)
		"scie":
			# La poignée en bois, percée ; la lame qui s'effile, avec ses dents d'un côté.
			f.e([Vector2(-0.055, 0.0), Vector2(0.05, 0.0), Vector2(0.06, 0.13), Vector2(-0.06, 0.15), Vector2(-0.06, 0.1), Vector2(-0.02, 0.1), Vector2(-0.02, 0.04), Vector2(-0.055, 0.04)], 0.02, BOIS, "mat")
			var dents := [Vector2(0.06, 0.12), Vector2(0.06, 0.13), Vector2(-0.058, 0.145), Vector2(-0.02, 0.55), Vector2(0.03, 0.55)]
			f.e(dents, 0.002, k, "metal")
			for i in 12:
				var y := 0.14 + 0.033 * float(i)
				var x := 0.06 - (0.06 - 0.03) * (y - 0.12) / 0.43
				f.e([Vector2(x - 0.002, y), Vector2(x + 0.008, y + 0.016), Vector2(x - 0.002, y + 0.033)], 0.002, k.darkened(0.15), "metal")
		"hache":
			f.t([0.0, 0.019, 0.03, 0.016, 0.6, 0.014, 0.7, 0.015], BOIS, "mat", 8)
			f.e([Vector2(0.025, 0.585), Vector2(0.025, 0.68), Vector2(-0.03, 0.685), Vector2(-0.08, 0.71), Vector2(-0.09, 0.63), Vector2(-0.08, 0.555), Vector2(-0.03, 0.58)], 0.03, FER, "metal")
			f.e([Vector2(-0.066, 0.703), Vector2(-0.09, 0.715), Vector2(-0.1, 0.63), Vector2(-0.09, 0.55), Vector2(-0.066, 0.561)], 0.008, ACIER, "metal")
		"allumettes":
			f.b(Vector3(0.11, 0.035, 0.075), Vector3(0.0, 0.018, 0.0), Color(0.2, 0.3, 0.6), "mat", Vector3.ZERO, 0.003)
			f.b(Vector3(0.111, 0.025, 0.076), Vector3(0.0, 0.018, 0.0), k.darkened(0.3), "mat", Vector3.ZERO, 0.0)
			f.b(Vector3(0.07, 0.002, 0.045), Vector3(0.0, 0.0365, 0.0), Color(0.95, 0.85, 0.3), "mat", Vector3.ZERO, 0.0)
			# Le tiroir entrouvert et trois têtes rouges.
			f.b(Vector3(0.03, 0.027, 0.068), Vector3(0.062, 0.018, 0.0), PAPIER, "mat", Vector3.ZERO, 0.0)
			for z: float in [-0.02, 0.0, 0.02]:
				f.c(Vector3(0.05, 0.03, z), Vector3(0.08, 0.034, z), 0.003, ROUGE, "mat", 4)
		"cigarettes":
			f.b(Vector3(0.056, 0.085, 0.022), Vector3(0.0, 0.043, 0.0), k, "mat", Vector3.ZERO, 0.003)
			f.b(Vector3(0.057, 0.028, 0.023), Vector3(0.0, 0.07, 0.0), ROUGE, "mat", Vector3.ZERO, 0.0)
			for x: float in [-0.015, 0.0, 0.015]:
				f.c(Vector3(x, 0.08, 0.0), Vector3(x, 0.094, 0.0), 0.005, Color(0.85, 0.6, 0.3), "mat", 5)
		"briquet":
			f.b(Vector3(0.026, 0.058, 0.014), Vector3(0.0, 0.029, 0.0), k, "lisse", Vector3.ZERO, 0.005)
			f.b(Vector3(0.022, 0.018, 0.013), Vector3(-0.002, 0.066, 0.0), ACIER, "metal", Vector3.ZERO, 0.002)
			f.c(Vector3(0.008, 0.066, -0.006), Vector3(0.008, 0.066, 0.006), 0.007, FER, "metal", 6)
		"lampe":
			f.t([0.0, 0.017, 0.004, 0.02, 0.12, 0.02, 0.145, 0.03, 0.195, 0.03], k, "lisse", 10)
			f.d(0.196, 0.026, Color(1.0, 0.95, 0.7), "lueur", true, 10)
			f.b(Vector3(0.012, 0.025, 0.006), Vector3(0.0, 0.09, 0.02), ROUGE, "lisse", Vector3.ZERO, 0.002)
			for y: float in [0.03, 0.045, 0.06]:
				f.t([y, 0.0208, y + 0.007, 0.0208], Color(0.3, 0.3, 0.32), "lisse", 10, Transform3D.IDENTITY, false)
		"piles":
			for z: float in [-0.02, 0.02]:
				f.c(Vector3(-0.055, 0.02, z), Vector3(0.025, 0.02, z), 0.019, NOIR, "lisse", 8)
				f.c(Vector3(0.025, 0.02, z), Vector3(0.048, 0.02, z), 0.0192, k, "metal", 8)
				f.c(Vector3(0.048, 0.02, z), Vector3(0.056, 0.02, z), 0.007, ACIER, "metal", 6)
		"radio":
			f.b(Vector3(0.18, 0.105, 0.055), Vector3(0.0, 0.053, 0.0), k, "lisse", Vector3.ZERO, 0.008)
			f.s(Vector3(-0.04, 0.052, 0.028), Vector3(0.036, 0.036, 0.004), Color(0.1, 0.1, 0.1), "mat", 10)
			f.b(Vector3(0.06, 0.02, 0.003), Vector3(0.045, 0.075, 0.028), Color(0.85, 0.8, 0.6), "lisse", Vector3.ZERO, 0.0)
			f.b(Vector3(0.003, 0.02, 0.004), Vector3(0.055, 0.075, 0.029), ROUGE, "lisse", Vector3.ZERO, 0.0)
			for x: float in [0.03, 0.06]:
				f.c(Vector3(x, 0.035, 0.027), Vector3(x, 0.035, 0.036), 0.01, ACIER, "metal", 8)
			f.c(Vector3(0.075, 0.105, -0.015), Vector3(0.11, 0.26, -0.015), 0.0025, ACIER, "metal", 4)
		"montre":
			f.b(Vector3(0.018, 0.004, 0.2), Vector3(0.0, 0.003, 0.0), Color(0.25, 0.16, 0.1), "mat", Vector3.ZERO, 0.001)
			f.t([0.0, 0.021, 0.012, 0.021], k, "metal", 10)
			f.d(0.0125, 0.017, BLANC, "lisse", true, 10)
			f.b(Vector3(0.002, 0.001, 0.012), Vector3(0.0, 0.0135, -0.006), NOIR, "mat", Vector3.ZERO, 0.0)
			f.b(Vector3(0.009, 0.001, 0.002), Vector3(0.0045, 0.0135, 0.0), NOIR, "mat", Vector3.ZERO, 0.0)
		"telephone":
			f.b(Vector3(0.07, 0.01, 0.148), Vector3(0.0, 0.006, 0.0), k, "lisse", Vector3.ZERO, 0.004)
			f.b(Vector3(0.062, 0.002, 0.13), Vector3(0.0, 0.0115, 0.0), Color(0.16, 0.2, 0.28), "lisse", Vector3.ZERO, 0.0)
			f.d(0.0128, 0.004, Color(0.4, 0.4, 0.42), "lisse", true, 6, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.058)))
		"corde", "tuyau", "fil_fer":
			var gros := {"corde": 0.016, "tuyau": 0.013, "fil_fer": 0.0035}[type] as float
			var rayon := T.x / 2.0 - gros
			var tours := 3 if type != "tuyau" else 2
			for i in tours:
				f.o(Vector3(0.0, gros * (1.0 + 1.7 * float(i)), 0.0), rayon - (0.004 if i % 2 == 1 else 0.0), gros, k.darkened(0.06 * float(i % 2)), "metal" if type == "fil_fer" else "mat", Vector3.UP, 14, 5)
			if type == "corde":
				f.c(Vector3(rayon, gros, 0.0), Vector3(rayon + 0.01, gros, 0.07), gros * 0.9, k, "mat", 5)
				f.o(Vector3(rayon, gros * 2.5, 0.0), gros * 2.1, 0.008, k.darkened(0.25), "mat", Vector3.BACK, 8, 4)
			elif type == "tuyau":
				f.c(Vector3(rayon, gros, 0.0), Vector3(rayon + 0.005, gros, 0.06), gros, k, "mat", 6)
				f.c(Vector3(rayon + 0.005, gros, 0.06), Vector3(rayon + 0.007, gros, 0.085), gros * 1.2, LAITON, "metal", 6)
			else:
				f.c(Vector3(rayon, gros, 0.0), Vector3(rayon + 0.02, gros * 3.0, 0.04), gros, k, "metal", 4)
		"ruban":
			f.t([0.0, 0.048, 0.045, 0.048, 0.045, 0.03, 0.0, 0.03, 0.0, 0.048], k, "lisse", 14, Transform3D.IDENTITY, false)
			f.b(Vector3(0.03, 0.002, 0.044), Vector3(0.058, 0.002, 0.0), k, "lisse", Vector3.ZERO, 0.0)
		"clous":
			f.b(Vector3(0.1, 0.04, 0.07), Vector3(0.0, 0.021, 0.0), Color(0.62, 0.5, 0.32), "mat", Vector3.ZERO, 0.003)
			f.b(Vector3(0.06, 0.02, 0.071), Vector3(0.0, 0.021, 0.0), BLANC, "mat", Vector3.ZERO, 0.0)
			f.b(Vector3(0.09, 0.002, 0.06), Vector3(0.0, 0.041, 0.0), Color(0.2, 0.2, 0.2), "mat", Vector3.ZERO, 0.0)
			for i in 5:
				var z := -0.022 + 0.011 * float(i)
				f.c(Vector3(-0.035, 0.045, z), Vector3(0.03 + 0.004 * float(i % 2), 0.045, z + 0.006), 0.0022, ACIER, "metal", 4)
				f.c(Vector3(-0.037, 0.045, z), Vector3(-0.035, 0.045, z), 0.005, ACIER, "metal", 5)
		"planche":
			f.b(Vector3(0.18, 1.0, 0.03), Vector3(0.0, 0.5, 0.0), k, "mat", Vector3.ZERO, 0.004)
			# Le fil du bois et deux nœuds.
			for x: float in [-0.05, 0.02, 0.06]:
				f.b(Vector3(0.004, 0.9, 0.031), Vector3(x, 0.5, 0.0), k.darkened(0.14), "mat", Vector3.ZERO, 0.0)
			for p: Vector2 in [Vector2(-0.02, 0.3), Vector2(0.04, 0.72)]:
				f.s(Vector3(p.x, p.y, 0.0), Vector3(0.012, 0.02, 0.0158), BOIS_SOMBRE, "mat", 6)
		"baton":
			f.fil([Vector3(0.0, 0.0, 0.0), Vector3(0.006, 0.4, 0.004), Vector3(-0.006, 0.85, -0.003), Vector3(0.004, 1.3, 0.0)], 0.018, k, "mat", 6)
			f.c(Vector3(0.0, 0.62, 0.0), Vector3(0.035, 0.7, 0.01), 0.008, k.darkened(0.1), "mat", 5, 0.004)
		"tissu", "bache":
			var plis := 2 if type == "tissu" else 3
			for i in plis:
				var e := T.y / float(plis)
				f.b(Vector3(T.x - 0.012 * float(i), e, T.z - 0.012 * float(i % 2)), Vector3(0.006 * float(i), e * (float(i) + 0.5), 0.0), k.lightened(0.07 * float(i % 2)), "mat" if type == "tissu" else "lisse", Vector3(0.0, 0.03 * float(i), 0.0), minf(0.012, e * 0.4))
			if type == "bache":
				for x: float in [-0.11, 0.11]:
					f.o(Vector3(x, T.y + 0.001, T.z / 2.0 - 0.03), 0.009, 0.003, ACIER, "metal", Vector3.UP, 8, 4)
				f.fil([Vector3(-0.16, T.y * 0.5, -0.05), Vector3(-0.16, T.y + 0.004, -0.05), Vector3(0.16, T.y + 0.004, -0.05), Vector3(0.16, T.y * 0.5, -0.05)], 0.004, CORDE, "mat", 4)
			else:
				f.b(Vector3(T.x * 0.5, 0.004, T.z * 0.4), Vector3(T.x * 0.2, T.y + 0.001, T.z * 0.2), k.darkened(0.12), "mat", Vector3(0.0, 0.2, 0.0), 0.0)
		"seau":
			f.t([0.0, 0.095, 0.25, 0.125, 0.25, 0.117, 0.012, 0.09], k, "lisse", 14, Transform3D.IDENTITY, false)
			f.d(0.0, 0.095, k, "lisse", false, 14)
			f.d(0.012, 0.09, k.darkened(0.3), "lisse", true, 14)
			f.t([0.24, 0.128, 0.255, 0.128], k.lightened(0.15), "lisse", 14, Transform3D.IDENTITY, false)
			# L'anse, rabattue sur le côté.
			f.o(Vector3(0.0, 0.235, 0.0), 0.127, 0.004, ACIER, "metal", Vector3(0.0, 0.55, 1.0), 14, 4, 0.5)
		"fil":
			f.t([0.0, 0.026, 0.004, 0.026, 0.004, 0.014, 0.024, 0.014, 0.024, 0.026, 0.028, 0.026], Color(0.75, 0.6, 0.4), "mat", 10)
			f.t([0.005, 0.021, 0.023, 0.021], Color(0.75, 0.15, 0.15), "mat", 10, Transform3D.IDENTITY, false)
			f.c(Vector3(-0.03, 0.03, 0.012), Vector3(0.03, 0.03, -0.004), 0.0015, ACIER, "metal", 4)
		"essence", "bidon", "huile", "jerrican", "jerrican_eau":
			if type == "huile":
				f.b(Vector3(0.1, 0.19, 0.07), Vector3(0.0, 0.096, 0.0), k, "lisse", Vector3.ZERO, 0.014)
				f.t([0.0, 0.016, 0.03, 0.014], NOIR, "lisse", 8, Transform3D(Basis.IDENTITY, Vector3(-0.025, 0.19, 0.0)))
				f.b(Vector3(0.07, 0.08, 0.071), Vector3(0.0, 0.09, 0.0), Color(0.12, 0.12, 0.14), "lisse", Vector3.ZERO, 0.0)
				f.s(Vector3(0.0, 0.09, 0.036), Vector3(0.018, 0.024, 0.002), k, "lisse", 8)
			else:
				var gros := type.begins_with("jerrican")
				var corps := T.y * (0.84 if gros else 0.8)
				f.b(Vector3(T.x, corps, T.z), Vector3(0.0, corps / 2.0, 0.0), k, "lisse", Vector3.ZERO, 0.02)
				# La poignée : un pont au-dessus, et le bec bouché à un bout.
				f.b(Vector3(T.x * 0.5, 0.022, T.z * 0.45), Vector3(-T.x * 0.08, T.y - 0.014, 0.0), k, "lisse", Vector3.ZERO, 0.008)
				for x: float in [-T.x * 0.3, T.x * 0.14]:
					f.b(Vector3(0.022, T.y - corps, T.z * 0.45), Vector3(x, (T.y + corps) / 2.0 - 0.012, 0.0), k, "lisse", Vector3.ZERO, 0.006)
				f.t([0.0, 0.024, 0.03, 0.02], k.darkened(0.2), "lisse", 8, Transform3D(Basis(Vector3.BACK, -0.5), Vector3(T.x * 0.36, corps - 0.006, 0.0)))
				f.t([0.03, 0.023, 0.045, 0.023], NOIR if not gros else BLANC, "lisse", 8, Transform3D(Basis(Vector3.BACK, -0.5), Vector3(T.x * 0.36, corps - 0.006, 0.0)))
				# Les nervures embouties sur les flancs.
				for s: float in [-1.0, 1.0]:
					f.b(Vector3(T.x * 0.62, corps * 0.08, 0.004), Vector3(0.0, corps * 0.5, s * T.z / 2.0), k.darkened(0.22), "lisse", Vector3(0.0, 0.0, 0.6), 0.0)
					f.b(Vector3(T.x * 0.62, corps * 0.08, 0.004), Vector3(0.0, corps * 0.5, s * T.z / 2.0), k.darkened(0.22), "lisse", Vector3(0.0, 0.0, -0.6), 0.0)
				if type == "jerrican_eau":
					f.b(Vector3(T.x * 0.4, corps * 0.16, T.z + 0.004), Vector3(0.0, corps * 0.86, 0.0), BLANC, "mat", Vector3.ZERO, 0.0)
		"alarme":
			# Trois boîtes de conserve enfilées sur une ficelle : on les tend en travers d'un passage.
			for i in 3:
				var x := -0.1 + 0.1 * float(i)
				f.t([0.0, 0.036, 0.09, 0.036], Color(0.62, 0.62, 0.64).darkened(0.1 * float(i % 2)), "metal", 9, Transform3D(Basis(Vector3.RIGHT, PI / 2.0 + 0.2 * float(i - 1)), Vector3(x, 0.056, -0.04)), false)
				f.d(0.0, 0.036, FER, "metal", false, 9, Transform3D(Basis(Vector3.RIGHT, PI / 2.0 + 0.2 * float(i - 1)), Vector3(x, 0.056, -0.04)))
				# Un reste d'étiquette sur chacune : on reconnaît des boîtes de conserve.
				f.t([0.02, 0.0372, 0.07, 0.0372], [Color(0.7, 0.2, 0.15), Color(0.85, 0.75, 0.3), Color(0.25, 0.45, 0.3)][i], "mat", 9, Transform3D(Basis(Vector3.RIGHT, PI / 2.0 + 0.2 * float(i - 1)), Vector3(x, 0.056, -0.04)), false)
			f.fil([Vector3(-0.15, 0.01, -0.06), Vector3(-0.1, 0.094, -0.03), Vector3(0.0, 0.098, -0.03), Vector3(0.1, 0.094, -0.03), Vector3(0.15, 0.01, -0.02), Vector3(0.12, 0.006, 0.06)], 0.003, CORDE, "mat", 4)
		"feu":
			# Un cercle de pierres, des bûches en faisceau, des braises.
			for i in 8:
				var a := TAU * float(i) / 8.0
				f.s(Vector3(cos(a) * 0.2, 0.05, sin(a) * 0.2), Vector3(0.055, 0.04 + 0.01 * float(i % 2), 0.045), Color(0.42, 0.41, 0.39).darkened(0.1 * float(i % 3)), "mat", 6, Vector3(0.0, a, 0.0))
			for i in 4:
				var a := TAU * float(i) / 4.0 + 0.4
				f.c(Vector3(cos(a) * 0.14, 0.02, sin(a) * 0.14), Vector3(-cos(a) * 0.03, 0.17, -sin(a) * 0.03), 0.025, Color(0.16, 0.11, 0.08), "mat", 6)
			f.d(0.012, 0.13, Color(0.9, 0.3, 0.05), "lueur", true, 8)
		"collecteur":
			# Une bâche tendue en entonnoir sur quatre piquets, au-dessus d'une bassine.
			f.t([0.0, 0.13, 0.14, 0.16, 0.14, 0.15, 0.01, 0.125], Color(0.5, 0.52, 0.55), "lisse", 12, Transform3D.IDENTITY, false)
			f.d(0.0, 0.13, Color(0.5, 0.52, 0.55), "lisse", false, 12)
			f.d(0.06, 0.135, Color(0.25, 0.4, 0.55), "lisse", true, 12)
			for sx: float in [-1.0, 1.0]:
				for sz: float in [-1.0, 1.0]:
					f.c(Vector3(sx * 0.23, 0.0, sz * 0.23), Vector3(sx * 0.23, 0.45, sz * 0.23), 0.012, BOIS, "mat", 5)
			f.t([0.2, 0.02, 0.43, 0.32], k, "lisse", 4, Transform3D(Basis(Vector3.UP, PI / 4.0), Vector3.ZERO), false)
			f.t([0.43, 0.32, 0.2, 0.02], k.darkened(0.25), "lisse", 4, Transform3D(Basis(Vector3.UP, PI / 4.0), Vector3(0.0, -0.004, 0.0)), false)
		# --- Armes ---
		"batte", "batte_cloutee":
			f.t([0.0, 0.022, 0.012, 0.024, 0.024, 0.015, 0.3, 0.017, 0.6, 0.034, 0.82, 0.036, 0.85, 0.026], k, "mat", 10)
			f.t([0.03, 0.0165, 0.24, 0.0175], Color(0.14, 0.14, 0.15), "mat", 10, Transform3D.IDENTITY, false)
			if type == "batte_cloutee":
				for i in 7:
					var y := 0.6 + 0.032 * float(i)
					var a := float(i) * 1.9
					var dir := Vector3(cos(a), 0.0, sin(a))
					f.c(-dir * 0.05 + Vector3(0.0, y, 0.0), dir * 0.058 + Vector3(0.0, y + 0.01, 0.0), 0.003, ACIER, "metal", 4)
		"lance", "lance_couteau", "torche":
			var hampe := T.z - (0.12 if type == "lance" else (0.14 if type == "lance_couteau" else 0.0))
			f.fil([Vector3(0.0, 0.0, 0.0), Vector3(0.004, hampe * 0.5, 0.0), Vector3(0.0, hampe, 0.0)], 0.017, k, "mat", 6)
			if type == "lance":
				f.t([0.0, 0.017, 0.12, 0.002], Color(0.82, 0.72, 0.52), "mat", 6, Transform3D(Basis.IDENTITY, Vector3(0.0, hampe, 0.0)))
			elif type == "lance_couteau":
				f.e([Vector2(-0.016, hampe - 0.06), Vector2(0.016, hampe - 0.06), Vector2(0.016, hampe + 0.08), Vector2(0.002, hampe + 0.14), Vector2(-0.016, hampe + 0.14)], 0.003, ACIER, "metal")
				for i in 4:
					f.t([0.0, 0.021, 0.014, 0.021], CORDE, "mat", 8, Transform3D(Basis.IDENTITY, Vector3(0.0, hampe - 0.1 + 0.022 * float(i), 0.0)))
			else:
				# La tête de chiffons noircis, serrée par un fil de fer.
				f.t([0.52, 0.02, 0.55, 0.038, 0.66, 0.042, 0.7, 0.02], Color(0.13, 0.11, 0.09), "mat", 8)
				for y: float in [0.57, 0.63]:
					f.t([y, 0.043, y + 0.008, 0.043], FER, "metal", 8, Transform3D.IDENTITY, false)
		"pistolet":
			# Debout sur l'arrière : le canon vers le haut, la crosse vers -z (c'est ainsi qu'on le tient).
			f.b(Vector3(0.028, 0.19, 0.034), Vector3(0.0, 0.1, 0.0), k, "metal", Vector3.ZERO, 0.005)
			f.b(Vector3(0.022, 0.19, 0.012), Vector3(0.0, 0.1, -0.022), Color(0.2, 0.2, 0.22), "metal", Vector3.ZERO, 0.003)
			f.b(Vector3(0.03, 0.045, 0.105), Vector3(0.0, 0.04, -0.075), Color(0.2, 0.13, 0.08), "mat", Vector3(-0.2, 0.0, 0.0), 0.008)
			f.o(Vector3(0.0, 0.085, -0.04), 0.016, 0.003, k, "metal", Vector3.RIGHT, 8, 4)
			f.b(Vector3(0.006, 0.006, 0.018), Vector3(0.0, 0.082, -0.038), ACIER, "metal", Vector3(0.5, 0.0, 0.0), 0.0)
			f.c(Vector3(0.0, 0.195, 0.004), Vector3(0.0, 0.2, 0.004), 0.007, NOIR, "mat", 6)
			f.b(Vector3(0.006, 0.01, 0.008), Vector3(0.0, 0.19, 0.02), NOIR, "mat", Vector3.ZERO, 0.0)
		"fusil":
			# Debout sur la crosse : deux canons vers le haut, la détente vers -z.
			f.e([Vector2(-0.065, 0.0), Vector2(0.03, 0.0), Vector2(0.032, 0.3), Vector2(0.03, 0.42), Vector2(-0.012, 0.42), Vector2(-0.02, 0.3)], 0.04, Color(0.38, 0.22, 0.11), "mat", Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3.ZERO))
			f.b(Vector3(0.042, 0.012, 0.1), Vector3(0.0, 0.006, -0.017), NOIR, "mat", Vector3.ZERO, 0.003)
			f.b(Vector3(0.038, 0.14, 0.05), Vector3(0.0, 0.47, 0.008), Color(0.25, 0.25, 0.27), "metal", Vector3.ZERO, 0.006)
			for x: float in [-0.011, 0.011]:
				f.c(Vector3(x, 0.52, 0.018), Vector3(x, 1.15, 0.018), 0.011, Color(0.12, 0.12, 0.14), "metal", 7)
			f.b(Vector3(0.036, 0.26, 0.028), Vector3(0.0, 0.68, -0.004), Color(0.38, 0.22, 0.11), "mat", Vector3.ZERO, 0.008)
			f.o(Vector3(0.0, 0.42, -0.026), 0.022, 0.003, FER, "metal", Vector3.RIGHT, 8, 4)
			f.b(Vector3(0.005, 0.02, 0.006), Vector3(0.0, 0.425, -0.024), ACIER, "metal", Vector3(0.4, 0.0, 0.0), 0.0)
			f.c(Vector3(0.0, 1.13, 0.03), Vector3(0.0, 1.14, 0.034), 0.004, LAITON, "metal", 5)
		"balles", "cartouches":
			var rouge := type == "cartouches"
			f.b(Vector3(T.x, T.y * 0.85, T.z), Vector3(0.0, T.y * 0.425, 0.0), k, "mat", Vector3.ZERO, 0.003)
			f.b(Vector3(T.x * 0.6, T.y * 0.4, T.z + 0.002), Vector3(0.0, T.y * 0.42, 0.0), PAPIER if rouge else NOIR, "mat", Vector3.ZERO, 0.0)
			# Quelques-unes sorties, couchées devant la boîte.
			for i in 3:
				var x := -T.x * 0.3 + T.x * 0.3 * float(i)
				var r := 0.009 if rouge else 0.0045
				var l := 0.055 if rouge else 0.026
				var z := T.z / 2.0 + 0.012 + r
				f.c(Vector3(x - l / 2.0, r, z), Vector3(x - l / 2.0 + l * 0.28, r, z), r, LAITON, "metal", 6)
				f.c(Vector3(x - l / 2.0 + l * 0.28, r, z), Vector3(x + l / 2.0, r, z), r * (0.97 if rouge else 0.85), ROUGE if rouge else Color(0.7, 0.42, 0.25), "lisse" if rouge else "metal", 6, r * 0.9 if rouge else r * 0.4)
		"cle":
			f.o(Vector3(0.0, 0.004, -0.02), 0.011, 0.0035, k, "metal", Vector3.UP, 10, 4)
			f.b(Vector3(0.006, 0.005, 0.045), Vector3(0.0, 0.004, 0.012), k, "metal", Vector3.ZERO, 0.001)
			f.b(Vector3(0.012, 0.004, 0.006), Vector3(0.008, 0.004, 0.022), k, "metal", Vector3.ZERO, 0.0)
			f.b(Vector3(0.009, 0.004, 0.005), Vector3(0.007, 0.004, 0.031), k, "metal", Vector3.ZERO, 0.0)
		# --- Vêtements ---
		"veste", "pull", "blouson_cuir", "impermeable":
			# Plié : le corps, les deux manches rabattues dessus, le col en haut.
			var mat := "lisse" if type in ["blouson_cuir", "impermeable"] else "mat"
			f.b(Vector3(T.x, T.y * 0.6, T.z), Vector3(0.0, T.y * 0.3, 0.0), k, mat, Vector3.ZERO, 0.018)
			for s: float in [-1.0, 1.0]:
				f.b(Vector3(T.x * 0.3, T.y * 0.4, T.z * 0.82), Vector3(s * T.x * 0.3, T.y * 0.75, T.z * 0.04), k.darkened(0.1), mat, Vector3(0.0, s * 0.16, 0.0), 0.012)
			if type == "impermeable":
				f.s(Vector3(0.0, T.y * 0.7, -T.z * 0.38), Vector3(T.x * 0.2, T.y * 0.55, T.z * 0.16), k.darkened(0.06), mat, 8)
			elif type == "veste":
				# Une veste chaude : la capuche bordée de fourrure, une patte boutonnée, des poignets de tricot.
				f.s(Vector3(0.0, T.y * 0.66, -T.z * 0.36), Vector3(T.x * 0.25, T.y * 0.42, T.z * 0.15), k.darkened(0.1), mat, 8)
				f.o(Vector3(0.0, T.y * 0.8, -T.z * 0.3), T.x * 0.2, 0.016, Color(0.84, 0.78, 0.64), "mat", Vector3.UP, 12, 5, 0.5, PI / 2.0)
				f.b(Vector3(0.03, 0.005, T.z * 0.66), Vector3(0.0, T.y * 0.61, T.z * 0.12), k.lightened(0.12), "mat", Vector3.ZERO, 0.0)
				for i in 4:
					f.d(T.y * 0.645, 0.008, Color(0.16, 0.13, 0.1), "lisse", true, 6, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -T.z * 0.14 + T.z * 0.17 * float(i))))
				for s: float in [-1.0, 1.0]:
					f.b(Vector3(T.x * 0.27, T.y * 0.36, T.z * 0.09), Vector3(s * T.x * 0.235, T.y * 0.75, T.z * 0.43), Color(0.2, 0.2, 0.18), "mat", Vector3(0.0, s * 0.16, 0.0), 0.008)
			elif type == "blouson_cuir":
				# Un blouson court : deux revers en pointe, une fermeture en biais, la taille resserrée par un bord-côte.
				for s: float in [-1.0, 1.0]:
					f.e([Vector2(s * 0.008, -T.z * 0.46), Vector2(s * T.x * 0.15, -T.z * 0.46), Vector2(s * T.x * 0.13, -T.z * 0.3), Vector2(s * 0.012, -T.z * 0.08)], 0.012, k.lightened(0.1), "lisse", Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0.0, T.y * 0.63, 0.0)))
					f.b(Vector3(T.x * 0.2, 0.008, 0.012), Vector3(s * T.x * 0.3, T.y * 0.955, T.z * 0.3), ACIER, "metal", Vector3(0.0, s * 0.16, 0.0), 0.0)
				f.b(Vector3(0.008, 0.006, T.z * 0.5), Vector3(T.x * 0.03, T.y * 0.615, T.z * 0.17), ACIER, "metal", Vector3(0.0, 0.22, 0.0), 0.0)
				f.b(Vector3(T.x * 0.34, T.y * 0.64, T.z * 0.07), Vector3(0.0, T.y * 0.32, T.z * 0.47), Color(0.07, 0.06, 0.06), "mat", Vector3.ZERO, 0.006)
			else:
				f.o(Vector3(0.0, T.y * 0.72, -T.z * 0.4), T.x * 0.12, T.y * 0.2, k.lightened(0.12), mat, Vector3.UP, 10, 4)
			if type == "pull":
				f.b(Vector3(T.x * 0.36, 0.004, T.z * 0.1), Vector3(0.0, T.y * 0.61, T.z * 0.42), k.lightened(0.14), mat, Vector3.ZERO, 0.0)
		"bonnet":
			f.t([0.0, 0.08, 0.02, 0.082, 0.045, 0.072, 0.068, 0.045, 0.078, 0.0], k, "mat", 10)
			f.t([0.0, 0.085, 0.03, 0.085], k.lightened(0.18), "mat", 10, Transform3D.IDENTITY, false)
			f.s(Vector3(0.0, 0.085, 0.0), Vector3(0.022, 0.02, 0.022), BLANC, "mat", 6)
		"lunettes":
			for x: float in [-0.035, 0.035]:
				f.o(Vector3(x, 0.022, 0.022), 0.02, 0.003, k, "lisse", Vector3.BACK, 10, 4)
				f.d(0.0, 0.019, Color(0.6, 0.75, 0.85), "verre", true, 8, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(x, 0.022, 0.022)))
				f.c(Vector3(x * 1.9, 0.026, 0.022), Vector3(x * 1.9, 0.02, -0.1), 0.002, k, "lisse", 4)
			f.c(Vector3(-0.015, 0.028, 0.022), Vector3(0.015, 0.028, 0.022), 0.002, k, "lisse", 4)
		"gants":
			for s: float in [-1.0, 1.0]:
				var x := s * 0.048
				f.b(Vector3(0.08, 0.026, 0.1), Vector3(x, 0.014, 0.015), k, "mat", Vector3(0.0, s * 0.12, 0.0), 0.01)
				f.b(Vector3(0.07, 0.03, 0.035), Vector3(x - s * 0.006, 0.016, -0.045), k.darkened(0.25), "mat", Vector3(0.0, s * 0.12, 0.0), 0.006)
				f.b(Vector3(0.026, 0.022, 0.05), Vector3(x - s * 0.05, 0.012, 0.0), k, "mat", Vector3(0.0, -s * 0.6, 0.0), 0.008)
				for i in 3:
					f.b(Vector3(0.002, 0.002, 0.045), Vector3(x + (float(i) - 1.0) * 0.02, 0.028, 0.04), k.darkened(0.2), "mat", Vector3(0.0, s * 0.12, 0.0), 0.0)
		"jean_epais":
			f.b(Vector3(T.x, T.y * 0.5, T.z), Vector3(0.0, T.y * 0.25, 0.0), k, "mat", Vector3.ZERO, 0.014)
			f.b(Vector3(T.x, T.y * 0.5, T.z * 0.96), Vector3(0.0, T.y * 0.75, -0.004), k.lightened(0.06), "mat", Vector3.ZERO, 0.014)
			f.b(Vector3(T.x * 0.98, 0.006, 0.03), Vector3(0.0, T.y + 0.001, -T.z * 0.42), k.darkened(0.2), "mat", Vector3.ZERO, 0.0)
			f.b(Vector3(0.08, 0.004, 0.09), Vector3(T.x * 0.22, T.y + 0.001, -T.z * 0.18), k.darkened(0.14), "mat", Vector3.ZERO, 0.0)
			f.c(Vector3(0.0, T.y, -T.z * 0.42), Vector3(0.0, T.y + 0.005, -T.z * 0.42), 0.008, LAITON, "metal", 6)
			f.b(Vector3(0.004, T.y * 0.5, T.z * 0.9), Vector3(0.0, T.y * 0.76, 0.0), k.darkened(0.25), "mat", Vector3.ZERO, 0.0)
		"bottes":
			for s: float in [-1.0, 1.0]:
				var x := s * 0.075
				f.b(Vector3(0.1, 0.03, 0.13), Vector3(x, 0.015, 0.005), NOIR, "mat", Vector3.ZERO, 0.006)
				f.b(Vector3(0.095, 0.075, 0.125), Vector3(x, 0.062, 0.005), k, "lisse", Vector3.ZERO, 0.02)
				f.t([0.08, 0.046, 0.29, 0.052, 0.29, 0.044, 0.1, 0.04], k.lightened(0.04), "lisse", 9, Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 0.85)), Vector3(x, 0.0, -0.025)), false)
				f.t([0.27, 0.054, 0.292, 0.054], k.darkened(0.3), "lisse", 9, Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 0.85)), Vector3(x, 0.0, -0.025)), false)
		"casque":
			f.s(Vector3(0.0, 0.135, 0.0), Vector3(0.13, 0.135, 0.15), k, "lisse", 12)
			f.s(Vector3(0.0, 0.13, 0.03), Vector3(0.118, 0.07, 0.125), Color(0.08, 0.09, 0.11), "lisse", 10)
			f.b(Vector3(0.2, 0.05, 0.06), Vector3(0.0, 0.05, 0.105), k.darkened(0.12), "lisse", Vector3.ZERO, 0.02)
			f.b(Vector3(0.03, 0.2, 0.004), Vector3(0.0, 0.2, -0.1), BLANC, "lisse", Vector3(-0.55, 0.0, 0.0), 0.0)
		# --- Sacs : debout, les bretelles vers -z (du côté du dos) ---
		"banane":
			f.s(Vector3(0.0, 0.06, 0.0), Vector3(0.13, 0.058, 0.05), k, "mat", 10)
			f.b(Vector3(0.3, 0.035, 0.012), Vector3(0.0, 0.07, -0.04), NOIR, "mat", Vector3.ZERO, 0.003)
			f.b(Vector3(0.16, 0.004, 0.006), Vector3(0.0, 0.085, 0.045), ACIER, "metal", Vector3.ZERO, 0.0)
			f.b(Vector3(0.03, 0.04, 0.016), Vector3(-0.15, 0.07, -0.04), FER, "lisse", Vector3.ZERO, 0.003)
		"sac_ecole", "sac_rando", "sac_militaire":
			var grand := type != "sac_ecole"
			var p := T.z * 0.72
			f.b(Vector3(T.x, T.y * 0.9, p), Vector3(0.0, T.y * 0.45, -T.z / 2.0 + p / 2.0), k, "mat", Vector3.ZERO, 0.045)
			# La poche de devant.
			f.b(Vector3(T.x * 0.72, T.y * 0.36, T.z * 0.3), Vector3(0.0, T.y * 0.26, T.z / 2.0 - T.z * 0.16), k.darkened(0.12), "mat", Vector3.ZERO, 0.025)
			f.b(Vector3(T.x * 0.5, 0.006, 0.006), Vector3(0.0, T.y * 0.4, T.z / 2.0 - 0.004), ACIER, "metal", Vector3.ZERO, 0.0)
			if grand:
				# Le rabat du haut, ses deux sangles, les poches de côté.
				f.b(Vector3(T.x * 1.02, T.y * 0.14, p * 1.05), Vector3(0.0, T.y * 0.93, -T.z / 2.0 + p / 2.0 + 0.004), k.darkened(0.2), "mat", Vector3.ZERO, 0.03)
				for s: float in [-1.0, 1.0]:
					f.b(Vector3(0.024, T.y * 0.42, 0.006), Vector3(s * T.x * 0.2, T.y * 0.68, -T.z / 2.0 + p + 0.002), NOIR, "mat", Vector3.ZERO, 0.0)
					f.b(Vector3(0.03, 0.018, 0.01), Vector3(s * T.x * 0.2, T.y * 0.56, -T.z / 2.0 + p + 0.005), ACIER if type == "sac_rando" else FER, "metal", Vector3.ZERO, 0.0)
					f.b(Vector3(0.05, T.y * 0.3, p * 0.6), Vector3(s * (T.x / 2.0 + 0.015), T.y * 0.22, -T.z / 2.0 + p / 2.0), k.darkened(0.16), "mat", Vector3.ZERO, 0.018)
				if type == "sac_rando":
					f.t([-T.x * 0.46, 0.04, T.x * 0.46, 0.04], Color(0.3, 0.32, 0.36), "mat", 8, Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(0.0, 0.04, -T.z / 2.0 + p + 0.03)))
			else:
				f.b(Vector3(T.x * 0.9, 0.006, 0.006), Vector3(0.0, T.y * 0.78, -T.z / 2.0 + p), ACIER, "metal", Vector3.ZERO, 0.0)
			# La poignée et les deux bretelles.
			f.o(Vector3(0.0, T.y * (0.97 if grand else 0.9), -T.z / 2.0 + 0.03), 0.035, 0.008, NOIR, "mat", Vector3.BACK, 8, 4, 0.5)
			for s: float in [-1.0, 1.0]:
				f.fil([Vector3(s * T.x * 0.22, T.y * 0.86, -T.z / 2.0), Vector3(s * T.x * 0.27, T.y * 0.6, -T.z / 2.0 - 0.03), Vector3(s * T.x * 0.3, T.y * 0.12, -T.z / 2.0)], 0.016, k.darkened(0.35), "mat", 4)
		"sac_sport":
			f.t([-0.27, 0.1, -0.24, 0.135, 0.24, 0.135, 0.27, 0.1], k, "mat", 10, Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(0.0, 0.135, 0.0)))
			f.b(Vector3(0.44, 0.006, 0.012), Vector3(0.0, 0.271, 0.0), ACIER, "metal", Vector3.ZERO, 0.0)
			for z: float in [-0.07, 0.07]:
				f.o(Vector3(0.0, 0.2, z), 0.11, 0.009, Color(0.75, 0.75, 0.78), "mat", Vector3(0.0, -0.45 * signf(z), 1.0), 10, 4, 0.5)
			for x: float in [-0.14, 0.14]:
				f.t([-0.004, 0.137, 0.022, 0.137], Color(0.75, 0.75, 0.78), "mat", 10, Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(x + 0.01, 0.135, 0.0)), false)
			f.b(Vector3(0.03, 0.16, 0.2), Vector3(0.275, 0.13, 0.0), k.lightened(0.1), "mat", Vector3.ZERO, 0.012)
		# --- Lire ---
		"livre":
			f.b(Vector3(T.x, T.y, T.z), Vector3(0.0, T.y / 2.0, 0.0), k, "mat", Vector3.ZERO, 0.003)
			f.b(Vector3(T.x - 0.006, T.y - 0.012, T.z + 0.002), Vector3(0.006, T.y / 2.0, 0.0), PAPIER, "mat", Vector3.ZERO, 0.0)
			f.b(Vector3(T.x * 0.6, 0.002, T.z * 0.16), Vector3(0.0, T.y, -T.z * 0.22), LAITON, "mat", Vector3.ZERO, 0.0)
		"notes":
			f.b(Vector3(T.x, 0.006, T.z), Vector3(0.0, 0.003, 0.0), Color(0.3, 0.2, 0.14), "mat", Vector3.ZERO, 0.002)
			for i in 3:
				f.b(Vector3(T.x - 0.015, 0.007, T.z - 0.02), Vector3(0.004 * float(i - 1), 0.01 + 0.007 * float(i), 0.0), k.lightened(0.1 * float(i % 2)), "mat", Vector3(0.0, 0.05 * float(i - 1), 0.0), 0.0)
			for i in 6:
				f.b(Vector3(T.x * (0.7 if i % 3 != 2 else 0.4), 0.001, 0.006), Vector3(-0.005 if i % 3 != 2 else -0.036, 0.0285, -0.09 + 0.03 * float(i)), Color(0.15, 0.17, 0.3), "mat", Vector3(0.0, 0.05, 0.0), 0.0)
			f.b(Vector3(0.07, 0.012, 0.02), Vector3(0.0, 0.03, -T.z / 2.0 + 0.012), ACIER, "metal", Vector3.ZERO, 0.002)
		# --- Le remède ---
		"echantillon":
			f.b(Vector3(0.16, 0.012, 0.06), Vector3(0.0, 0.006, 0.0), BLANC, "lisse", Vector3.ZERO, 0.002)
			f.b(Vector3(0.16, 0.008, 0.06), Vector3(0.0, 0.05, 0.0), BLANC, "lisse", Vector3.ZERO, 0.002)
			for x: float in [-0.076, 0.076]:
				f.b(Vector3(0.006, 0.05, 0.06), Vector3(x, 0.028, 0.0), BLANC, "lisse", Vector3.ZERO, 0.0)
			for i in 4:
				var x := -0.051 + 0.034 * float(i)
				f.t([0.012, 0.004, 0.02, 0.011, 0.085, 0.011], Color(0.8, 0.85, 0.9), "verre", 7, Transform3D(Basis.IDENTITY, Vector3(x, 0.0, 0.0)))
				f.t([0.014, 0.004, 0.02, 0.009, 0.062, 0.009], k, "lisse", 6, Transform3D(Basis.IDENTITY, Vector3(x, 0.0, 0.0)))
				f.t([0.083, 0.013, 0.098, 0.013], ROUGE, "lisse", 7, Transform3D(Basis.IDENTITY, Vector3(x, 0.0, 0.0)))
		"reactif":
			f.t([0.0, 0.05, 0.008, 0.056, 0.12, 0.056, 0.15, 0.028, 0.17, 0.028], Color(0.35, 0.22, 0.1), "verre", 12)
			f.t([0.004, 0.05, 0.1, 0.051], k, "lisse", 10)
			f.t([0.165, 0.033, 0.2, 0.033], NOIR, "lisse", 10)
			f.t([0.03, 0.0575, 0.1, 0.0575], BLANC, "mat", 12, Transform3D.IDENTITY, false)
			f.e([Vector2(-0.022, 0.045), Vector2(0.022, 0.045), Vector2(0.0, 0.085)], 0.003, Color(0.95, 0.75, 0.1), "mat", Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.0575)))
		"centrifugeuse":
			f.b(Vector3(0.3, 0.14, 0.3), Vector3(0.0, 0.07, 0.0), k, "lisse", Vector3.ZERO, 0.025)
			f.t([0.14, 0.13, 0.2, 0.125, 0.24, 0.09, 0.25, 0.0], Color(0.55, 0.6, 0.68), "lisse", 14)
			f.b(Vector3(0.2, 0.06, 0.006), Vector3(0.0, 0.07, 0.15), Color(0.12, 0.13, 0.16), "lisse", Vector3.ZERO, 0.0)
			f.b(Vector3(0.07, 0.03, 0.008), Vector3(-0.05, 0.075, 0.151), Color(0.3, 0.9, 0.5), "lueur", Vector3.ZERO, 0.0)
			for x: float in [0.03, 0.07]:
				f.c(Vector3(x, 0.075, 0.15), Vector3(x, 0.075, 0.162), 0.012, ACIER, "metal", 8)
			f.b(Vector3(0.05, 0.02, 0.03), Vector3(0.0, 0.2, 0.125), FER, "metal", Vector3.ZERO, 0.004)
		"remede":
			f.t([0.0, 0.035, 0.006, 0.04, 0.13, 0.04, 0.155, 0.018, 0.185, 0.018], Color(0.75, 0.9, 0.95), "verre", 10)
			f.t([0.004, 0.034, 0.11, 0.035], k, "lueur", 10)
			f.t([0.18, 0.022, 0.2, 0.022, 0.21, 0.016], ACIER, "metal", 10)
			f.t([0.21, 0.01, 0.22, 0.01], Color(0.6, 0.25, 0.2), "mat", 6)
			f.t([0.045, 0.041, 0.1, 0.041], BLANC, "mat", 10, Transform3D.IDENTITY, false)
		# --- Autonomie ---
		"pelle":
			f.t([0.07, 0.017, 0.85, 0.017], BOIS, "mat", 8)
			# La poignée en étrier, en bas ; le fer plat, en haut.
			f.o(Vector3(0.0, 0.05, 0.0), 0.04, 0.011, BOIS_SOMBRE, "mat", Vector3.BACK, 10, 5)
			f.c(Vector3(0.0, 0.82, 0.0), Vector3(0.0, 0.9, 0.0), 0.021, FER, "metal", 8)
			f.e([Vector2(-0.085, 0.86), Vector2(0.085, 0.86), Vector2(0.088, 0.88), Vector2(0.082, 1.06), Vector2(0.03, 1.1), Vector2(-0.03, 1.1), Vector2(-0.082, 1.06), Vector2(-0.088, 0.88)], 0.006, k, "metal", Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.008)))
		"graines_carotte", "graines_chou", "graines_tomate":
			f.b(Vector3(0.08, 0.006, 0.12), Vector3(0.0, 0.003, 0.0), BLANC, "mat", Vector3.ZERO, 0.001)
			f.b(Vector3(0.081, 0.0065, 0.03), Vector3(0.0, 0.003, -0.045), VERT, "mat", Vector3.ZERO, 0.0)
			if type == "graines_carotte":
				f.t([0.0, 0.012, 0.05, 0.002], k, "mat", 6, Transform3D(Basis(Vector3.RIGHT, PI / 2.0) * Basis.from_scale(Vector3(1.0, 1.0, 0.2)), Vector3(0.0, 0.0065, -0.02)))
			else:
				f.s(Vector3(0.0, 0.0065, 0.012), Vector3(0.024, 0.002, 0.024), k, "mat", 8)
		"haricots":
			for i in 11:
				var a := float(i) * 2.4
				var dd := 0.045 * sqrt(float(i) / 11.0)
				f.s(Vector3(cos(a) * dd, 0.008 + (0.012 if i < 4 else 0.0), sin(a) * dd), Vector3(0.016, 0.008, 0.01), k.darkened(0.08 * float(i % 3)), "lisse", 6, Vector3(0.0, a * 1.3, 0.0))
		"pomme_de_terre", "pdt_cuite":
			f.s(Vector3(0.0, 0.034, 0.0), Vector3(0.05, 0.034, 0.039), k, "mat", 8, Vector3(0.0, 0.3, 0.1))
			f.s(Vector3(0.022, 0.04, 0.01), Vector3(0.03, 0.028, 0.03), k, "mat", 7)
			if type == "pdt_cuite":
				f.b(Vector3(0.06, 0.008, 0.016), Vector3(0.0, 0.066, 0.0), Color(0.97, 0.92, 0.7), "mat", Vector3(0.0, 0.3, 0.0), 0.003)
			else:
				for p: Vector3 in [Vector3(-0.02, 0.064, 0.008), Vector3(0.03, 0.06, -0.012), Vector3(0.0, 0.05, 0.034)]:
					f.s(p, Vector3(0.005, 0.003, 0.005), BOIS_SOMBRE, "mat", 5)
		"carotte":
			f.t([0.0, 0.02, 0.012, 0.02, 0.15, 0.003], k, "mat", 8, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0.0, 0.02, -0.07)))
			for a: float in [-0.5, 0.0, 0.5]:
				f.c(Vector3(0.0, 0.022, -0.07), Vector3(sin(a) * 0.03, 0.03, -0.07 - cos(a) * 0.045), 0.004, VERT, "mat", 4)
		"chou":
			f.s(Vector3(0.0, 0.078, 0.0), Vector3(0.075, 0.072, 0.075), k.lightened(0.3), "mat", 10)
			# Les grandes feuilles du dehors, plus sombres, qui s'ouvrent.
			for i in 5:
				var a := TAU * float(i) / 5.0 + 0.3
				f.s(Vector3(cos(a) * 0.045, 0.05, sin(a) * 0.045), Vector3(0.065, 0.05, 0.022), k.darkened(0.3 + 0.08 * float(i % 2)), "mat", 8, Vector3(0.0, -a + PI / 2.0, 0.0))
				f.b(Vector3(0.004, 0.07, 0.004), Vector3(cos(a) * 0.066, 0.05, sin(a) * 0.066), k.lightened(0.35), "mat", Vector3.ZERO, 0.0)
			f.c(Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.02, 0.0), 0.02, Color(0.8, 0.85, 0.7), "mat", 6)
		"tomate":
			f.s(Vector3(0.0, 0.033, 0.0), Vector3(0.04, 0.033, 0.04), k, "lisse", 10)
			for i in 5:
				var a := TAU * float(i) / 5.0
				f.b(Vector3(0.022, 0.003, 0.007), Vector3(cos(a) * 0.01, 0.065, sin(a) * 0.01), VERT, "mat", Vector3(0.0, -a, -0.25), 0.0)
			f.c(Vector3(0.0, 0.064, 0.0), Vector3(0.0, 0.076, 0.0), 0.003, VERT, "mat", 4)
		"legumes":
			var teintes := [Color(0.9, 0.5, 0.15), Color(0.45, 0.65, 0.3), Color(0.9, 0.85, 0.6), Color(0.8, 0.2, 0.15)]
			for i in 13:
				var a := float(i) * 2.4
				var dd := 0.052 * sqrt(float(i) / 13.0)
				f.b(Vector3(0.022, 0.016, 0.02), Vector3(cos(a) * dd, 0.009 + (0.016 if i < 5 else 0.0), sin(a) * dd), teintes[i % 4], "mat", Vector3(0.3 * float(i % 3), a, 0.0), 0.002)
		"bocal", "bocal_legumes":
			f.t([0.0, 0.044, 0.006, 0.048, 0.115, 0.048, 0.128, 0.04, 0.138, 0.04], Color(0.8, 0.9, 0.88), "verre", 12)
			f.t([0.136, 0.044, 0.158, 0.044], LAITON, "metal", 12)
			if type == "bocal_legumes":
				f.t([0.004, 0.043, 0.05, 0.044], Color(0.85, 0.5, 0.15), "mat", 10)
				f.t([0.05, 0.044, 0.105, 0.044], k, "mat", 10)
		"poisson", "poisson_cuit", "poisson_fume":
			# Couché sur le flanc : on le voit de profil, la tête vers -z.
			var l := T.z
			f.s(Vector3(0.0, 0.014, -l * 0.08), Vector3(0.038, 0.014, l * 0.36), k, "lisse" if type == "poisson" else "mat", 8)
			f.e([Vector2(l * 0.24, 0.0), Vector2(l * 0.48, 0.05), Vector2(l * 0.43, 0.0), Vector2(l * 0.48, -0.05)], 0.006, k.darkened(0.25), "mat", Transform3D(Basis(Vector3.UP, -PI / 2.0) * Basis(Vector3.RIGHT, PI / 2.0), Vector3(0.0, 0.012, 0.0)))
			f.e([Vector2(-l * 0.2, 0.03), Vector2(-l * 0.02, 0.058), Vector2(l * 0.1, 0.028)], 0.005, k.darkened(0.25), "mat", Transform3D(Basis(Vector3.UP, -PI / 2.0) * Basis(Vector3.RIGHT, PI / 2.0), Vector3(0.0, 0.012, 0.0)))
			f.e([Vector2(-l * 0.1, -0.03), Vector2(-l * 0.02, -0.05), Vector2(l * 0.06, -0.028)], 0.005, k.darkened(0.25), "mat", Transform3D(Basis(Vector3.UP, -PI / 2.0) * Basis(Vector3.RIGHT, PI / 2.0), Vector3(0.0, 0.012, 0.0)))
			if type == "poisson":
				f.s(Vector3(-0.012, 0.016, -l * 0.08), Vector3(0.024, 0.0135, l * 0.3), Color(0.86, 0.88, 0.9), "lisse", 6)
				f.s(Vector3(0.008, 0.026, -l * 0.34), Vector3(0.006, 0.004, 0.006), NOIR, "lisse", 5)
			else:
				for i in 3:
					f.b(Vector3(0.055, 0.003, 0.008), Vector3(0.0, 0.0285, -l * 0.25 + l * 0.14 * float(i)), Color(0.14, 0.09, 0.05), "mat", Vector3(0.0, 0.5, 0.0), 0.0)
		"lapin":
			# Couché sur le flanc, les pattes allongées.
			f.s(Vector3(0.0, 0.06, 0.02), Vector3(0.07, 0.058, 0.13), k, "mat", 9)
			f.s(Vector3(0.0, 0.055, -0.13), Vector3(0.045, 0.045, 0.055), k.lightened(0.05), "mat", 8)
			for s: float in [-1.0, 1.0]:
				f.s(Vector3(s * 0.018, 0.085, -0.1), Vector3(0.012, 0.006, 0.055), k.darkened(0.12), "mat", 6, Vector3(0.5, s * 0.3, 0.0))
				f.s(Vector3(s * 0.045, 0.022, 0.13), Vector3(0.018, 0.018, 0.06), k.darkened(0.06), "mat", 6)
				f.s(Vector3(s * 0.045, 0.018, -0.06), Vector3(0.012, 0.012, 0.04), k.darkened(0.06), "mat", 6)
			f.s(Vector3(0.0, 0.08, 0.15), Vector3(0.025, 0.025, 0.025), BLANC, "mat", 6)
		"canne":
			f.t([0.0, 0.014, 0.22, 0.013], Color(0.7, 0.55, 0.35), "mat", 7)
			f.t([0.22, 0.009, 1.5, 0.003], k.darkened(0.3), "lisse", 6)
			# Le moulinet, les anneaux, le fil.
			f.c(Vector3(0.0, 0.26, 0.012), Vector3(0.0, 0.26, 0.05), 0.022, FER, "metal", 8)
			f.c(Vector3(0.022, 0.26, 0.05), Vector3(0.04, 0.26, 0.05), 0.004, NOIR, "lisse", 4)
			for y: float in [0.55, 0.85, 1.15, 1.49]:
				f.o(Vector3(0.0, y, 0.014), 0.008, 0.0015, ACIER, "metal", Vector3.UP, 6, 3)
		"hamecon":
			f.fil([Vector3(0.0, 0.003, -0.022), Vector3(0.0, 0.003, 0.012), Vector3(0.006, 0.003, 0.022), Vector3(0.016, 0.003, 0.02), Vector3(0.02, 0.003, 0.008), Vector3(0.016, 0.003, 0.004)], 0.0016, k, "metal", 4)
			f.o(Vector3(0.0, 0.003, -0.024), 0.003, 0.001, k, "metal", Vector3.UP, 6, 3)
		"vers":
			# Quatre vers qui se tortillent, côte à côte.
			for i in 4:
				var z := -0.027 + 0.018 * float(i)
				var sens := 1.0 if i % 2 == 0 else -1.0
				var pts := []
				for j in 6:
					var u := float(j) / 5.0
					pts.append(Vector3((u - 0.5) * 0.07 * sens + 0.006 * float(i % 3), 0.005 + 0.004 * sin(u * PI), z + sin(u * TAU + float(i)) * 0.007))
				f.fil(pts, 0.004, k.lightened(0.08 * float(i % 2)), "lisse", 5)
				f.t([0.0, 0.0046, 0.008, 0.0046], k.lightened(0.3), "lisse", 5, Forme.vers(pts[2], pts[3]), false)
		"collet":
			f.o(Vector3(0.015, 0.003, 0.0), 0.05, 0.0018, Color(0.6, 0.6, 0.58), "metal", Vector3.UP, 14, 3)
			f.c(Vector3(-0.035, 0.003, 0.0), Vector3(-0.068, 0.003, 0.03), 0.0018, Color(0.6, 0.6, 0.58), "metal", 3)
			f.c(Vector3(-0.07, 0.008, -0.06), Vector3(-0.06, 0.008, 0.065), 0.007, BOIS, "mat", 5, 0.003)
		"charbon":
			for i in 5:
				var a := float(i) * 2.4
				var p := Vector3(0.0, 0.055, 0.0) if i == 0 else Vector3(cos(a) * 0.035, 0.03, sin(a) * 0.035)
				f.b(Vector3(0.05, 0.035 + 0.01 * float(i % 2), 0.04), p, k.lightened(0.04 * float(i % 3)), "mat", Vector3(0.3 * float(i), a, 0.2), 0.008)
		"savon":
			f.b(Vector3(0.09, 0.028, 0.058), Vector3(0.0, 0.015, 0.0), k, "lisse", Vector3.ZERO, 0.012)
			f.s(Vector3(0.0, 0.029, 0.0), Vector3(0.028, 0.002, 0.016), k.darkened(0.12), "lisse", 8)
		"buche":
			f.t([-0.2, 0.062, 0.2, 0.066], k.darkened(0.25), "mat", 9, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0.0, 0.068, 0.0)), false)
			for s: float in [-1.0, 1.0]:
				f.d(s * 0.2, 0.064, Color(0.78, 0.62, 0.4), "mat", s > 0.0, 9, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0.0, 0.068, 0.0)))
				f.d(s * 0.201, 0.035, Color(0.62, 0.46, 0.28), "mat", s > 0.0, 9, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0.0, 0.068, 0.0)))
			f.c(Vector3(0.05, 0.1, 0.05), Vector3(0.085, 0.14, 0.06), 0.012, k.darkened(0.25), "mat", 5)
		_:
			# Un genre sans dessin : sa boîte, à sa couleur (ne devrait plus arriver).
			f.b(Vector3(T.x, T.z, T.y) if info.has("allonge") else T, Vector3(0.0, (T.z if info.has("allonge") else T.y) / 2.0, 0.0), k, "mat", Vector3.ZERO, 0.006)
