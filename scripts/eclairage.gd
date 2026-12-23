extends Node3D
## Ce qu'on voit des lumières de la vallée tant qu'il y a du courant : les lanternes des
## lampadaires, les plafonniers et leurs interrupteurs, les fenêtres éclairées. Les règles sont
## dans sim/lights.gd (la rue) et sim/lampes.gd (les pièces).
## Économe : chaque lanterne et chaque fenêtre n'est qu'une surface lumineuse (deux maillages
## répétés pour toute la vallée) ; seules les quelques-unes proches de la caméra reçoivent une
## vraie lumière, prise dans une petite réserve qu'on déplace.

const Lights := preload("res://scripts/sim/lights.gd")
const Windows := preload("res://scripts/sim/windows.gd")
const Layout := preload("res://scripts/layout.gd")
const Lampes := preload("res://scripts/sim/lampes.gd")
const Clock := preload("res://scripts/sim/clock.gd")

const LUMIERES_RUE := 6        # vraies lumières pour les lampadaires les plus proches
const LUMIERES_MAISON := 6     # … et pour les pièces éclairées les plus proches
const PORTEE_RUE := 60.0
const PORTEE_MAISON := 26.0
const PORTEE_OBJETS := 40.0    # plafonniers et interrupteurs ne se dessinent qu'à cette distance
const CHAUD := Color(1.0, 0.72, 0.42)
const NEON := Color(0.93, 0.97, 1.0)
const SODIUM := Color(1.0, 0.63, 0.3)

var _lanternes: MultiMeshInstance3D
var _halos: MultiMeshInstance3D
var _vitres: MultiMeshInstance3D
var _vitres_pres: MultiMeshInstance3D   # celles des pièces proches, qu'on devine au travers
var _rue: Array[OmniLight3D] = []
var _maison: Array[OmniLight3D] = []
var _objets := {}              # genre -> MultiMeshInstance3D : suspensions, tubes, interrupteurs autour de soi
var _eclairees := {}           # pièces éclairées en ce moment
var _fenetres := []            # fenêtres qu'on voit éclairées du dehors
var _bougies: PackedVector3Array = PackedVector3Array()   # là où veille un survivant
var _ruines := {}
var _voiles := ""
var _autour := ""
var _etat := ""
var _quand := 0.0


func _ready() -> void:
	var lampes := Lights.street_lamps()
	# La lanterne : une plaque lumineuse sous la crosse, et un halo qu'on voit de loin.
	var plaque := BoxMesh.new()
	plaque.size = Vector3(0.24, 0.05, 0.52)
	plaque.material = _lumineux(SODIUM, 6.0, false)
	_lanternes = _repete(plaque, lampes.size())
	var rond := QuadMesh.new()
	rond.size = Vector2(1.1, 1.1)
	rond.material = _lumineux(SODIUM, 1.6, true)
	_halos = _repete(rond, lampes.size())
	for i in lampes.size():
		_lanternes.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, lampes[i] + Vector3(0, -0.02, 0)))
		_halos.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, lampes[i] + Vector3(0, -0.06, 0)))
	var carreau := QuadMesh.new()
	carreau.size = Vector2(1.0, 1.0)
	carreau.material = _lumineux(CHAUD, 2.2, false)
	_vitres = _repete(carreau, 0)
	var clair := carreau.duplicate() as QuadMesh
	var voile := _lumineux(CHAUD, 1.6, false)
	voile.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	voile.albedo_color.a = 0.45
	clair.material = voile
	_vitres_pres = _repete(clair, 0)
	for i in LUMIERES_RUE:
		_rue.append(_lumiere(SODIUM, 5.0, 17.0))
	for i in LUMIERES_MAISON:
		_maison.append(_lumiere(CHAUD, 1.8, 7.0))
	for genre: String in ["suspension", "neon", "ampoule", "tube", "plaque"]:
		_objets[genre] = _repete(_forme(genre), 0)
	regler(12.0, {"courant": false}, {}, {}, {})


## Plafonnier et interrupteur : l'ampoule sous son abat-jour chez soi, un tube ailleurs, la
## plaque et son bouton au mur ; "ampoule" et "tube" sont la partie qui luit.
func _forme(genre: String) -> Mesh:
	if genre == "ampoule":
		var boule := SphereMesh.new()
		boule.radius = 0.043
		boule.height = 0.092
		boule.radial_segments = 10
		boule.rings = 6
		boule.material = _lumineux(CHAUD, 7.0, false)
		return boule
	if genre == "tube":
		var tube := BoxMesh.new()
		tube.size = Vector3(1.2, 0.034, 0.07)
		tube.material = _lumineux(NEON, 5.0, false)
		return tube
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pieces := []       # [maillage, place]
	match genre:
		"suspension":
			var fil := CylinderMesh.new()
			fil.top_radius = 0.006
			fil.bottom_radius = 0.006
			fil.height = Layout.HOUSE_H - Lampes.SUSPENDUE - 0.1
			fil.radial_segments = 5
			fil.rings = 0
			var jour := CylinderMesh.new()
			jour.top_radius = 0.045
			jour.bottom_radius = 0.19
			jour.height = 0.13
			jour.radial_segments = 20
			jour.rings = 0
			jour.cap_bottom = false
			var boule := SphereMesh.new()
			boule.radius = 0.04
			boule.height = 0.085
			boule.radial_segments = 10
			boule.rings = 5
			pieces = [[fil, Vector3(0, 0.1 + fil.height / 2.0, 0)], [jour, Vector3(0, 0.05, 0)], [boule, Vector3.ZERO]]
		"neon":
			var caisson := BoxMesh.new()
			caisson.size = Vector3(1.28, 0.06, 0.13)
			var tube := BoxMesh.new()
			tube.size = Vector3(1.19, 0.03, 0.06)
			pieces = [[caisson, Vector3(0, 0.05, 0)], [tube, Vector3.ZERO]]
			for bout: float in [-0.5, 0.5]:
				var patte := BoxMesh.new()
				patte.size = Vector3(0.03, Layout.HOUSE_H - Lampes.NEON - 0.07, 0.03)
				pieces.append([patte, Vector3(bout, 0.08 + patte.size.y / 2.0, 0)])
		"plaque":
			var plaque := BoxMesh.new()
			plaque.size = Vector3(0.082, 0.082, 0.012)
			var bouton := BoxMesh.new()
			bouton.size = Vector3(0.036, 0.05, 0.012)
			pieces = [[plaque, Vector3(0, 0, 0.006)], [bouton, Vector3(0, 0, 0.014)]]
	for p: Array in pieces:
		st.append_from(p[0], 0, Transform3D(Basis.IDENTITY, p[1]))
	var out := st.commit()
	var m := StandardMaterial3D.new()
	m.albedo_color = {"suspension": Color(0.8, 0.77, 0.68), "neon": Color(0.86, 0.87, 0.86), "plaque": Color(0.9, 0.88, 0.82)}[genre]
	m.roughness = 0.55
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	out.surface_set_material(0, m)
	return out


## À appeler quand l'heure, le courant, un interrupteur, une fenêtre ou une ruine change.
## "leves" : les interrupteurs levés (sim/lampes.gd) ; flags["lueurs"] : maisons où un survivant
## a de la lumière (bougie, lampe), courant ou pas.
func regler(heure: float, flags: Dictionary, etats: Dictionary, ruines: Dictionary, leves: Dictionary) -> void:
	var rue := Lights.street_on(heure, flags.get("courant", true))
	var sombre: bool = Clock.daylight(heure * Clock.HOUR) < Lampes.SOMBRE
	var cle := "%s|%s|%s|%d|%d|%d|%d|%d" % [rue, sombre, flags.get("courant", true), hash(etats), ruines.size(), hash(flags.get("lueurs", [])), hash(flags.get("alimentes", [])), hash(leves)]
	if cle == _etat:
		return
	_etat = cle
	_lanternes.visible = rue
	_halos.visible = rue
	_eclairees = {}
	for id: int in leves:
		if Lampes.lit(id, leves, flags, ruines):
			_eclairees[id] = true
	_ruines = ruines
	_fenetres = Lampes.lit_windows(leves, flags, etats, ruines) if sombre else []
	_bougies = PackedVector3Array()
	for id: int in Lights.glow_windows(flags.get("lueurs", []), heure, etats):
		if not _fenetres.has(id):
			_fenetres.append(id)
			var w := Windows.get_window(id)
			_bougies.append((w["pos"] as Vector3) * Vector3(1, 0, 1) + Vector3(0, 1.5, 0) - (w["n"] as Vector3) * 1.6)
	_voiles = ""
	_autour = ""
	_quand = 0.0


## Un voile clair derrière chaque vitre éclairée, tourné vers le dehors (de l'intérieur, on ne le
## voit pas). Là où une vraie lumière est posée, il laisse deviner la pièce.
func _poser_voiles(vraies: Dictionary) -> void:
	var cle := str(vraies.keys())
	if cle == _voiles:
		return
	_voiles = cle
	_etaler(_vitres, _fenetres.filter(func(id: int) -> bool: return not vraies.has(Lampes.of_window(id))))
	_etaler(_vitres_pres, _fenetres.filter(func(id: int) -> bool: return vraies.has(Lampes.of_window(id))))


func _etaler(voiles: MultiMeshInstance3D, vues: Array) -> void:
	voiles.visible = not vues.is_empty()
	voiles.multimesh.instance_count = vues.size()
	for i in vues.size():
		var w := Windows.get_window(int(vues[i]))
		var n: Vector3 = w["n"]
		var p: Vector3 = w["pos"]
		var base := Basis(Vector3.UP.cross(n) * (float(w["l"]) - 0.08), Vector3.UP * (float(w["h"]) - 0.08), n)
		voiles.multimesh.set_instance_transform(i, Transform3D(base, Vector3(p.x, float(w["y0"]) + float(w["h"]) / 2.0, p.z) - n * 0.03))


var _vacille := 0.0    # avant la coupure, la lumière saute

func _process(delta: float) -> void:
	if Net.flags.get("vacille", false):
		_vacille -= delta
		if _vacille <= 0.0:
			visible = not visible or randf() < 0.4
			_vacille = randf_range(0.04, 0.16) if not visible else randf_range(0.1, 3.5)
	elif not visible:
		visible = true
	_quand -= delta
	if _quand > 0.0:
		return
	_quand = 0.4
	var cam := get_viewport().get_camera_3d()
	var ici := cam.global_position if cam != null else Vector3.ZERO
	_poser(_rue, Lights.nearest(Lights.street_lamps(), ici, LUMIERES_RUE, PORTEE_RUE) if _lanternes.visible else [])
	_poser_pieces(ici)


## Autour de la caméra : les plafonniers et les interrupteurs, et une vraie lumière sous les
## plafonniers allumés les plus proches (d'abord ceux du bâtiment où l'on est).
func _poser_pieces(ici: Vector3) -> void:
	var chez := int(Layout.building_at(ici).get("id", -1))
	var pres := []
	for b: Dictionary in Layout.buildings():
		var d: Vector3 = (b["c"] as Vector3) - ici
		if maxf(absf(d.x) - float(b["w"]) / 2.0, absf(d.z) - float(b["d"]) / 2.0) < PORTEE_OBJETS and not _ruines.has(int(b["id"])):
			pres.append(int(b["id"]))
	if str(pres) != _autour:
		_autour = str(pres)
		var poses := {"suspension": [], "neon": [], "ampoule": [], "tube": [], "plaque": []}
		for id: int in pres:
			for p: Dictionary in Lampes.of_building(id):
				for l: Vector3 in p["lampes"]:
					poses["neon" if p["neon"] else "suspension"].append(Transform3D(Basis.IDENTITY, l))
					if _eclairees.has(int(p["id"])):
						poses["tube" if p["neon"] else "ampoule"].append(Transform3D(Basis.IDENTITY, l))
				var n: Vector3 = p["n"]
				poses["plaque"].append(Transform3D(Basis(Vector3.UP.cross(n), Vector3.UP, n), p["inter"]))
		for genre: String in poses:
			var mm: MultiMesh = _objets[genre].multimesh
			mm.instance_count = poses[genre].size()
			for i in poses[genre].size():
				mm.set_instance_transform(i, poses[genre][i])
	var allumes := []          # [distance, place, portée, pièce]
	for id: int in pres:
		for p: Dictionary in Lampes.of_building(id):
			if _eclairees.has(int(p["id"])):
				for l: Vector3 in p["lampes"]:
					allumes.append([Vector2(l.x - ici.x, l.z - ici.z).length() + (0.0 if id == chez else 8.0), l, 8.5 if p["neon"] else 8.0, int(p["id"])])
	for l: Vector3 in _bougies:
		if Vector2(l.x - ici.x, l.z - ici.z).length() < PORTEE_MAISON:
			allumes.append([Vector2(l.x - ici.x, l.z - ici.z).length() + 8.0, l, 5.0, -1])
	allumes.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var vraies := {}
	var ombres := _ombres_permises()
	for i in _maison.size():
		var lum := _maison[i]
		lum.visible = i < allumes.size() and float(allumes[i][0]) < PORTEE_MAISON + 8.0
		if not lum.visible:
			continue
		var a: Array = allumes[i]
		var bougie := int(a[3]) < 0
		var froid: bool = not bougie and Lampes.get_room(int(a[3]))["neon"]
		lum.position = (a[1] as Vector3) - Vector3(0, 0.06, 0)
		lum.omni_range = a[2]
		lum.light_color = NEON if froid else CHAUD
		lum.light_energy = 0.9 if bougie else (2.2 if froid else 2.4)
		lum.shadow_enabled = i < ombres
		vraies[int(a[3])] = true
	_poser_voiles(vraies)


## Combien de plafonniers projettent des ombres (sans elles, la lumière passe les cloisons).
func _ombres_permises() -> int:
	var q := 2
	if Net.world != null and Net.world.decor != null and Net.world.decor.ambiance != null:
		q = Net.world.decor.ambiance.qualite()
	return [0, 0, 2, 4][clampi(q, 0, 3)]


## Nombre de vraies lumières allumées en ce moment (pour les tests et pour surveiller le coût).
func lumieres_actives() -> int:
	var n := 0
	for l: OmniLight3D in _rue + _maison:
		if l.visible:
			n += 1
	return n


func fenetres_allumees() -> int:
	return _fenetres.size()


## Pièces éclairées dans toute la vallée.
func pieces_eclairees() -> int:
	return _eclairees.size()


func lampadaires_allumes() -> bool:
	return _lanternes.visible


func _poser(reserve: Array[OmniLight3D], ou: Array) -> void:
	for i in reserve.size():
		reserve[i].visible = i < ou.size()
		if i < ou.size():
			reserve[i].position = (ou[i] as Vector3) + Vector3(0, -0.25, 0)


func _lumiere(couleur: Color, energie: float, portee: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = couleur
	l.light_energy = energie
	l.omni_range = portee
	l.omni_attenuation = 1.2
	l.shadow_enabled = false
	l.light_volumetric_fog_energy = 0.8
	l.visible = false
	add_child(l)
	return l


func _repete(mesh: Mesh, combien: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = combien
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Les lumières de toute la vallée tiennent dans un seul objet : on ne le masque jamais d'un bloc.
	mmi.custom_aabb = AABB(Vector3(-Layout.WORLD_X - 50.0, -5.0, -400.0), Vector3(Layout.WORLD_X * 2.0 + 100.0, 60.0, 800.0))
	add_child(mmi)
	return mmi


func _lumineux(couleur: Color, energie: float, halo: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(couleur.r * energie, couleur.g * energie, couleur.b * energie, 1.0)
	if halo:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.albedo_texture = _disque()
		m.disable_fog = true
	return m


## Un disque qui s'efface vers le bord, pour le halo des lanternes.
func _disque() -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	t.width = 64
	t.height = 64
	return t
